#!/usr/bin/env bash
# Safe to source for paths; only direct execution manages the bundle.
DOTFILES_DIR="${DOTFILES_DIR:-$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd -P)}"

homebrew_is_deepin() (
    [[ "$(uname -s)" == Linux && -r /etc/os-release ]] || return 1
    . /etc/os-release
    [[ "${ID:-}" == deepin ]]
)

homebrew_bin() {
    local PATH="$PATH"
    if [[ $(uname -s) == Linux ]]; then
        PATH="$HOME/.brew/bin:$PATH"
    else
        PATH="$PATH:$HOME/.brew/bin"
    fi
    PATH="$PATH:/home/linuxbrew/.linuxbrew/bin:/opt/homebrew/bin:/usr/local/bin"
    command -v brew || { printf 'error: install Homebrew first\n' >&2; return 1; }
}

# Accept an existing link only if it points to the expected target.
homebrew_link() {
    local target=$1 link=$2
    if [[ ! -e "$link" && ! -L "$link" ]]; then
        mkdir -p "${link%/*}" && ln -s "$target" "$link"
    elif [[ ! -L "$link" || $(readlink "$link") != "$target" ]]; then
        printf 'error: refusing to replace %s\n' "$link" >&2
        return 1
    fi
}

homebrew_install() {
    local repo="$HOME/.brew/Homebrew" brew="$HOME/.brew/bin/brew"
    local remote="${HOMEBREW_BREW_GIT_REMOTE:-https://github.com/Homebrew/brew}"
    [[ $EUID != 0 && $(uname -s) == Linux ]] || {
        printf 'error: install Homebrew as a non-root Linux user\n' >&2
        return 1
    }
    if [[ ! -e "$repo" && ! -L "$repo" ]]; then
        git clone --depth=1 "$remote" "$repo" || return 1
    fi
    [[ -d "$repo/.git" && -x "$repo/bin/brew" ]] || {
        printf 'error: existing Homebrew repository is incomplete: %s\n' "$repo" >&2
        return 1
    }
    homebrew_link ../Homebrew/bin/brew "$brew" || return 1
    "$brew" --version >/dev/null || return 1
    printf 'Homebrew installed at %s\n' "$HOME/.brew"
}

homebrew_prefix() {
    local binary formula=${1:-} prefix
    if (( EUID == 0 )); then
        # Read standard payloads; never execute user Brew as root.
        case "$(uname -s)/$(uname -m)" in
            Linux/*)
                prefix="$(getent passwd "$(stat -c %U "$DOTFILES_DIR")" 2>/dev/null | cut -d: -f6)/.brew";;
            Darwin/arm64|Darwin/aarch64) prefix=/opt/homebrew;;
            Darwin/x86_64) prefix=/usr/local;;
            *) printf 'error: unsupported native Homebrew prefix\n' >&2; return 1;;
        esac
        if [[ -n "$formula" ]]; then printf '%s/opt/%s\n' "$prefix" "${formula##*/}"
        else printf '%s\n' "$prefix"; fi
        return
    fi
    binary=$(homebrew_bin) || return 1
    "$binary" --prefix ${formula:+"$formula"}
}

homebrew_setup_desktop() {
    local desktop name=clash-party-linux.desktop
    desktop="$("$1" --prefix)/opt/clash-party-linux/share/applications/$name" || return 1
    [[ -f "$desktop" ]] || return 0
    homebrew_link "$desktop" "${XDG_DATA_HOME:-$HOME/.local/share}/applications/$name"
}

homebrew_main() {
    local brew system arg
    local -a formulas=()
    (( EUID != 0 )) || { printf 'error: run Homebrew as your ordinary user\n' >&2; return 1; }
    if ! brew=$(homebrew_bin 2>/dev/null); then
        homebrew_install || return 1
        brew="$HOME/.brew/bin/brew"
    fi
    [[ $# -gt 0 ]] || set -- install --no-upgrade
    "$brew" bundle "$@" --file "$DOTFILES_DIR/package/Brewfile" || return $?
    [[ $1 == install ]] || return 0

    system=$(uname -s)
    if [[ $system == Linux ]]; then
        formulas+=("$DOTFILES_DIR/Formula/clash-party-linux.rb")
    fi
    case "$system/$(uname -m)" in
        Linux/x86_64|Darwin/arm64|Darwin/aarch64) formulas+=("$DOTFILES_DIR/Formula/kanata-controller.rb");;
    esac
    ((${#formulas[@]})) || return 0

    # Allow paths only for the local formulas, not for the whole bundle.
    for arg in "$@"; do
        case $arg in
            -h|--help|--dry-run) return 0;;
            --no-upgrade) local -x HOMEBREW_NO_INSTALL_UPGRADE=1;;
        esac
    done
    HOMEBREW_DEVELOPER=1 "$brew" install --formula "${formulas[@]}" || return $?
    if [[ $system == Linux ]]; then
        homebrew_setup_desktop "$brew"
    fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    set -euo pipefail
    homebrew_main "$@"
fi
