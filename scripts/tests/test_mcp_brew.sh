#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -P)
work=$(mktemp -d "${TMPDIR:-/tmp}/mcp-brew.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export HOME="$work/home" PATH="$work/bin:/usr/bin:/bin" LOG="$work/log"
unset DOTFILES_DIR HOMEBREW_NO_INSTALL_UPGRADE HOMEBREW_DEVELOPER
mkdir -p "$HOME" "$work/bin"
cat > "$work/bin/uname" <<'EOF'
#!/bin/bash
case "$1" in -s) echo "$SYSTEM";; -m) echo "$CPU";; *) /usr/bin/uname "$@";; esac
EOF
cat > "$work/bin/brew" <<'EOF'
#!/bin/bash
if [[ $1 == --prefix ]]; then echo "$HOME/brew"; exit; fi
if [[ $1 == --repository ]]; then echo "$HOME/brew"; exit; fi
echo "${HOMEBREW_NO_INSTALL_UPGRADE:-0} ${HOMEBREW_DEVELOPER:-0} $*" >> "$LOG"
if [[ $1 == bundle && $2 == list && $SYSTEM == Darwin ]]; then echo qq-macos; exit; fi
if [[ $1 == install && $SYSTEM == Darwin ]]; then
    tap="$HOME/brew/Library/Taps/dotfiles/homebrew-local"
    [[ $XDG_CONFIG_HOME == "$tap/.config" ]] || exit 4
    dir=Formula
    [[ $2 != --cask ]] || dir=Casks
    shift 2
    for name in "$@"; do
        [[ $name == dotfiles/local/* && -f $tap/$dir/${name##*/}.rb ]] || exit 5
    done
    if [[ $* == *'/codegraph'* ]]; then exit "${FAIL_MCP:-0}"; fi
    exit 0
fi
if [[ $* == *'/Formula/codegraph.rb'* ]]; then
    shift 2
    for f in "$@"; do [[ -f "$f" ]] || exit 5; done
    exit "${FAIL_MCP:-0}"
fi
EOF
chmod +x "$work/bin/"*
for SYSTEM in Linux Darwin; do
    export SYSTEM CPU=arm64 DOTFILES_PKG_TARGET=macos
    [[ $SYSTEM == Darwin ]] || export CPU=aarch64 DOTFILES_PKG_TARGET=arch
    for action in brew update; do
        : > "$LOG"
        bash "$repo/build.sh" "$action" >/dev/null 2>&1
        line=$(grep '/codegraph' "$LOG")
        [[ $line == *'/basic-memory'* && $line == *'/firefox-mcp'* ]]
        if [[ $action == brew ]]; then
            [[ $line == '1 1 install --formula '* ]]
        else
            [[ $line == '0 1 install --formula '* ]]
            grep -q ' update$' "$LOG"
        fi
        if [[ $SYSTEM == Darwin ]]; then
            [[ $line == *'/peekaboo'* && $line != *'/boxes-mcp'* && $line != *'/computer-use-linux'* ]]
            [[ ! -d $HOME/brew/Library/Taps/dotfiles/homebrew-local ]]
            if [[ ! -e /Applications/QQ.app ]]; then grep -q 'install --cask dotfiles/local/qq-macos' "$LOG"; fi
        else
            [[ $line != *'/peekaboo.rb'* && $line == *'/boxes-mcp.rb'* && $line == *'/computer-use-linux.rb'* ]]
        fi
    done
    if FAIL_MCP=42 bash "$repo/build.sh" update >/dev/null 2>&1; then exit 1; else [[ $? == 42 ]]; fi
    [[ ! -d $HOME/brew/Library/Taps/dotfiles/homebrew-local ]]
done
echo 'MCP installation and upgrade routing passed.'
