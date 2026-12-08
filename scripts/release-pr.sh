#!/usr/bin/env bash
# develop → main のリリース PR を作成・更新する（docs/release-flow.md）。
# - PR がなければ Draft で作成する。Draft の間はマージできない（Ready にするとリリース開始＝develop フリーズ）
# - PR があれば、タイトルと自動生成部分（マーカーの間）だけを更新する。Draft / Ready の状態は変えない
# - 本文の手順チェックリストなど、マーカーの外側は人が編集した内容を保持する
#
# 使い方: scripts/release-pr.sh [--dry-run]
#   GH_TOKEN    : PR の作成・更新ができるトークン（Actions では GitHub App のトークン）
#   GH_REPO     : owner/repo（省略時はカレントリポジトリ）
#   STAGING_URL : STG の URL（任意）。/version.json のコミットと develop の先頭を照合して本文に表示する
set -euo pipefail

BASE=main
HEAD=develop
START='<!-- release-pr:auto:start -->'
END='<!-- release-pr:auto:end -->'
DRY_RUN=false
[ "${1:-}" = "--dry-run" ] && DRY_RUN=true
REPO=${GH_REPO:-$(gh repo view --json nameWithOwner --jq .nameWithOwner)}
STAGING_URL=${STAGING_URL:-}
workdir=$(mktemp -d)
trap 'rm -rf "$workdir"' EXIT

head_sha=$(gh api "repos/$REPO/commits/$HEAD" --jq .sha)
compare=$(gh api "repos/$REPO/compare/$BASE...$head_sha")
ahead=$(jq -r .ahead_by <<<"$compare")
if [ "$ahead" -eq 0 ]; then
  echo "$HEAD has no commits ahead of $BASE. Nothing to release."
  exit 0
fi

# main に未反映のコミットから、develop にマージ済みの PR を集める。
# Revert PR（本文が "Reverts owner/repo#N"）は取り消し対象の番号を reverts に持つ
# shellcheck disable=SC2016 # jq の変数
pr_filter='[.[] | select(.merged_at != null and .base.ref == $head)
  | {number, title, author: .user.login,
     reverts: (((.body // "") | capture("Reverts [^\\s#]*#(?<n>[0-9]+)") | .n | tonumber) // null)}]'
prs='[]'
for sha in $(jq -r '.commits[].sha' <<<"$compare"); do
  found=$(gh api "repos/$REPO/commits/$sha/pulls" | jq -c --arg head "$HEAD" "$pr_filter")
  prs=$(jq -c --argjson f "$found" '. + $f' <<<"$prs")
done
prs=$(jq -c 'unique_by(.number) | sort_by(.number)' <<<"$prs")

version=$(gh api -H 'Accept: application/vnd.github.raw' "repos/$REPO/contents/package.json?ref=$head_sha" | jq -r .version)
# main に取り込み済みなら、デプロイ承認待ちでタグがまだ無くてもその番号は使用済み。
main_version=$(gh api -H 'Accept: application/vnd.github.raw' "repos/$REPO/contents/package.json?ref=$BASE" | jq -er .version)
gh api --paginate "repos/$REPO/tags?per_page=100" --jq '.[].name' >"$workdir/tags"
version_note=''
if [ "$version" = "$main_version" ] || grep -Fxq "v$version" "$workdir/tags"; then
  version_note=$(bash "$(dirname "$0")/version-bump-pr.sh" "$REPO" "$head_sha" "$version" "$main_version" "$workdir" "$DRY_RUN")
fi

# STG に出ているコミットと develop の先頭を照合する（STG で確認した内容＝リリースされる内容か）
stg_status='—'
if [ -n "$STAGING_URL" ]; then
  stg_commit=$(curl -fsS --max-time 10 "$STAGING_URL/version.json" 2>/dev/null | jq -r '.commit // empty' 2>/dev/null || true)
  if [ "$stg_commit" = "$head_sha" ]; then
    stg_status="✅ develop の先頭と一致（${STAGING_URL}）"
  elif [ -n "$stg_commit" ]; then
    stg_status="⏳ 未反映（STG: \`${stg_commit:0:7}\`）。STG デプロイの完了を待ってください（${STAGING_URL}）"
  else
    stg_status="❓ 取得できません（${STAGING_URL}）"
  fi
fi

# PR 一覧。取り消された PR は打ち消し線と取り消した PR を表示する。
# タイトル中の @ はメンション通知を避けるため幅ゼロスペースを挟む
# shellcheck disable=SC2016 # jq の変数
list_filter='. as $all | .[] | . as $pr
  | ([$all[] | select(.reverts == $pr.number) | "#\(.number)"]) as $by
  | ($pr.title | gsub("@"; "@​")) as $t
  | "#\($pr.number) \($t)" as $item
  | if ($by | length) > 0 then "- ~~\($item)~~ (by \($pr.author)) ↩ \($by | join(", ")) で取り消し済み"
    elif $pr.reverts == null then "- \($item) (by \($pr.author))"
    elif ([$all[] | select(.number == $pr.reverts)] | length) > 0
      then "- \($item) (by \($pr.author)) ← #\($pr.reverts) の取り消し"
    else "- \($item) (by \($pr.author)) ← リリース済みの #\($pr.reverts) を取り消し" end'

{
  echo "$START"
  echo '## リリース内容（自動更新）'
  echo
  echo '| 項目 | 値 |'
  echo '| --- | --- |'
  echo "| バージョン | \`v${version}\`${version_note} |"
  echo "| develop の先頭 | \`${head_sha}\` |"
  echo "| STG | ${stg_status} |"
  echo
  echo "### 含まれる PR（$(jq length <<<"$prs") 件）"
  echo
  jq -r "$list_filter" <<<"$prs"
  if [ "$ahead" -gt 250 ]; then
    echo
    echo '⚠️ コミットが 250 件を超えるため、一部の PR が表示されていない可能性があります'
  fi
  echo
  echo '_develop へのマージごとに自動更新されます。この区切りの外側は編集しても保持されます。_'
  echo "$END"
} >"$workdir/auto.md"

cat >"$workdir/manual.md" <<'MANUAL'

## リリース手順

1. [ ] 上の表にバージョン更新 PR がある場合は、Ready にする前に確認して develop にマージした
2. [ ] 上の表で STG が「✅ develop の先頭と一致」になっていることを確認し、STG で動作確認した
3. [ ] 「**Ready for review**」を押した（＝リリース開始。develop へのマージが止まる。不具合修正は `release-fix` ラベルの PR のみ）
4. [ ] Codex のレビュー（👍 または指摘）が届き、指摘があれば対応を決めた
5. [ ] コラボレーター（開発者本人も可）が承認した後、**Create a merge commit** でマージした（承認・マージは人間が行う）
6. [ ] 本番デプロイを承認し、疎通確認と GitHub Release を確認した（マージで develop のフリーズは自動解除）

- リリースを中止する場合は「Convert to draft」で Draft に戻す（フリーズ解除）
- マージ済みの変更を取り消す場合は、元の PR の「Revert」ボタンで Revert PR を作り develop にマージする（履歴は書き換えない）
MANUAL

title="release: v$version"
existing=$(gh pr list --repo "$REPO" --base "$BASE" --head "$HEAD" --state open --json number,body --limit 1)
number=$(jq -r '.[0].number // empty' <<<"$existing")

if [ -z "$number" ]; then
  cat "$workdir/auto.md" "$workdir/manual.md" >"$workdir/body.md"
else
  # 画面で編集された本文は CRLF になることがあるため LF にそろえる
  jq -r '.[0].body' <<<"$existing" | tr -d '\r' >"$workdir/old.md"
  if grep -qF "$START" "$workdir/old.md" && grep -qF "$END" "$workdir/old.md"; then
    # マーカーの間だけ差し替える
    awk -v start="$START" -v end="$END" -v auto="$workdir/auto.md" '
      $0 == start { while ((getline line < auto) > 0) print line; skip = 1; next }
      $0 == end { skip = 0; next }
      !skip { print }
    ' "$workdir/old.md" >"$workdir/body.md"
  else
    cat "$workdir/auto.md" "$workdir/manual.md" >"$workdir/body.md"
  fi
fi

if $DRY_RUN; then
  action="create draft PR"
  [ -z "$number" ] || action="update PR #$number"
  echo "[dry-run] $action: $title"
  cat "$workdir/body.md"
  exit 0
fi

if [ -z "$number" ]; then
  gh pr create --repo "$REPO" --draft --base "$BASE" --head "$HEAD" \
    --title "$title" --body-file "$workdir/body.md" --label release
else
  gh pr edit "$number" --repo "$REPO" --title "$title" --body-file "$workdir/body.md"
fi
