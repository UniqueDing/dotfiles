#!/usr/bin/env bash
set -euo pipefail

export TMUX_PLUGIN_MANAGER_PATH="$HOME/.local/tmux/plugins/tpm"
if [[ ! -d "$TMUX_PLUGIN_MANAGER_PATH/.git" ]]; then
    git clone https://github.com/tmux-plugins/tpm "$TMUX_PLUGIN_MANAGER_PATH"
fi
"$TMUX_PLUGIN_MANAGER_PATH/bin/install_plugins" || true

export ZIM_HOME="$HOME/.local/zim"
export ZIM_CONFIG_FILE="${XDG_CONFIG_HOME:-$HOME/.config}/zsh/zimrc"
curl -fsSL --create-dirs -o "$ZIM_HOME/zimfw.zsh" \
    https://github.com/zimfw/zimfw/releases/latest/download/zimfw.zsh
zsh -f -c 'source "$ZIM_HOME/zimfw.zsh" init -q' || true
