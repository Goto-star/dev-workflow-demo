#!/usr/bin/env bash
# gh fixture for release-pr.test.sh. Reject unexpected calls and model only the test repository.
set -euo pipefail
: "${state:?Test fixture directory required}"

args=" $* "
has() { [[ "$args" == *" $1 "* ]]; }
option() {
  local key=$1
  shift
  while [ "$#" -ge 2 ]; do
    if [ "$1" = "$key" ]; then echo "$2"; return; fi
    shift
  done
  return 1
}
record() {
  test "$GH_TOKEN" = "$1"
  echo "$2" >> "$state/writes"
}

if [ "$1" = api ]; then
  for arg in "$@"; do
    case "$arg" in repos/test/demo/*) endpoint=${arg#repos/test/demo/}; break ;; esac
  done
  case "$endpoint" in
    commits/develop) echo head ;;
    compare/main...head) jq -nc --argjson n "$AHEAD" '{ahead_by: $n, commits: []}' ;;
    'tags?per_page=100')
      if [ -n "${RELEASED_TAG:-}" ]; then echo "$RELEASED_TAG"; fi
      echo 'v1.2.4' ;;
    'contents/package.json?ref=main') jq -nc --arg v "$MAIN_VERSION" '{version:$v}' ;;
    'contents/package.json?ref=head'|'contents/package.json?ref=ancestor') jq -nc --arg v "$VERSION" '{name:"demo",version:$v}' ;;
    'contents/package-lock.json?ref=head'|'contents/package-lock.json?ref=ancestor')
      jq -nc --arg v "$VERSION" '{name:"demo",version:$v,lockfileVersion:3,packages:{"":{name:"demo",version:$v}}}' ;;
    git/matching-refs/heads/chore/release-v1.2.5)
      if [ -n "${ORPHAN_TREE:-}" ]; then
        echo '[{"ref":"refs/heads/chore/release-v1.2.5","object":{"sha":"orphan"}}]'
      else
        echo '[]'
      fi ;;
    git/commits/orphan) jq -nc --arg sha "$ORPHAN_TREE" '{parents:[{sha:"ancestor"}],tree:{sha:$sha}}' ;;
    compare/ancestor...head) echo "${ANCESTRY:-ahead}" ;;
    git/commits/head|git/commits/ancestor) echo base-tree ;;
    git/trees)
      record test-actions tree
      jq -e '.base_tree == "base-tree" and
        (.tree | map(.path) | sort) == ["package-lock.json","package.json"] and
        all(.tree[]; (.content | fromjson | .version) == "1.2.5") and
        (.tree[] | select(.path == "package-lock.json") | .content | fromjson | .packages[""].version) == "1.2.5"' \
        "$(option --input "$@")" >/dev/null
      echo new-tree ;;
    git/commits)
      has 'tree=new-tree'
      has 'parents[]=head'
      record test-actions commit
      echo new-commit ;;
    git/refs)
      has 'sha=new-commit'
      has 'ref=refs/heads/chore/release-v1.2.5'
      record test-actions refs/heads/chore/release-v1.2.5 ;;
    *) echo "Unexpected API endpoint $endpoint" >&2; exit 1 ;;
  esac
  exit 0
fi

test "$1" = pr
has '--repo test/demo'
case "$2" in
  list)
    if has '--base develop --head chore/release-v1.2.5'; then
      if [ -f "$state/bump-url" ]; then cat "$state/bump-url"; fi
    else
      has '--base main --head develop'
      echo '[]'
    fi ;;
  create)
    if has '--base develop --head chore/release-v1.2.5'; then
      record test-app bump-pr
      echo 'https://example.test/pull/5' | tee "$state/bump-url"
    else
      has '--base main --head develop'
      has --draft
      record test-app release-pr
      cp "$(option --body-file "$@")" "$state/body"
    fi ;;
  *) echo "Unexpected PR command $2" >&2; exit 1 ;;
esac
