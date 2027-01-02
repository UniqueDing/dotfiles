#!/usr/bin/env bash
# Shared service entry point; service managers supply the desktop/session environment.
set -eu
DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$(dirname "$0")/.." && pwd -P)}"
export DOTFILES_DIR
. "$DOTFILES_DIR/scripts/homebrew.sh"
brew=$(homebrew_bin)
prefix=$("$brew" --prefix)
export PATH="$prefix/bin:$prefix/sbin:$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:${PATH:-}"
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
case "${1:-}" in
    opencode-check) exec ssh-add -l ;;
    opencode-serve)
        exec zsh -f -c 'set -a; source "$XDG_CONFIG_HOME/zsh/env.local.zsh" && unset OPENCODE_SERVER_PASSWORD && exec opencode serve --hostname 0.0.0.0 --port "$OPENCODE_PORT"' ;;
    glances-server) exec glances -w --disable-webui --disable-plugins all --enable-plugins cpu,gpu,network,sensors,mem,fs ;;
    bing-wallpaper) umask 077; exec python3 "$DOTFILES_DIR/modules/desktop/bing-wallpaper.py" --market "${BING_WALLPAPER_MARKET:-en-US}" --keep 8 ;;
    *) printf 'unknown service: %s\n' "${1:-}" >&2; exit 2 ;;
esac
