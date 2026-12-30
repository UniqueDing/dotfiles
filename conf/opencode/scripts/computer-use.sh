#!/usr/bin/env bash
set -euo pipefail

if [[ "$(uname -s)" == Darwin ]]; then
  exec "$HOME/.local/share/peekaboo/node_modules/.bin/peekaboo" mcp --allow-foreground "$@"
fi

. /etc/os-release
export COMPUTER_USE_LINUX_ENABLE_SHELL=0

bin="$HOME/.local/share/computer-use-linux/node_modules/@agent-sh/computer-use-linux/npm/bin/computer-use-linux-linux-x64"

case "$ID" in
  arch|endeavouros)
    exec "$bin" "${@:-mcp}"
    ;;
  deepin)
    runtime="${XDG_CACHE_HOME:-$HOME/.cache}/opencode/computer-use-runtime"
    if [[ ! -x "$runtime/bin/computer-use-runtime" ]]; then
      dir="$(dirname -- "$(readlink -f -- "$0")")"
      nix build --offline --impure \
        --file "$dir/computer-use-runtime.nix" \
        --out-link "$runtime"
    fi
    exec "$runtime/bin/computer-use-runtime" "$bin" "${@:-mcp}"
    ;;
  *)
    echo "unsupported distro: ${ID:-unknown}" >&2
    exit 1
    ;;
esac
