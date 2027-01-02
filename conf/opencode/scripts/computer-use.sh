#!/usr/bin/env bash
set -euo pipefail

. "$(dirname -- "${BASH_SOURCE[0]}")/mcp-homebrew.sh"
system="$(uname -s)"
if [[ "$system" == Darwin ]]; then
  bin="$HOME/.local/share/peekaboo/node_modules/.bin/peekaboo"
  if brew_bin="$(mcp_homebrew_binary peekaboo)"; then
    bin="$brew_bin"
  fi
  exec "$bin" mcp --allow-foreground "$@"
fi

export COMPUTER_USE_LINUX_ENABLE_SHELL=0
unset LD_LIBRARY_PATH NIX_LD_LIBRARY_PATH
bin="$HOME/.local/share/computer-use-linux/node_modules/.bin/computer-use-linux"
if brew_bin="$(mcp_homebrew_binary computer-use-linux)"; then
  bin="$brew_bin"
elif [[ ! -x "$bin" ]]; then
  # Older installations expose the native binary directly.
  case "$(uname -m)" in
    x86_64) arch=x64 ;;
    aarch64|arm64) arch=arm64 ;;
    *) echo 'computer-use: unsupported architecture' >&2; exit 1 ;;
  esac
  bin="$HOME/.local/share/computer-use-linux/node_modules/@agent-sh/computer-use-linux/npm/bin/computer-use-linux-linux-$arch"
fi
if (($# == 0)); then set -- mcp; fi
exec "$bin" "$@"
