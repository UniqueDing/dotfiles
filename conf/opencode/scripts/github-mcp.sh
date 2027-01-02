#!/usr/bin/env bash
set -euo pipefail

if [[ -z "${GITHUB_PERSONAL_ACCESS_TOKEN:-}" ]]; then
  GITHUB_PERSONAL_ACCESS_TOKEN="$(gh auth token 2>/dev/null || true)"
fi
export GITHUB_PERSONAL_ACCESS_TOKEN
if ! command -v github-mcp-server >/dev/null; then
  bin="${XDG_CACHE_HOME:-$HOME/.cache}/opencode/github-mcp-server/bin/github-mcp-server"
  [[ ! -x "$bin" ]] || exec "$bin" stdio "$@"
fi
exec github-mcp-server stdio "$@"
