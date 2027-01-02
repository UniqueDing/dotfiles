#!/usr/bin/env bash
set -euo pipefail

# Use system libraries and locally installed drivers.
unset LD_LIBRARY_PATH NIX_LD_LIBRARY_PATH
export SE_OFFLINE=true

if [[ "$(uname -s)" == Darwin ]]; then
  firefox=/Applications/Firefox.app/Contents/MacOS/firefox
elif command -v firefox >/dev/null; then
  firefox="$(command -v firefox)"
elif [[ -x /opt/apps/org.mozilla.firefox-nal/files/firefox ]]; then
  firefox=/opt/apps/org.mozilla.firefox-nal/files/firefox
else
  firefox="$(command -v firefox-esr || command -v firefox-bin)" || {
    echo 'firefox-mcp: Firefox executable not found' >&2
    exit 1
  }
fi

. "$(dirname -- "${BASH_SOURCE[0]}")/mcp-homebrew.sh"
bin="$HOME/.local/share/mozilla-firefox-mcp/node_modules/.bin/firefox-mcp"
if brew_bin="$(mcp_homebrew_binary firefox-mcp)"; then
  bin="$brew_bin"
fi
profile="${XDG_DATA_HOME:-$HOME/.local/share}/firefox-mcp/firefox_mcp_profile"
if ! command -v geckodriver >/dev/null; then
  cache="${XDG_CACHE_HOME:-$HOME/.cache}/opencode/geckodriver/bin"
  [[ ! -x "$cache/geckodriver" ]] || PATH="$cache:$PATH"
fi
mkdir -p -m 700 -- "$profile"
touch -- "$profile/.firefox-mcp"

exec "$bin" \
  --firefox-path "$firefox" \
  --profile-path "$profile" \
  --tool-preset slim "$@"
