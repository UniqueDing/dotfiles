# shellcheck source=scripts/homebrew.sh
source "$DOTFILES_DIR/scripts/homebrew.sh"

install_termux_packages() {
    local package
    local -a packages=()
    local file="$DOTFILES_DIR/package/termux.list"
    [[ -f "$file" ]] || { echo "error: termux.list not found" >&2; return 1; }
    while IFS= read -r package || [[ -n "$package" ]]; do
        package="${package%$'\r'}"
        package="${package#"${package%%[![:space:]]*}"}"
        package="${package%"${package##*[![:space:]]}"}"
        [[ -z "$package" || "$package" == \#* ]] || packages+=("$package")
    done < "$file"
    pkg update || return 1
    if ((${#packages[@]})); then pkg i -y "${packages[@]}" || return 1; fi
}

default_pkg_target() {
    if [[ $(uname -s) == Darwin ]]; then echo macos; return; fi
    case "${DISTRIB_ID:-}" in
        Arch|arch|EndeavourOS|endeavouros) echo arch ;;
        Deepin|deepin) echo deepin ;;
        *) echo "usage: $0 pkg <arch|deepin|termux|macos>" >&2; return 1 ;;
    esac
}

run_pkg() {
    local target="${1:-}"
    [[ -n "$target" ]] || target="$(default_pkg_target)" || return 1
    case "$target" in
        arch|deepin)
            [[ $(uname -s) == Linux ]] || { echo "error: pkg $target requires Linux" >&2; return 1; }
            DOTFILES_PKG_TARGET="$target" bash "$DOTFILES_DIR/scripts/homebrew.sh" install --no-upgrade || return 1
            link_linux_configs ;;
        termux) install_termux_packages || return 1; link_linux_configs termux ;;
        macos)
            [[ $(uname -s) == Darwin ]] || { echo 'error: pkg macos requires macOS' >&2; return 1; }
            bash "$DOTFILES_DIR/scripts/homebrew.sh" install --no-upgrade || return 1
            link_macos_configs ;;
        *) echo "error: unknown package target: $target" >&2; return 1 ;;
    esac
}
