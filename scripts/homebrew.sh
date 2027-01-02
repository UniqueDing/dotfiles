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
    local tool
    local remote="${HOMEBREW_BREW_GIT_REMOTE:-https://github.com/Homebrew/brew}"
    [[ $EUID != 0 && $(uname -s) == Linux ]] || {
        printf 'error: install Homebrew as a non-root Linux user\n' >&2
        return 1
    }
    for tool in git curl tar; do
        command -v "$tool" >/dev/null || { echo "error: Homebrew bootstrap requires $tool" >&2; return 1; }
    done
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
    local prefix=$1 name=$2 desktop
    desktop="$prefix/opt/$name/share/applications/$name.desktop"
    [[ -f "$desktop" ]] || return 0
    homebrew_link "$desktop" "${XDG_DATA_HOME:-$HOME/.local/share}/applications/$name.desktop"
}

# Homebrew registers AppImages itself. The three tarballs only supply binaries.
homebrew_desktop_entry() {
    local exe="$1" name="$2" icon="$3" category="$4"
    local dir="${XDG_DATA_HOME:-$HOME/.local/share}/applications" file
    file="$dir/dotfiles-${exe##*/}.desktop"
    [[ -x "$exe" ]] || return 1
    [[ ! -e "$file" && ! -L "$file" ]] || return 0
    mkdir -p "$dir" || return 1
    cat > "$file" <<EOF
[Desktop Entry]
Type=Application
Name=$name
Exec="$exe" %U
TryExec=$exe
Icon=$icon
Categories=Network;$category;
EOF
}

# Homebrew on macOS resolves local packages by tap name, not file path.
# Stage only these reviewed files, without changing the user's taps or trust list.
homebrew_install_files() (
    local brew=$1 kind=$2 repository tap dir file name
    shift 2
    export HOMEBREW_DEVELOPER=1
    if [[ $(uname -s) != Darwin ]]; then
        "$brew" install "$kind" "$@"
        exit $?
    fi
    repository=$("$brew" --repository) || exit 1
    [[ $repository == /* ]] || exit 1
    tap="$repository/Library/Taps/dotfiles/homebrew-local"
    mkdir -p "${tap%/*}" || exit 1
    mkdir "$tap" || exit 1
    trap 'rm -rf -- "$tap"' EXIT
    git init -q "$tap" || exit 1
    export XDG_CONFIG_HOME="$tap/.config"
    dir=Formula
    [[ $kind != --cask ]] || dir=Casks
    mkdir "$tap/$dir" || exit 1
    local -a packages=()
    for file in "$@"; do
        cp "$file" "$tap/$dir/" || exit 1
        name=${file##*/}
        packages+=("dotfiles/local/${name%.rb}")
    done
    "$brew" trust --tap dotfiles/local || exit 1
    "$brew" install "$kind" "${packages[@]}"
)

homebrew_install_local_casks() {
    local brew=$1 target=$2 tokens token bin prefix suffix=linux
    local -a casks=()
    if [[ $target == macos ]]; then
        suffix=macos
        prefix=$("$brew" --prefix) || return 1
    elif [[ $(uname -m) != x86_64 ]]; then
        printf 'warning: no local Cask for %s\n' "$(uname -m)" >&2
        return 0
    fi
    tokens=$(HOMEBREW_DOTFILES_LOCAL_ONLY=1 HOMEBREW_DOTFILES_TARGET="$target" \
        "$brew" bundle list --cask --file "$DOTFILES_DIR/package/Brewfile") || return 1
    while IFS= read -r token; do
        [[ -n "$token" ]] || continue
        if [[ ! $token =~ ^[a-z0-9-]+-$suffix$ || ! -f "$DOTFILES_DIR/Casks/$token.rb" ]]; then
            printf 'error: unknown local cask: %s\n' "$token" >&2
            return 1
        fi
        if [[ $token == qq-macos && ! -d $prefix/Caskroom/qq-macos &&
              ( -d $prefix/Caskroom/qq || -e /Applications/QQ.app ) ]]; then
            printf 'warning: keeping existing QQ.app; remove the old app before installing qq-macos\n' >&2
            continue
        fi
        casks+=("$DOTFILES_DIR/Casks/$token.rb")
    done <<< "$tokens"
    [[ -n ${casks[0]:-} ]] || return 0
    homebrew_install_files "$brew" --cask "${casks[@]}" || return 1
    [[ $target != macos ]] || return 0
    bin="$("$brew" --prefix)/bin" || return 1
    homebrew_desktop_entry "$bin/firefox" Firefox firefox WebBrowser || return 1
    homebrew_desktop_entry "$bin/telegram-desktop" 'Telegram Desktop' telegram-desktop InstantMessaging || return 1
    if [[ "$target" == arch ]]; then
        homebrew_desktop_entry "$bin/thunderbird" Thunderbird thunderbird Email
    fi
}

# Keep unmanaged fonts out of Homebrew's --adopt/--force path. Caskroom
# artifacts can be files or symlinks back to the real files it manages.
homebrew_font_bundle() {
    local brew=$1 file=$2
    shift 2
    local system fontdir prefix token family font link managed skip
    local -a links=()
    system=$(uname -s)
    case "$system" in
        Linux) fontdir="${HOMEBREW_XDG_DATA_HOME:-$HOME/.local/share}/fonts" ;;
        Darwin) fontdir="$HOME/Library/Fonts" ;;
        *) "$brew" bundle "$@" --file "$file"; return $? ;;
    esac
    prefix=$("$brew" --prefix) || return 1
    local -x HOMEBREW_BUNDLE_CASK_SKIP="${HOMEBREW_BUNDLE_CASK_SKIP:-}"
    while IFS= read -r token; do
        case "$token" in
            font-fira-code-*) family=FiraCode ;;
            font-hack-*) family=Hack ;;
            font-jetbrains-mono-*) family=JetBrainsMono ;;
            font-roboto-mono-*) family=RobotoMono ;;
            font-sauce-code-pro-*) family=SauceCodePro ;;
            font-noto-*) family=Noto ;;
            *) printf 'error: unknown font cask: %s\n' "$token" >&2; return 1 ;;
        esac
        skip=
        if [[ ${HOMEBREW_CASK_OPTS:-} == *--fontdir* ]]; then
            skip="a custom --fontdir is configured"
        else
            links=()
            if [[ -d "$prefix/Caskroom/$token" ]]; then
                while IFS= read -r -d '' link; do links+=("$link"); done \
                    < <(find "$prefix/Caskroom/$token" \( -type l -o -type f \) -print0)
            fi
            for font in "$fontdir"/"$family"*NerdFont*; do
                [[ -e "$font" || -L "$font" ]] || continue
                managed=
                # macOS Bash 3.2 treats an empty array as unset under set -u.
                for link in ${links[@]+"${links[@]}"}; do
                    if [[ "$font" -ef "$link" ]]; then managed=1; break; fi
                done
                if [[ -z "$managed" ]]; then skip="unmanaged file $font"; break; fi
            done
        fi
        if [[ -n "$skip" ]]; then
            HOMEBREW_BUNDLE_CASK_SKIP+=" $token"
            printf 'warning: skipping %s: %s; review the files or custom fontdir, then retry\n' "$token" "$skip" >&2
        fi
    done < <(sed -n 's/^cask "\([^"]*\)".*/\1/p' "$DOTFILES_DIR/modules/desktop/fonts.Brewfile")
    "$brew" bundle "$@" --file "$file"
}

homebrew_mcp_install() {
    local brew=$1 action=$2
    local -x NODE_USE_ENV_PROXY="${NODE_USE_ENV_PROXY:-1}"
    local -a paths=("$DOTFILES_DIR"/Formula/{basic-memory,codegraph,firefox-mcp}.rb)
    case "$(uname -s)" in
        Linux) paths+=("$DOTFILES_DIR"/Formula/{boxes-mcp,computer-use-linux}.rb) ;;
        Darwin) paths+=("$DOTFILES_DIR/Formula/peekaboo.rb") ;;
        *) return 0 ;;
    esac
    # Install from the reviewed checkout, never from a same-named external tap.
    if [[ $action == install ]]; then
        local -x HOMEBREW_NO_INSTALL_UPGRADE=1
    fi
    homebrew_install_files "$brew" --formula "${paths[@]}"
}

homebrew_main() {
    local brew system arg prefix plugin mcp_action=update updating=false
    local -x DOTFILES_PKG_TARGET="${DOTFILES_PKG_TARGET:-}"
    local -a formulas=()
    (( EUID != 0 )) || { printf 'error: run Homebrew as your ordinary user\n' >&2; return 1; }
    system=$(uname -s)
    if [[ $system == Linux && -z "$DOTFILES_PKG_TARGET" ]]; then
        if [[ -f /etc/arch-release ]]; then DOTFILES_PKG_TARGET=arch
        elif homebrew_is_deepin; then DOTFILES_PKG_TARGET=deepin
        fi
    fi
    if ! brew=$(homebrew_bin 2>/dev/null); then
        homebrew_install || return 1
        brew="$HOME/.brew/bin/brew"
    fi
    # build.sh may delegate its update action here. Upgrade only the managed
    # bundle and local formulae (and their dependencies), not all packages.
    if [[ ${1:-} == update ]]; then
        [[ $# == 1 ]] || { printf 'usage: %s update\n' "${BASH_SOURCE[0]}" >&2; return 2; }
        "$brew" update || return $?
        updating=true
        set -- install
    fi
    [[ $# -gt 0 ]] || set -- install --no-upgrade
    # Brew filters unprefixed environment variables before evaluating Brewfiles.
    HOMEBREW_DOTFILES_TARGET="$DOTFILES_PKG_TARGET" homebrew_font_bundle "$brew" "$DOTFILES_DIR/package/Brewfile" "$@" || return $?
    [[ $1 == install ]] || return 0

    if [[ $system == Linux ]]; then
        formulas+=("$DOTFILES_DIR/Formula/clash-party-linux.rb")
        if [[ $(uname -m) == x86_64 && ( $DOTFILES_PKG_TARGET == arch || $DOTFILES_PKG_TARGET == deepin ) ]]; then
            formulas+=("$DOTFILES_DIR/Formula/racket-linux.rb" "$DOTFILES_DIR/Formula/fcitx5.rb")
        fi
    fi
    case "$system/$(uname -m)" in
        Linux/x86_64|Darwin/arm64|Darwin/aarch64) formulas+=("$DOTFILES_DIR/Formula/kanata-controller.rb");;
    esac
    # Allow paths only for this repository's definitions, not for the whole bundle.
    for arg in "$@"; do
        case $arg in
            -h|--help|--dry-run) return 0;;
            --no-upgrade) local -x HOMEBREW_NO_INSTALL_UPGRADE=1; mcp_action=install;;
        esac
    done
    if ((${#formulas[@]})); then
        homebrew_install_files "$brew" --formula "${formulas[@]}" || return $?
    fi
    homebrew_mcp_install "$brew" "$mcp_action" || return $?
    if [[ $system == Darwin ]]; then
        homebrew_install_local_casks "$brew" macos || return 1
    elif [[ $system == Linux ]]; then
        prefix=$("$brew" --prefix) || return 1
        homebrew_setup_desktop "$prefix" clash-party-linux || return 1
        if [[ $DOTFILES_PKG_TARGET == arch || $DOTFILES_PKG_TARGET == deepin ]]; then
            plugin="$prefix/opt/docker-compose/bin/docker-compose"
            if [[ -x "$plugin" ]]; then
                homebrew_link "$plugin" "${DOCKER_CONFIG:-$HOME/.docker}/cli-plugins/docker-compose" ||
                    echo 'warning: existing Docker Compose plugin kept' >&2
            fi
            PATH="$prefix/bin:$prefix/sbin:$PATH" bash "$DOTFILES_DIR/scripts/linux-check.sh" "$DOTFILES_PKG_TARGET"
            homebrew_install_local_casks "$brew" "$DOTFILES_PKG_TARGET" || return 1
            if $updating && [[ $DOTFILES_PKG_TARGET == deepin && $(uname -m) == x86_64 ]]; then
                bash "$DOTFILES_DIR/scripts/sunlogin.sh" update
            fi
        fi
    fi
}

if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    set -euo pipefail
    homebrew_main "$@"
fi
