#!/usr/bin/env bash
# デプロイ後の疎通確認: トップページが 200 を返し、/version.json の commit/env が期待値と一致するか
# usage: smoke-test.sh <base-url> <expected-commit-sha> <expected-env>
set -euo pipefail
url="${1:?base url}"; expected_sha="${2:?sha}"; expected_env="${3:?env}"

for _ in $(seq 1 12); do
  if curl -fsS -o /dev/null "$url/"; then
    info=$(curl -fsS -H 'Cache-Control: no-cache' "$url/version.json" || echo '{}')
    commit=$(echo "$info" | jq -r '.commit // empty')
    env_name=$(echo "$info" | jq -r '.env // empty')
    if [ "$commit" = "$expected_sha" ] && [ "$env_name" = "$expected_env" ]; then
      echo "OK: $url serves $expected_env @ $commit"
      exit 0
    fi
    echo "waiting... (got env=$env_name commit=$commit)"
  fi
  sleep 5
done
echo "::error::smoke test failed for $url (expected $expected_env @ $expected_sha)"
exit 1
