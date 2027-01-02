#!/usr/bin/env bash
set -euo pipefail

unset LD_LIBRARY_PATH NIX_LD_LIBRARY_PATH
export LC_ALL=C LIBVIRT_URI=qemu:///system BOXES_INPUT_BACKEND=qmp
export BOXES_ARTIFACT_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/opencode/boxes-mcp"
. "$(dirname -- "${BASH_SOURCE[0]}")/mcp-homebrew.sh"
if bin="$(mcp_homebrew_binary boxes-mcp)"; then
  exec "$bin" "$@"
fi
current="$HOME/.local/share/boxes-mcp-current/dist/src/index.js"
[[ -f "$current" ]] || current="$HOME/.local/share/boxes-mcp/dist/src/index.js"
exec node "$current" "$@"
