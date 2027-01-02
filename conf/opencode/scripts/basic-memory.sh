#!/usr/bin/env bash
set -euo pipefail

unset http_proxy https_proxy all_proxy HTTP_PROXY HTTPS_PROXY ALL_PROXY
export BASIC_MEMORY_NO_PROMOS=1

. "$(dirname -- "${BASH_SOURCE[0]}")/mcp-homebrew.sh"
if bin="$(mcp_homebrew_binary basic-memory)"; then
  exec "$bin" mcp "$@"
fi
export PATH="${UV_TOOL_BIN_DIR:-${XDG_BIN_HOME:-$HOME/.local/bin}}:$PATH"
exec basic-memory mcp "$@"
