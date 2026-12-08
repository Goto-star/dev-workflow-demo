#!/usr/bin/env bash
# Run with bash tests/release/release-pr.test.sh. All remote reads and writes use the local gh fixture.
set -euo pipefail

root=$(cd "$(dirname "$0")/../.." && pwd)
state=$(mktemp -d)
trap 'rm -rf "$state"' EXIT
export state PATH="$state:$PATH" GH_REPO=test/demo STAGING_URL=''
export GH_TOKEN=test-app BUMP_BRANCH_TOKEN=test-actions
export VERSION=1.2.3 MAIN_VERSION=1.2.3 AHEAD=1
export npm_config_offline=true
cp "$root/tests/release/mock-gh.sh" "$state/gh"
chmod +x "$state/gh"
touch "$state/writes"
run_release() { bash "$root/scripts/release-pr.sh" "$@"; }

# main already reserves .3 (deployment pending), and a prior tag reserves .4.
run_release --dry-run > "$state/preview"
grep -Fq 'v1.2.5' "$state/preview"
test ! -s "$state/writes"

# A published tag also triggers a bump when main has a different version.
RELEASED_TAG=v1.2.3 MAIN_VERSION=1.1.0 run_release
expected=$'tree\ncommit\nrefs/heads/chore/release-v1.2.5\nbump-pr\nrelease-pr'
test "$(cat "$state/writes")" = "$expected"
grep -Fq 'https://example.test/pull/5' "$state/body"

# A second develop push or a staging completion reuses the open bump PR.
: > "$state/writes"
run_release
test "$(cat "$state/writes")" = 'release-pr'
grep -Fq 'https://example.test/pull/5' "$state/body"

# A manually chosen minor version is preserved and does not link the old patch PR.
: > "$state/writes"
VERSION=1.3.0 run_release
test "$(cat "$state/writes")" = 'release-pr'
grep -Fq 'v1.3.0' "$state/body"
if grep -Fq 'https://example.test/pull/5' "$state/body"; then exit 1; fi

# Retry after branch creation. Only the expected tree on a develop ancestor can be reused.
: > "$state/bump-url"
: > "$state/writes"
if ORPHAN_TREE=unrelated-tree run_release 2> "$state/error"; then exit 1; fi
grep -Fq 'changes other than the expected version bump' "$state/error"
test "$(cat "$state/writes")" = 'tree'

: > "$state/writes"
if ORPHAN_TREE=new-tree ANCESTRY=diverged run_release 2> "$state/error"; then exit 1; fi
grep -Fq 'not based on develop' "$state/error"
test ! -s "$state/writes"

ORPHAN_TREE=new-tree run_release
test "$(cat "$state/writes")" = $'tree\nbump-pr\nrelease-pr'
grep -Fq 'https://example.test/pull/5' "$state/body"

# No changes since main.
: > "$state/writes"
AHEAD=0 run_release
test ! -s "$state/writes"
echo 'Release PR regression tests passed.'
