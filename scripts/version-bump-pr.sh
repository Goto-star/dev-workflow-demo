#!/usr/bin/env bash
# release-pr.sh から、現在の番号が使用済みの場合だけ呼ぶ。標準出力はリリース PR の案内文。
set -euo pipefail

repo=$1 head_sha=$2 version=$3 main_version=$4 workdir=$5 dry_run=$6
mkdir "$workdir/bump"
cd "$workdir/bump"
jq -n --arg version "$version" '{name: "release-version", version: $version}' > package.json
# npm と同じ SemVer 規則で次の patch を選び、既存タグ・本番の番号を飛ばす。
while :; do
  tag=$(npm version patch --no-git-tag-version --ignore-scripts)
  if [ "$tag" != "v$main_version" ] && ! grep -Fxq "$tag" ../tags; then
    break
  fi
done

branch="chore/release-$tag"
pr_url=$(gh pr list --repo "$repo" --base develop --head "$branch" --state open \
  --json url,isCrossRepository --jq '[.[] | select(.isCrossRepository == false)][0].url // empty')
if [ -z "$pr_url" ]; then
  if [ "$dry_run" = true ]; then
    echo " → $tag のバージョン更新 PR を作成予定"
    exit 0
  fi

  api="repos/$repo"
  refs=$(gh api "$api/git/matching-refs/heads/$branch")
  previous=$(jq -r --arg ref "refs/heads/$branch" '.[] | select(.ref == $ref) | .object.sha' <<<"$refs")
  parent=$head_sha
  if [ -n "$previous" ]; then
    # 前回の実行がブランチ作成後に中断した場合。同名の別ブランチは採用しない。
    previous_commit=$(gh api "$api/git/commits/$previous")
    parent=$(jq -er 'select(.parents | length == 1) | .parents[0].sha' <<<"$previous_commit")
    status=$(gh api "$api/compare/$parent...$head_sha" --jq .status)
    if [ "$status" != identical ] && [ "$status" != ahead ]; then
      echo "$branch is not based on develop" >&2
      exit 1
    fi
  fi
  # 2 ファイルを同じ develop コミットから読み、1 コミットで更新する。
  for file in package.json package-lock.json; do
    gh api -H 'Accept: application/vnd.github.raw' "$api/contents/$file?ref=$parent" > "$file"
  done
  npm version "${tag#v}" --ignore-scripts --no-git-tag-version >/dev/null
  base_tree=$(gh api "$api/git/commits/$parent" --jq .tree.sha)
  jq -n --arg base "$base_tree" --rawfile pkg package.json --rawfile lock package-lock.json \
    '{base_tree: $base, tree: [
      {path: "package.json", mode: "100644", type: "blob", content: $pkg},
      {path: "package-lock.json", mode: "100644", type: "blob", content: $lock}
    ]}' > tree.json
  # ブランチ作成だけに Actions トークンを使い、PR 作成には CI を起動できる App を使う。
  write_api() { GH_TOKEN=${BUMP_BRANCH_TOKEN:?BUMP_BRANCH_TOKEN is required} gh api "$@"; }
  tree=$(write_api "$api/git/trees" --input tree.json --jq .sha)
  if [ -n "$previous" ]; then
    if [ "$tree" != "$(jq -r .tree.sha <<<"$previous_commit")" ]; then
      echo "$branch contains changes other than the expected version bump" >&2
      exit 1
    fi
  else
    commit=$(write_api "$api/git/commits" -f message="chore: bump version to $tag" -f tree="$tree" \
      -f "parents[]=$head_sha" --jq .sha)
    write_api "$api/git/refs" -f ref="refs/heads/$branch" -f sha="$commit" --silent
  fi
  pr_url=$(gh pr create --repo "$repo" --base develop --head "$branch" --title "chore: bump version to $tag" \
    --body "次のリリースに向けて package.json と package-lock.json を $tag に更新します。CI と差分を確認してマージしてください。")
fi
echo " → [バージョン更新 PR（${tag}）]($pr_url) を Ready にする前に develop にマージしてください"
