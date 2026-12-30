#!/usr/bin/env bash
set -euo pipefail

# Use system libraries and locally installed drivers.
unset LD_LIBRARY_PATH NIX_LD_LIBRARY_PATH
export SE_OFFLINE=true

if [[ "$(uname -s)" == Darwin ]]; then
  firefox=/Applications/Firefox.app/Contents/MacOS/firefox
elif [[ -x /opt/apps/org.mozilla.firefox-nal/files/firefox ]]; then
  firefox=/opt/apps/org.mozilla.firefox-nal/files/firefox
else
  firefox="$(command -v firefox || command -v firefox-esr || command -v firefox-bin)" || {
    echo 'firefox-mcp: Firefox executable not found' >&2
    exit 1
  }
fi

modules="$HOME/.local/share/mozilla-firefox-mcp/node_modules"
profile="${XDG_DATA_HOME:-$HOME/.local/share}/firefox-mcp/firefox_mcp_profile"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/opencode/geckodriver"

[[ -x "$cache/bin/geckodriver" ]] && PATH="$cache/bin:$PATH"

mkdir -p -m 700 -- "$profile"
touch -- "$profile/.firefox-mcp"

exec "$modules/.bin/firefox-mcp" \
  --firefox-path "$firefox" \
  --profile-path "$profile" \
  --tool-preset slim "$@"
