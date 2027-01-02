#!/usr/bin/env bash
set -euo pipefail

DOTFILES_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"

# Keep package and service management explicit and independent.
if [[ "${1:-}" == brew ]]; then
    shift
    exec bash "$DOTFILES_DIR/scripts/homebrew.sh" "$@"
fi

if [[ "${1:-}" == services ]]; then
    shift
    exec bash "$DOTFILES_DIR/scripts/services.sh" "$@"
fi

if [[ "${1:-}" == remote || "${1:-}" == remote-access ]]; then
    shift
    exec bash "$DOTFILES_DIR/scripts/remote-access.sh" "$@"
fi

# shellcheck source=scripts/conf.sh
source "$DOTFILES_DIR/scripts/conf.sh"
source "$DOTFILES_DIR/modules/opencode/install.sh"
# shellcheck source=scripts/pkg.sh
source "$DOTFILES_DIR/scripts/pkg.sh"
source "$DOTFILES_DIR/modules/desktop/fonts.sh"
# shellcheck source=kanata/kanata.sh
source "$DOTFILES_DIR/kanata/kanata.sh"

if [[ -f /etc/lsb-release ]]; then
    # shellcheck disable=SC1091
    source /etc/lsb-release
elif [[ -z ${DISTRIB_ID:-} && -r /etc/os-release ]]; then
    DISTRIB_ID="$(. /etc/os-release; printf '%s' "$ID")"
fi

usage() {
    cat <<EOF
Usage: $0 <command> [args]

Commands:
  dotfiles [light|app] [--dry-run]  Link shared configs without installing packages
  conf                 Initialize plugins and user tools after linking configs
  pkg [target]         Install via Brew on Arch, Deepin and macOS; link configs
                       targets: arch, deepin, termux, macos
  fonts [target]       Install fonts for target, defaults by distro
  sdk                  Initialize the Android SDK
  bw [args]            Run scripts/bw.sh with forwarded args
  brew [args]          Manage Brewfile and local formulae; defaults to install --no-upgrade
  services [args]      Manage user services or explicitly enable Docker or Sunlogin
  remote [args]        Manage native Xray/frpc services
  all [light|app]      Install Brew packages, link configs, install service files and initialize plugins
  theme                Install Qogir themes
  update               Update managed packages (opted-in Sunlogin may restart)
  kanata [target]      Prepare, install, and start Kanata for the current platform
                         targets: linux, other, arch, macos
  opencode [install|help|update] Manage OpenCode skills and Brew MCP tools
EOF
}

use_brew_path() {
    local brew
    brew="$(homebrew_bin)" || return 1
    local prefix
    prefix="$("$brew" --prefix)" || return 1
    export PATH="$prefix/bin:$prefix/sbin:$HOME/.local/bin:$PATH"
}

run_sdk() {
    local brew prefix
    brew="$(homebrew_bin)" || return 1
    prefix="$("$brew" --prefix)" || return 1
    ANDROID_BREW_PREFIX="$prefix" "$DOTFILES_DIR/modules/dev/android-sdk.sh"
}

run_bw() {
    "$DOTFILES_DIR/scripts/bw.sh" "$@"
}

main() {
    local command="${1:-}"
    shift || true

    case "$command" in
    dotfiles)
        link_dotfiles "$@"
        ;;
    conf)
        use_brew_path
        init_conf "${1:-}"
        ;;
    pkg)
        run_pkg "${1:-}"
        ;;
    fonts)
        install_fonts "${1:-}"
        ;;
    sdk)
        run_sdk
        ;;
    bw)
        run_bw "$@"
        ;;
    all)
        local profile="${1:-light}"
        [[ $# -le 1 && ( "$profile" == light || "$profile" == app ) ]] || { usage >&2; return 2; }
        bash "$DOTFILES_DIR/scripts/homebrew.sh" install --no-upgrade
        use_brew_path
        link_dotfiles "$profile"
        DOTFILES_PROFILE="$profile" bash "$DOTFILES_DIR/scripts/services.sh" install
        init_conf "$profile"
        ;;
    theme)
        install_theme
        ;;
    update)
        exec bash "$DOTFILES_DIR/scripts/homebrew.sh" update "$@"
        ;;
    kanata)
        case "$(uname -s)" in Linux|Darwin) ;; *) echo 'Use the standalone Kanata installer on other platforms.' >&2; return 2 ;; esac
        install_kanata install "${1:-}"
        ;;
    opencode)
        case "${1:-install}" in install|update) use_brew_path ;; esac
        install_opencode_environment "$@"
        ;;
    -h|--help|help|"")
        usage
        ;;
    *)
        echo "error: unknown command '$command'" >&2
        usage >&2
        exit 1
        ;;
    esac
}

main "$@"
