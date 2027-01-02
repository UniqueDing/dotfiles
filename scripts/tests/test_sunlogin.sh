#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -P)
work=$(mktemp -d "${TMPDIR:-/tmp}/sunlogin.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
export HOME="$work/home" XDG_STATE_HOME="$work/state" PATH="$work/bin:/usr/bin:/bin"
export LOG="$work/log" DOTFILES_DIR="$work"
mkdir -p "$work"/{bin,scripts,Casks} "$HOME/.brew/bin"
cp "$repo/scripts/services.sh" "$work/scripts/"
sed -e 's|/opt/apps/com.oray.sunlogin.client|$HOME/old-client|g' \
    -e 's|/usr/local/awesun|$HOME/awesun|g' "$repo/scripts/sunlogin.sh" > "$work/scripts/sunlogin.sh"
cat > "$work/scripts/homebrew.sh" <<'EOF'
homebrew_is_deepin() { return 0; }
homebrew_bin() { echo "$HOME/.brew/bin/brew"; }
EOF
cat > "$HOME/.brew/bin/brew" <<'EOF'
#!/bin/bash
case "$1" in
    --prefix) echo "$HOME/.brew" ;;
    --caskroom) echo "$HOME/.brew/Caskroom" ;;
    *) exit 9 ;;
esac
EOF
cat > "$work/bin/mock" <<'EOF'
#!/bin/bash
case "${0##*/}" in
    uname) [[ $1 == -m ]] && echo x86_64 || echo Linux ;;
    systemctl)
        if [[ $2 == show ]]; then echo "${SERVICE:-not-found}"; else [[ ${ACTIVE:-yes} == yes ]]; fi ;;
    dpkg-query) [[ -f $HOME/installed ]] && echo "installed $(cat "$HOME/installed")" ;;
    dpkg-deb) [[ $3 == Version ]] && cat "$2" || echo awesun ;;
    sudo)
        [[ $* == "/usr/bin/apt-get --no-remove --no-install-recommends install "* ]] || exit 10
        echo "$*" >> "$LOG"
        cp "${!#}" "$HOME/installed" ;;
esac
EOF
chmod +x "$HOME/.brew/bin/brew" "$work/bin/mock"
for tool in uname systemctl dpkg-query dpkg-deb sudo; do ln -s mock "$work/bin/$tool"; done
stage() {
    deb="$HOME/.brew/Caskroom/awesun-linux/$1/awesun_${1}_amd64.deb"
    mkdir -p "${deb%/*}"
    echo "$1" > "$deb"
    digest=$(sha256sum "$deb")
    printf '  version "%s"\n  sha256 "%s"\n' "$1" "${digest%% *}" > "$work/Casks/awesun-linux.rb"
}
enable() { bash "$work/scripts/services.sh" enable sunlogin; }
update() { bash "$work/scripts/sunlogin.sh" update; }
stage 1.0.0
update
if SERVICE=loaded enable 2>/dev/null; then exit 1; fi
echo 1.0.0 > "$HOME/installed"
if enable 2>/dev/null; then exit 1; fi
rm "$HOME/installed"
echo corrupted > "$deb"
if enable 2>/dev/null; then exit 1; fi
[[ ! -e $LOG ]]
stage 1.0.0
enable
enable
stage 2.0.0
ACTIVE=no update
[[ $(wc -l < "$LOG") == 1 ]]
update
[[ $(<"$HOME/installed") == 2.0.0 ]]
rm "$HOME/installed"
if update 2>/dev/null; then exit 1; fi
[[ $(wc -l < "$LOG") == 2 ]]
echo 'Sunlogin vendor installation checks passed.'
