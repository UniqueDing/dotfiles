CONF_DIR="$DOTFILES_DIR/conf"

# Replace only the former Home Manager link for this exact destination.
link_config() {
    local src="$1" dst="$2" dry="$3" target
    [[ -e "$src" ]] || { printf 'Missing config: %s\n' "$src" >&2; return 1; }
    if [[ -L "$dst" ]]; then
        target="$(readlink "$dst")" || return 1
        [[ "$target" == "$src" ]] && return 0
        if [[ "$target" != /nix/store/*-home-manager-files/"${dst#"$HOME"/}" ]]; then
            printf 'Keeping existing link: %s\n' "$dst" >&2
            return 0
        fi
    elif [[ -e "$dst" ]]; then
        printf 'Keeping existing file or directory: %s\n' "$dst" >&2
        return 0
    fi
    printf 'link %s -> %s\n' "$dst" "$src"
    if [[ "$dry" == false ]]; then
        mkdir -p "${dst%/*}" && ln -sfn "$src" "$dst"
    fi
}

link_dotfiles() {
    local profile=light dry=false manifest src dst only
    case "${1:-}" in light|app) profile="$1"; shift ;; esac
    if [[ "${1:-}" == --dry-run ]]; then dry=true; shift; fi
    [[ $# -eq 0 ]] || { echo 'Usage: bash build.sh dotfiles [light|app] [--dry-run]' >&2; return 2; }

    for manifest in "$DOTFILES_DIR"/modules/*/links; do
        while read -r src dst only; do
            [[ -z "$src" || "$src" == \#* ]] && continue
            [[ -n "$only" && "$only" != "$profile" ]] && continue
            case "$dst" in
                .config/*) dst="${XDG_CONFIG_HOME:-$HOME/.config}/${dst#.config/}" ;;
                *) dst="$HOME/$dst" ;;
            esac
            link_config "$DOTFILES_DIR/$src" "$dst" "$dry" || return 1
        done < "$manifest" || return 1
    done
}

init_conf() {
    local config="${XDG_CONFIG_HOME:-$HOME/.config}" script
    mkdir -p "$config"
    printf '%s\n' "$CONF_DIR" "${1:-}" > "$config/dotfiles"
    for script in "$DOTFILES_DIR"/modules/*/init.sh; do
        bash "$script" || return 1
    done
}

install_theme() {
    local tmp_dir
    tmp_dir="$(mktemp -d)"
    trap 'rm -rf "$tmp_dir"' RETURN

    git clone https://github.com/vinceliuice/Qogir-theme.git "$tmp_dir/Qogir-theme"
    "$tmp_dir/Qogir-theme/install.sh"
    git clone https://github.com/vinceliuice/Qogir-icon-theme.git "$tmp_dir/Qogir-icon-theme"
    "$tmp_dir/Qogir-icon-theme/install.sh"
}

link_rime_configs() {
    local rime_dir="$1"
    local source

    # Replace the legacy directory-level link so generated Rime data remains
    # local while versioned configuration files are linked individually.
    [[ -L "$rime_dir" ]] && rm "$rime_dir"
    mkdir -p "$rime_dir"

    for source in "$CONF_DIR/rime"/*; do
        ln -sfn "$source" "$rime_dir/${source##*/}"
    done
}

link_linux_configs() {
    local data=${XDG_DATA_HOME:-"$HOME/.local/share"}
    mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}"

    ln -sfn "$CONF_DIR/vimrc"                   "$HOME/.vimrc"
    link_ghostty_configs linux || return 1
    # Keep the existing desktop's input-method selection and editable profile.
    if [[ ${1:-} == termux ]]; then
        link_rime_configs "$HOME/.local/share/fcitx5/rime"
    else
        bash "$DOTFILES_DIR/modules/desktop/rime.sh" || return 1
        link_config "$CONF_DIR/fcitx5/themes" "$data/fcitx5/themes" false || return 1
    fi
    configure_sharex linux || return 1
}

configure_sharex() {
    local platform="$1" dir app hotkeys tmp
    local src="$CONF_DIR/sharex"
    case "$platform" in
        macos) dir="$HOME/Documents/ShareX" ;;
        linux) dir="${XDG_CONFIG_HOME:-$HOME/.config}/ShareX" ;;
        *) return 0 ;;
    esac
    app="$dir/ApplicationConfig.json"
    hotkeys="$dir/HotkeysConfig.json"
    if [[ -L "$app" || -L "$hotkeys" ]]; then
        printf 'Refusing ShareX config symlink.\n' >&2
        return 1
    fi
    [[ -f "$app" ]] || return 0
    pgrep -x ShareX >/dev/null && return 0
    # https://github.com/ShareX/ShareX/issues/9457
    tmp="$(mktemp "$dir/.sharex.XXXXXX")" || return 1
    jq -se '.[0] * .[1]' "$app" "$src/application.json" > "$tmp" || { rm -f "$tmp"; return 1; }
    mv "$tmp" "$app" || return 1
    cp "$src/hotkeys-$platform.json" "$hotkeys"
}

link_ghostty_configs() {
    local platform="$1" ghostty_dir config_file config_target config_dir repo_ghostty_dir
    local target_dir target_name managed_common managed_macos managed_linux managed_old
    local include_platform mode temporary

    case "$platform" in
        macos)
            ghostty_dir="$HOME/Library/Application Support/com.mitchellh.ghostty"
            include_platform="$(cd "$CONF_DIR/ghostty" && pwd)/macos.conf" || return 1
            ;;
        linux)
            ghostty_dir="${XDG_CONFIG_HOME:-$HOME/.config}/ghostty"
            include_platform="$(cd "$CONF_DIR/ghostty" && pwd)/linux.conf" || return 1
            if [[ -L "$ghostty_dir" ]]; then
                local resolved_dir expected_dir
                resolved_dir="$(cd "$ghostty_dir" 2>/dev/null && pwd -P)" || {
                    printf 'Refusing dangling Ghostty directory symlink: %s\n' "$ghostty_dir" >&2
                    return 1
                }
                expected_dir="$(cd "$CONF_DIR/ghostty" && pwd -P)" || return 1
                if [[ "$resolved_dir" != "$expected_dir" ]]; then
                    printf 'Refusing unrelated Ghostty directory symlink: %s -> %s\n' "$ghostty_dir" "$resolved_dir" >&2
                    return 1
                fi
                rm "$ghostty_dir" || return 1
            fi
            ;;
        *)
            printf 'Unknown Ghostty platform: %s\n' "$platform" >&2
            return 1
            ;;
    esac

    mkdir -p "$ghostty_dir" || return 1
    if [[ -e "$ghostty_dir/config.ghostty" || -L "$ghostty_dir/config.ghostty" ]]; then
        config_file="$ghostty_dir/config.ghostty"
    elif [[ -e "$ghostty_dir/config" || -L "$ghostty_dir/config" ]]; then
        config_file="$ghostty_dir/config"
    else
        config_file="$ghostty_dir/config.ghostty"
    fi

    if [[ -L "$config_file" ]]; then
        printf 'Refusing Ghostty config symlink: %s\n' "$config_file" >&2
        return 1
    fi
    config_dir="$(cd "$(dirname "$config_file")" 2>/dev/null && pwd -P)" || {
        printf 'Refusing invalid Ghostty config target: %s\n' "$config_file" >&2
        return 1
    }
    target_name="$(basename "$config_file")"
    config_target="$config_dir/$target_name"
    repo_ghostty_dir="$(cd "$CONF_DIR/ghostty" && pwd -P)" || return 1
    case "$config_target" in
        "$repo_ghostty_dir"/*)
            printf 'Refusing to write repo-owned Ghostty config: %s\n' "$config_target" >&2
            return 1
            ;;
    esac
    if [[ -e "$config_target" ]]; then
        if [[ ! -f "$config_target" ]]; then
            printf 'Refusing non-regular Ghostty config target: %s\n' "$config_file" >&2
            return 1
        fi
    else
        : > "$config_target" || return 1
    fi

    managed_common="config-file = \"$(cd "$CONF_DIR/ghostty" && pwd)/config\""
    managed_macos="config-file = \"$(cd "$CONF_DIR/ghostty" && pwd)/macos.conf\""
    managed_linux="config-file = \"$(cd "$CONF_DIR/ghostty" && pwd)/linux.conf\""
    managed_old="config-file = \"$(cd "$CONF_DIR/ghostty" && pwd)/macos-keybinds.conf\""
    target_dir="$(dirname "$config_target")"
    temporary="$(mktemp "$target_dir/.ghostty-config.XXXXXX")" || return 1
    mode="$(stat -c '%a' "$config_target" 2>/dev/null || stat -f '%Lp' "$config_target")" || {
        rm -f "$temporary"
        return 1
    }
    if [[ ! "$mode" =~ ^[0-7]{3,4}$ ]]; then
        printf 'Unexpected mode from stat for %s: %s\n' "$config_target" "$mode" >&2
        rm -f "$temporary"
        return 1
    fi
    if ! awk -v common="$managed_common" -v macos="$managed_macos" \
        -v linux="$managed_linux" -v old="$managed_old" \
        '$0 != common && $0 != macos && $0 != linux && $0 != old { print }' \
        "$config_target" > "$temporary"; then
        rm -f "$temporary"
        return 1
    fi
    printf '%s\n%s\n' "$managed_common" "config-file = \"$include_platform\"" >> "$temporary" || {
        rm -f "$temporary"
        return 1
    }
    chmod "$mode" "$temporary" || { rm -f "$temporary"; return 1; }
    mv "$temporary" "$config_target" || { rm -f "$temporary"; return 1; }
}

link_macos_configs() {
    link_ghostty_configs macos || return 1
    link_rime_configs "$HOME/Library/Rime"
    configure_sharex macos || return 1
    mkdir -p "$HOME/.config/linearmouse"

    ln -sfn "$CONF_DIR/macos/linearmouse/linearmouse.json" \
        "$HOME/.config/linearmouse/linearmouse.json"
}
