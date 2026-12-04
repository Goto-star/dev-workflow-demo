#!/usr/bin/env bash
# develop → main のリリース PR を作成・更新する。
# - PR がなければ Draft で作成する（Draft はマージできない＝リリースするまでのマージブロック）
# - PR があれば、タイトルと自動生成部分（マーカーの間）だけを更新する。Ready 後も Draft には戻さない
# - 本文の手順チェックリストなど、マーカーの外側は人が編集した内容を保持する
#
# 使い方: scripts/release-pr.sh [--dry-run]
#   GH_TOKEN : PR の作成・更新ができるトークン（Actions では GitHub App のトークン）
#   GH_REPO  : owner/repo（省略時はカレントリポジトリ）
#   STAGING_URL : 本文に載せる STG の URL（任意）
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

compare=$(gh api "repos/$REPO/compare/$BASE...$HEAD")
ahead=$(jq -r .ahead_by <<<"$compare")
if [ "$ahead" -eq 0 ]; then
  echo "$HEAD has no commits ahead of $BASE. Nothing to release."
  exit 0
fi
head_sha=$(gh api "repos/$REPO/commits/$HEAD" --jq .sha)

# main に未反映のコミットから、develop にマージ済みの PR を集める
prs='[]'
for sha in $(jq -r '.commits[].sha' <<<"$compare"); do
  found=$(gh api "repos/$REPO/commits/$sha/pulls" \
    --jq "[.[] | select(.merged_at != null and .base.ref == \"$HEAD\") | {number, title, author: .user.login}]")
  prs=$(jq -c --argjson f "$found" '. + $f' <<<"$prs")
done
prs=$(jq -c 'unique_by(.number) | sort_by(.number)' <<<"$prs")

version=$(gh api -H 'Accept: application/vnd.github.raw' "repos/$REPO/contents/package.json?ref=$head_sha" | jq -r .version)
version_note=''
if gh api "repos/$REPO/git/ref/tags/v$version" >/dev/null 2>&1; then
  version_note=" ⚠️ リリース済み。version を上げる PR を develop にマージしてください"
fi

# 自動生成部分。PR タイトル中の @ はメンション通知を避けるため幅ゼロスペースを挟む
{
  echo "$START"
  echo '## リリース内容（自動更新）'
  echo
  echo '| 項目 | 値 |'
  echo '| --- | --- |'
  echo "| バージョン | \`v$version\`$version_note |"
  echo "| develop の先頭 | \`$head_sha\` |"
  [ -n "$STAGING_URL" ] && echo "| STG | $STAGING_URL |"
  echo
  echo "### 含まれる PR（$(jq length <<<"$prs") 件）"
  echo
  jq -r '.[] | "- #\(.number) \(.title | gsub("@"; "@​")) (by \(.author))"' <<<"$prs"
  if [ "$ahead" -gt 250 ]; then echo; echo "⚠️ コミットが 250 件を超えるため、一部の PR が表示されていない可能性があります"; fi
  echo
  echo "_develop へのマージごとに自動更新されます。この区切りの外側は編集しても保持されます。_"
  echo "$END"
} >"$workdir/auto.md"

cat >"$workdir/manual.md" <<'MANUAL'

## リリース手順

- [ ] version を上げる PR を develop にマージした
- [ ] STG で動作確認した
- [ ] 「Ready for review」にしてレビューを依頼した
- [ ] 承認後、**Create a merge commit** でマージした（承認・マージは人間が行う。App は行わない）
- [ ] 本番デプロイを承認し、疎通確認と GitHub Release を確認した

Ready 後に develop へマージがあると、承認は自動で取り消されます（再承認が必要）。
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
  echo "[dry-run] ${number:+update PR #$number}${number:-create draft PR}: $title"
  cat "$workdir/body.md"
  exit 0
fi

if [ -z "$number" ]; then
  gh pr create --repo "$REPO" --draft --base "$BASE" --head "$HEAD" \
    --title "$title" --body-file "$workdir/body.md" --label release
else
  gh pr edit "$number" --repo "$REPO" --title "$title" --body-file "$workdir/body.md"
fi
