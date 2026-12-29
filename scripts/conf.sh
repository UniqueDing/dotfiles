CONF_DIR="$DOTFILES_DIR/conf"

init_conf() {
    mkdir -p "$HOME/.config"
    printf '%s\n' "$DOTFILES_DIR/conf" > "$HOME/.config/dotfiles"
    printf '%s\n' "${1:-}" >> "$HOME/.config/dotfiles"

    rustup default stable || true

    pip config set global.index-url https://mirrors.tuna.tsinghua.edu.cn/pypi/web/simple || true

    go env -w GOPROXY=https://goproxy.io,direct || true

    export TMUX_PLUGIN_MANAGER_PATH="$HOME/.local/tmux/plugins/tpm"
    if [[ ! -d "$TMUX_PLUGIN_MANAGER_PATH/.git" ]]; then
        git clone https://github.com/tmux-plugins/tpm "$TMUX_PLUGIN_MANAGER_PATH"
    fi

    "$TMUX_PLUGIN_MANAGER_PATH/bin/install_plugins" || true

    ya pkg upgrade || true

    bat cache --build || true

    ZIM_HOME="$HOME/.local/zim"
    ZIM_CONFIG_FILE="$HOME/.config/zsh/zimrc"
    curl -fsSL --create-dirs -o "${ZIM_HOME}/zimfw.zsh" \
        https://github.com/zimfw/zimfw/releases/latest/download/zimfw.zsh
    zsh -c "ZIM_HOME=${ZIM_HOME} ZIM_CONFIG_FILE=${ZIM_CONFIG_FILE} source ${ZIM_HOME}/zimfw.zsh init -q" || true

    nvim --headless -c 'Lazy! sync' -c 'qa' || true

    uv tool install code-review-graph || true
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
    mkdir -p "$HOME/.config" "$HOME/.local/share/fcitx5" "$HOME/.config/environment.d"

    ln -sfn "$CONF_DIR/vimrc"                   "$HOME/.vimrc"
    ln -sfn "$CONF_DIR/alacritty"               "$HOME/.config/alacritty"
    link_ghostty_configs linux || return 1
    ln -sfn "$CONF_DIR/wezterm"                 "$HOME/.config/wezterm"
    ln -sfn "$CONF_DIR/fcitx5/config"           "$HOME/.config/fcitx5"
    ln -sfn "$CONF_DIR/environment.d/fcitx.env" "$HOME/.config/environment.d/fcitx.env"
    ln -sfn "$CONF_DIR/fcitx5/themes"           "$HOME/.local/share/fcitx5/themes"
    link_rime_configs "$HOME/.local/share/fcitx5/rime"
    configure_sharex linux || return 1
    #ln -sfn $HOME/dotfiles/conf/rime $HOME/.config/ibus/rime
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
    ln -sfn "$CONF_DIR/wezterm/wezterm.lua" "$HOME/.wezterm.lua"
}

link_windows_configs() {
    mkdir -p "$APPDATA" "$LOCALAPPDATA" "$USERPROFILE/.config"

    link_rime_configs "$APPDATA/Rime"
    ln -sfn "$CONF_DIR/nvim"      "$LOCALAPPDATA/nvim"
    ln -sfn "$CONF_DIR/lazygit"   "$APPDATA/lazygit"
    ln -sfn "$CONF_DIR/yazi"      "$APPDATA/yazi"
    ln -sfn "$CONF_DIR/starship"  "$USERPROFILE/.config/starship"
    ln -sfn "$CONF_DIR/gitconfig" "$USERPROFILE/.gitconfig"
    # If Git Bash symlinks fail on Windows, use junctions for directories instead.
    # cmd //c mklink /J "target" "source"
}

add_windows_terminal_git_bash() {
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command '
$ErrorActionPreference = "Stop"

$settingsPath = Join-Path $env:LOCALAPPDATA "Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
if (-not (Test-Path $settingsPath)) {
    $settingsPath = Join-Path $env:LOCALAPPDATA "Microsoft\Windows Terminal\settings.json"
}

if (-not (Test-Path $settingsPath)) {
    throw "Windows Terminal settings.json not found"
}

$settings = Get-Content $settingsPath -Raw | ConvertFrom-Json
if (-not $settings.profiles) {
    $settings | Add-Member -MemberType NoteProperty -Name profiles -Value ([pscustomobject]@{ list = @() })
}
if (-not $settings.profiles.list) {
    $settings.profiles | Add-Member -MemberType NoteProperty -Name list -Value @()
}

$commandline = "`"C:\Program Files\Git\bin\bash.exe`" --login -i"
$icon = "C:\Program Files\Git\mingw64\share\git\git-for-windows.ico"
$exists = $settings.profiles.list | Where-Object { $_.name -eq "Git Bash" }

if (-not $exists) {
    $settings.profiles.list += [pscustomobject]@{
        guid = "{00000000-0000-0000-0000-000000000001}"
        name = "Git Bash"
        commandline = $commandline
        startingDirectory = "%USERPROFILE%"
        icon = $icon
    }
}

$settings | ConvertTo-Json -Depth 100 | Set-Content -Encoding UTF8 $settingsPath
'
}
