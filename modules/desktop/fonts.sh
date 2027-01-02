install_nerd_fonts() {
    local FONT_VERSION="v3.4.0" FONT_NAME FONT_URL archive failed=0
    local -a FONT_NAMES=("FiraCode" "Hack" "JetBrainsMono" "RobotoMono" "SourceCodePro" "Noto")
    echo "Downloading and installing Nerd Fonts..."
    mkdir -p "$FONT_DIR" "$HOME/.cache" || return 1
    for FONT_NAME in "${FONT_NAMES[@]}"; do
        FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/download/$FONT_VERSION/$FONT_NAME.zip"
        archive=$(mktemp "$HOME/.cache/dotfiles-font.XXXXXXXX") || return 1
        if ! curl -fL "$FONT_URL" -o "$archive"; then
            echo "Download failed for $FONT_NAME. Please check your network connection or font name!" >&2
            rm -f -- "$archive"
            failed=1
            continue
        fi
        if unzip -n "$archive" -d "$FONT_DIR"; then
            echo "$FONT_NAME font installed to $FONT_DIR (existing files kept)."
        else
            echo "Failed to extract $FONT_NAME." >&2
            failed=1
        fi
        rm -f -- "$archive"
    done
    (( failed == 0 ))
}

install_termux_fonts() {
    local FONT_DIR="$HOME/.local/share/fonts"
    install_nerd_fonts || return 1
    fc-cache -fv
}

install_fonts() {
    local target="${1:-}" brew
    [[ -n "$target" ]] || target="$(default_pkg_target)" || return 1
    case "$target" in
    termux) install_termux_fonts ;;
    deepin|arch|macos)
        case "$target/$(uname -s)" in
            macos/Darwin|arch/Linux|deepin/Linux) ;;
            *) echo "error: fonts $target requires its native platform" >&2; return 1 ;;
        esac
        brew="$(homebrew_bin)" || return 1
        homebrew_font_bundle "$brew" "$DOTFILES_DIR/modules/desktop/fonts.Brewfile" install --no-upgrade
        ;;
    *)
        echo "error: unknown font target: $target" >&2
        return 1
        ;;
    esac
}
