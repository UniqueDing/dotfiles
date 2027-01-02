#!/usr/bin/env bash
# Resolve the config directory physically before traversing to the repository.
_mcp_script_dir="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
. "$_mcp_script_dir/../../../scripts/homebrew.sh"
unset _mcp_script_dir

mcp_homebrew_binary() {
  local brew prefix
  brew="$(homebrew_bin 2>/dev/null)" &&
    prefix="$("$brew" --prefix 2>/dev/null)" &&
    [[ -x "$prefix/bin/$1" ]] &&
    printf '%s\n' "$prefix/bin/$1"
}
