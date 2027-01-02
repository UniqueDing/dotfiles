#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -P)
work=$(mktemp -d "${TMPDIR:-/tmp}/docker-service.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export PATH="$work:/usr/bin:/bin" XDG_RUNTIME_DIR="$work" LOG="$work/log" HOME="$work/home"
export DOTFILES_DIR="$repo"
# Don't let a real system socket on the test host affect the fresh-host case.
sed 's|/var/run/docker.sock|$HOME/test-docker.sock|g' "$repo/scripts/services.sh" > "$work/services.sh"
mkdir -p "$HOME/.brew/bin" "$HOME/.brew/opt/docker-engine/bin"
cat > "$HOME/.brew/bin/brew" <<'EOF'
#!/bin/bash
[[ $* == --prefix ]] || exit 9
echo "$HOME/.brew"
EOF
cat > "$work/sudo" <<'EOF'
#!/bin/bash
echo "$*" >> "$LOG"
exit "${SUDO_EXIT:-0}"
EOF
cat > "$work/systemctl" <<'EOF'
#!/bin/bash
case "$*" in
    '--system is-active --quiet sh.brew.docker-engine.service') [[ $STATE == brew || $STATE == disabled ]] ;;
    '--system is-enabled --quiet sh.brew.docker-engine.service') [[ $STATE == brew ]] ;;
    '--system is-active --quiet homebrew.docker-engine.service') exit 3 ;;
    '--system show docker.service docker.socket -p ActiveState -p UnitFileState --value')
        [[ $STATE != unavailable ]] || exit 1
        echo "$STATE" ;;
    '--user is-active --quiet docker.service docker.socket') [[ $STATE == rootless ]] ;;
    '--user is-enabled --quiet docker.service docker.socket') [[ $STATE == rootless-enabled ]] ;;
    *) echo "unexpected: $*" >> "$LOG"; exit 9 ;;
esac
EOF
chmod +x "$work/systemctl" "$work/sudo" "$HOME/.brew/bin/brew"
enable() { bash "$work/services.sh" enable docker; }
STATE=brew enable
if STATE=inactive enable 2>/dev/null; then exit 1; fi
ln -s /bin/true "$HOME/.brew/opt/docker-engine/bin/dockerd"
for state in rootless rootless-enabled active activating enabled disabled unavailable; do
    if STATE=$state enable 2>/dev/null; then exit 1; fi
done
[[ ! -e $LOG ]]
STATE=inactive enable
[[ $(<"$LOG") == "--preserve-env=HOME $HOME/.brew/bin/brew services start docker-engine" ]]
if STATE=inactive SUDO_EXIT=7 enable 2>/dev/null; then exit 1; else [[ $? == 7 ]]; fi
echo 'Docker service checks passed.'
