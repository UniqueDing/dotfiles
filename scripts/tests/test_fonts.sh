#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -P)
fixture=$(mktemp -d "${TMPDIR:-/tmp/opencode}/dotfiles-fonts.XXXXXXXX")
trap 'rm -rf -- "$fixture"' EXIT
export HOME="$fixture/home" PATH="$fixture/bin:/usr/bin:/bin" LOG="$fixture/log"
export DOTFILES_DIR="$repo" SYSTEM=Linux
unset HOMEBREW_CASK_OPTS HOMEBREW_XDG_DATA_HOME HOMEBREW_BUNDLE_CASK_SKIP
mkdir -p "$HOME/.local/share/fonts" "$fixture/bin" "$fixture/prefix"
cat > "$fixture/bin/uname" <<'EOF'
#!/bin/bash
[[ ${1:-} == -s ]] && { echo "$SYSTEM"; exit; }
exec /usr/bin/uname "$@"
EOF
cat > "$fixture/bin/brew" <<'EOF'
#!/bin/bash
case "$1" in
    --prefix) echo "$HOME/../prefix" ;;
    bundle) printf 'bundle: %s\nskip: %s\n' "$*" "${HOMEBREW_BUNDLE_CASK_SKIP:-}" >> "$LOG" ;;
    *) exit 90 ;;
esac
EOF
cat > "$fixture/bin/curl" <<'EOF'
#!/bin/bash
printf 'curl: %s\n' "$*" >> "$LOG"
EOF
cat > "$fixture/bin/unzip" <<'EOF'
#!/bin/bash
exit 0
EOF
cat > "$fixture/bin/fc-cache" <<'EOF'
#!/bin/bash
exit 0
EOF
chmod +x "$fixture/bin/"*
source "$repo/scripts/homebrew.sh"
source "$repo/modules/desktop/fonts.sh"

# New machines use all six, including the shared manifest.
install_fonts arch
grep -q "bundle: bundle install --no-upgrade --file $repo/modules/desktop/fonts.Brewfile" "$LOG"
grep -qx 'skip: ' "$LOG"
[[ $(grep -c '^cask "font-.*-nerd-font"$' "$repo/modules/desktop/fonts.Brewfile") == 6 ]]

# Unmanaged regular files are kept, while managed symlinks do not trigger skips.
printf 'original' > "$HOME/.local/share/fonts/FiraCodeNerdFont-Regular.ttf"
mkdir -p "$fixture/prefix/Caskroom/font-hack-nerd-font/1"
printf 'managed' > "$fixture/prefix/Caskroom/font-hack-nerd-font/1/HackNerdFont-Regular.ttf"
ln -s "$fixture/prefix/Caskroom/font-hack-nerd-font/1/HackNerdFont-Regular.ttf" "$HOME/.local/share/fonts/HackNerdFont-Regular.ttf"
: > "$LOG"
homebrew_font_bundle "$fixture/bin/brew" "$repo/package/Brewfile" install --no-upgrade 2>"$fixture/warn"
grep -q 'skip:  font-fira-code-nerd-font' "$LOG"
! grep -q 'font-hack-nerd-font' "$LOG"
grep -q 'unmanaged file' "$fixture/warn"
[[ $(cat "$HOME/.local/share/fonts/FiraCodeNerdFont-Regular.ttf") == original ]]

# Homebrew's Caskroom backlink identifies a managed regular font.
mkdir -p "$fixture/prefix/Caskroom/font-fira-code-nerd-font/1"
ln -s "$HOME/.local/share/fonts/FiraCodeNerdFont-Regular.ttf" "$fixture/prefix/Caskroom/font-fira-code-nerd-font/1/FiraCodeNerdFont-Regular.ttf"
: > "$LOG"
install_fonts arch
grep -qx 'skip: ' "$LOG"

# A custom cask font directory cannot be checked safely.
: > "$LOG"
HOMEBREW_CASK_OPTS='--fontdir=/custom' install_fonts arch 2>"$fixture/warn"
[[ $(grep -o 'font-[^ ]*-nerd-font' "$LOG" | wc -l) == 6 ]]
grep -q 'custom --fontdir' "$fixture/warn"

# macOS uses its native font directory.
export SYSTEM=Darwin
mkdir -p "$HOME/Library/Fonts"
printf 'original' > "$HOME/Library/Fonts/RobotoMonoNerdFont-Regular.ttf"
: > "$LOG"
install_fonts macos 2>"$fixture/warn"
grep -q 'font-roboto-mono-nerd-font' "$LOG"

# Termux remains independent of Homebrew and requests the real Noto archive.
: > "$LOG"
install_fonts termux
grep -q '/Noto.zip' "$LOG"
! grep -q '/NotoMono.zip' "$LOG"
! grep -q '^bundle:' "$LOG"
echo 'Font migration checks passed.'
