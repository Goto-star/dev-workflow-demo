#!/usr/bin/env bash
# リリース中（develop → main のリリース PR が Ready）は develop へのマージを止める。
# develop 向け PR の head コミットにコミットステータス "Release freeze" を付け、develop の Ruleset で必須にする。
#
#   リリース PR が Draft / なし → success（マージ可）
#   リリース PR が Ready        → failure（マージ不可）。ただし `release-fix` ラベル付きの PR は success
#
# 使い方: scripts/release-freeze.sh [PR 番号]
#   PR 番号を渡すとその PR だけ、省略すると開いている develop 向け PR すべてを判定する
#   （リリース PR の Ready / Draft / クローズ時は全件を付け直し、判定済みの PR の抜け道をなくす）
#   GH_TOKEN : statuses: write と pull-requests: read を持つトークン
#   GH_REPO  : owner/repo
#   DRY_RUN=1: ステータスを付けずに判定結果だけ表示する
set -euo pipefail

CONTEXT='Release freeze'
EXEMPT_LABEL='release-fix'
REPO=${GH_REPO:?GH_REPO is required}
TARGET=${1:-}

release=$(gh pr list --repo "$REPO" --base main --head develop --state open --json number,isDraft,url \
  --jq '[.[] | select(.isDraft | not)] | first // empty')
if [ -n "$release" ]; then
  release_number=$(jq -r .number <<<"$release")
  release_url=$(jq -r .url <<<"$release")
  echo "Release in progress: #$release_number (develop is frozen)"
else
  echo "No release in progress"
fi

if [ -n "$TARGET" ]; then
  prs=$(gh pr view "$TARGET" --repo "$REPO" --json number,headRefOid,baseRefName,state,labels \
    --jq '[select(.baseRefName == "develop" and .state == "OPEN")]')
else
  prs=$(gh pr list --repo "$REPO" --base develop --state open --limit 200 --json number,headRefOid,labels)
fi

jq -c '.[]' <<<"$prs" | while read -r pr; do
  number=$(jq -r .number <<<"$pr")
  sha=$(jq -r .headRefOid <<<"$pr")
  exempt=$(jq --arg l "$EXEMPT_LABEL" '[.labels[].name] | index($l) != null' <<<"$pr")
  target_url="${GITHUB_SERVER_URL:-https://github.com}/$REPO/blob/develop/docs/release-flow.md"
  if [ -z "$release" ]; then
    state=success desc='リリース中ではありません'
  elif [ "$exempt" = true ]; then
    state=success desc="リリース中（#${release_number}）。$EXEMPT_LABEL のため許可" target_url=$release_url
  else
    state=failure desc="リリース中（#${release_number}）のため develop はフリーズ中" target_url=$release_url
  fi
  if [ "${DRY_RUN:-}" = 1 ]; then
    echo "[dry-run] #$number ($sha): $state - $desc"
    continue
  fi
  gh api --silent -X POST "repos/$REPO/statuses/$sha" \
    -f state="$state" -f context="$CONTEXT" -f description="$desc" -f target_url="$target_url"
  echo "#$number ($sha): $state - $desc"
done
