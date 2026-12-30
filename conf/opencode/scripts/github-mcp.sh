#!/usr/bin/env bash
set -euo pipefail

cache="${XDG_CACHE_HOME:-$HOME/.cache}/opencode"
bin="$cache/github-mcp-server/bin/github-mcp-server"
if [[ -z "${GITHUB_PERSONAL_ACCESS_TOKEN:-}" ]]; then
  GITHUB_PERSONAL_ACCESS_TOKEN="$(gh auth token 2>/dev/null || true)"
fi
export GITHUB_PERSONAL_ACCESS_TOKEN
exec "$bin" stdio "$@"
