#!/usr/bin/env bash
# Install definitions without contacting a service manager. Control is explicit.
set -eu
DOTFILES_DIR="${DOTFILES_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)}"
export DOTFILES_DIR
usage() { echo 'usage: bash scripts/services.sh install [--dry-run] | start|restart|status [service] | enable docker|sunlogin'; }
enable_docker() {
    local brew prefix state unit
    for unit in sh.brew.docker-engine.service homebrew.docker-engine.service; do
        if systemctl --system is-active --quiet "$unit"; then
            if systemctl --system is-enabled --quiet "$unit"; then
                echo 'Brew Docker Engine is already running and enabled.'
                return 0
            fi
            echo "$unit is running but not enabled; leaving it untouched." >&2
            return 1
        fi
    done
    # A stopped but enabled service or socket can start a second daemon later.
    state=$(systemctl --system show docker.service docker.socket -p ActiveState -p UnitFileState --value) || return 1
    if grep -Eq '^(active|activating|reloading|enabled|enabled-runtime)$' <<< "$state" ||
       systemctl --user is-active --quiet docker.service docker.socket ||
       systemctl --user is-enabled --quiet docker.service docker.socket ||
       [[ -S /var/run/docker.sock || -S ${XDG_RUNTIME_DIR:-/nonexistent}/docker.sock ]]; then
        echo 'Existing Docker service or socket detected; refusing to enable a second daemon.' >&2
        return 1
    fi
    source "$DOTFILES_DIR/scripts/homebrew.sh"
    brew=$(homebrew_bin) || return 1
    prefix=$("$brew" --prefix) || return 1
    [[ -x "$prefix/opt/docker-engine/bin/dockerd" ]] || {
        echo 'Missing Brew Docker Engine. Run bash build.sh brew first.' >&2
        return 1
    }
    echo "Starting Docker as root trusts the owner of $prefix. Cancel if this prefix is not trusted." >&2
    sudo --preserve-env=HOME "$brew" services start docker-engine
}
[[ $# -ge 1 ]] || { usage >&2; exit 2; }
command=$1; shift
case "$command" in
    help|-h|--help) [[ $# -eq 0 ]] || { usage >&2; exit 2; }; usage; exit 0 ;;
    enable)
        [[ $# -eq 1 && $(uname -s) == Linux ]] || { usage >&2; exit 2; }
        [[ $EUID != 0 ]] || { echo 'Run as your regular Brew user, not root.' >&2; exit 1; }
        case "$1" in
            docker) enable_docker ;;
            sunlogin) exec bash "$DOTFILES_DIR/scripts/sunlogin.sh" enable ;;
            *) usage >&2; exit 2 ;;
        esac
        exit ;;
    install)
        if [[ $# -eq 1 && ( $1 == --help || $1 == -h ) ]]; then usage; exit 0; fi
        [[ $# -eq 0 || ( $# -eq 1 && $1 == --dry-run ) ]] || { usage >&2; exit 2; }
        exec python3 "$DOTFILES_DIR/services/install.py" "$@" ;;
    start|restart|status) [[ $# -le 1 ]] || { usage >&2; exit 2; } ;;
    *) usage >&2; exit 2 ;;
esac
names='opencode-serve syncthing glances-server bing-wallpaper ai-docs-caddy'
if [[ $# -eq 1 ]]; then
    case " $names " in *" $1 "*) names=$1 ;; *) usage >&2; exit 2 ;; esac
else
    names='opencode-serve syncthing ai-docs-caddy'
    if [[ $(uname -s) == Linux && -L "${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user/timers.target.wants/bing-wallpaper.timer" ]]; then
        names="$names bing-wallpaper"
    fi
fi
os=$(uname -s)
case "$os" in
    Linux|Darwin) ;;
    *) echo 'unsupported operating system' >&2; exit 1 ;;
esac
domain="gui/$(id -u)"
check_legacy_service() {
    local name=$1 label
    if [[ $os == Linux ]]; then
        if systemctl --user is-active --quiet "$name.service"; then
            echo "Stop the existing service first: systemctl --user stop $name.service" >&2
            exit 1
        fi
    else
        for label in "$name" "org.nix-community.home.$name"; do
            if launchctl print "$domain/$label" >/dev/null 2>&1; then
                echo "Unload the existing service first: launchctl bootout $domain/$label" >&2
                exit 1
            fi
        done
    fi
}

if [[ " $names " == *" syncthing "* || " $names " == *" ai-docs-caddy "* ]]; then
    source "$DOTFILES_DIR/scripts/homebrew.sh"
    if [[ $command != status ]]; then
        for name in syncthing ai-docs-caddy; do
            if [[ " $names " == *" $name "* ]]; then check_legacy_service "$name"; fi
        done
    fi
    brew=$(homebrew_bin)
    if [[ $command != status && " $names " == *" ai-docs-caddy "* ]]; then
        config="${XDG_CONFIG_HOME:-$HOME/.config}/caddy/Caddyfile"
        [[ -f "$config" ]] || { echo "Missing $config; run bash build.sh services install first" >&2; exit 1; }
        prefix=$("$brew" --prefix)
        homebrew_link "$config" "$prefix/etc/Caddyfile"
    fi
fi
if [[ $os == Linux && $command != status && $names != syncthing && $names != ai-docs-caddy ]]; then
    systemctl --user daemon-reload
fi
for name in $names; do
    if [[ $name == syncthing || $name == ai-docs-caddy ]]; then
        "$brew" services "${command/status/info}" "${name/ai-docs-caddy/caddy}"
        continue
    fi
    case "$os" in
        Linux)
            unit="$name.service"; [[ $name == bing-wallpaper ]] && unit=bing-wallpaper.timer
            systemctl --user "$command" "$unit"
            ;;
        Darwin)
            label=$name
            if [[ $name == bing-wallpaper ]]; then label="org.nix-community.home.$name"; fi
            plist="$HOME/Library/LaunchAgents/org.nix-community.home.$name.plist"
            if [[ $name == bing-wallpaper || $name == glances-server ]]; then plist="${XDG_CONFIG_HOME:-$HOME/.config}/dotfiles-services/org.nix-community.home.$name.plist"; fi
            case $command in
                status) launchctl print "$domain/$label" ;;
                start) launchctl bootstrap "$domain" "$plist" ;;
                restart) launchctl kickstart -k "$domain/$label" ;;
            esac
            ;;
    esac
done
