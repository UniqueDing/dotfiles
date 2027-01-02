#!/usr/bin/env bash
set -euo pipefail
repo=$(cd "$(dirname "$0")/../.." && pwd -P)
ruby=$(command -v ruby || true)
if [[ -z $ruby && -x "$HOME/.brew/Homebrew/Library/Homebrew/vendor/portable-ruby/current/bin/ruby" ]]; then
    ruby="$HOME/.brew/Homebrew/Library/Homebrew/vendor/portable-ruby/current/bin/ruby"
fi
fixture=$(mktemp -d "${TMPDIR:-/tmp}/dotfiles-brew.XXXXXXXX")
trap 'rm -rf -- "$fixture"' EXIT
export PATH="$fixture/bin:/usr/bin:/bin" LOG="$fixture/log" MOCK_RUBY="$ruby" MOCK_FIXTURE="$fixture" MOCK_REPO="$repo"
unset DOCKER_CONFIG DOCKER_HOST DOCKER_CONTEXT DOTFILES_DIR DOTFILES_PKG_TARGET XDG_CONFIG_HOME XDG_DATA_HOME
mkdir -p "$fixture/bin"
cat > "$fixture/bin/blocked" <<'EOF'
#!/bin/bash
echo "unexpected: $0 $*" >> "$LOG"
exit 99
EOF
cat > "$fixture/bin/uname" <<'EOF'
#!/bin/bash
case "$1" in -m) echo "$CPU" ;; -s) echo Linux ;; *) /usr/bin/uname "$@" ;; esac
EOF
cat > "$fixture/list.rb" <<'EOF'
module OS
  def self.linux?; true; end
  def self.mac?; false; end
end
module Hardware
  module CPU
    def self.intel?; ENV["CPU"] == "x86_64"; end
    def self.arm?; !intel?; end
  end
end
def brew(*); end
def cask(token, *); puts token; end
file = ARGV.fetch(0)
instance_eval(File.read(file), file)
EOF
cat > "$fixture/bin/brew" <<'EOF'
#!/bin/bash
echo "$DOTFILES_PKG_TARGET: $*" >> "$LOG"
if [[ $1 == bundle ]]; then [[ $HOMEBREW_DOTFILES_TARGET == "$DOTFILES_PKG_TARGET" ]] || exit 1; fi
if [[ $1 == bundle && ${2:-} == list ]]; then
    [[ ${HOMEBREW_DOTFILES_LOCAL_ONLY:-} == 1 ]] || exit 1
    [[ $# == 5 && $3 == --cask && $4 == --file && $5 == "$MOCK_REPO/package/Brewfile" ]] || exit 1
    [[ ${MOCK_LIST_FAIL:-0} != 1 ]] || exit 42
    if [[ -n $MOCK_RUBY ]]; then
        exec "$MOCK_RUBY" "$MOCK_FIXTURE/list.rb" "$5"
    fi
    # Fallback for CI environments without Ruby.
    printf '%s\n' bilibili-linux douyin-linux obs-linux blender-linux qq-linux \
        xunlei-linux wpsoffice-cn-linux open-orpheus-linux jellyfin-desktop-linux \
        epic-games-linux vlc-linux wechat-linux telegram-linux firefox-linux \
        vscodium-linux baidunetdisk-linux ghostty-linux
    if [[ $DOTFILES_PKG_TARGET == arch ]]; then
        printf '%s\n' trilium-notes-linux sunshine-linux openscad-linux thunderbird-linux
    else
        printf '%s\n' wemeet-linux awesun-linux google-chrome-linux
    fi
    exit
fi
if [[ $1 == --prefix ]]; then echo "$HOME/.brew"; fi
if [[ $1 == install && $2 == --cask ]]; then
    shift 2
    for file in "$@"; do
        [[ -f $file ]] || { echo "Missing cask: $file" >&2; exit 1; }
    done
fi
EOF
chmod +x "$fixture/bin/"*
for tool in sudo apt apt-get dpkg-query pacman yay paru systemctl; do
    ln -s blocked "$fixture/bin/$tool"
done
for target in arch deepin; do
    for CPU in x86_64 aarch64; do
        export CPU HOME="$fixture/$target-$CPU"
        mkdir -p "$HOME/.brew/bin" "$HOME/.brew/opt/docker-compose/bin"
        for exe in firefox telegram-desktop thunderbird; do
            ln -s /bin/true "$HOME/.brew/bin/$exe"
        done
        ln -s /bin/true "$HOME/.brew/opt/docker-compose/bin/docker-compose"
        : > "$LOG"
        bash "$repo/build.sh" pkg "$target" >"$fixture/out" 2>&1 || { cat "$fixture/out"; exit 1; }
        grep -q "^$target: bundle install --no-upgrade" "$LOG"
        ! grep -q '/sunlogin-linux.rb' "$LOG" || exit 1
        if [[ $target == deepin && $CPU == x86_64 ]]; then
            grep -q '/Casks/awesun-linux.rb' "$LOG"
        else
            ! grep -q '/Casks/awesun-linux.rb' "$LOG" || exit 1
        fi
        if grep -q '^unexpected:' "$LOG"; then cat "$LOG"; exit 1; fi
        [[ ! -L "$HOME/.config/alacritty" ]]
        if [[ $CPU == x86_64 ]]; then
            grep -Fqx "$target: bundle list --cask --file $repo/package/Brewfile" "$LOG"
            grep -q '/racket-linux.rb' "$LOG"
            grep -q '/Formula/fcitx5.rb' "$LOG"
            [[ -f $HOME/.local/share/fcitx5/rime/default.custom.yaml ]]
            grep -q '/ghostty-linux.rb' "$LOG"
            grep -q '/vlc-linux.rb' "$LOG"
            grep -q '/wechat-linux.rb' "$LOG"
            grep -q '/vscodium-linux.rb' "$LOG"
            grep -q '/jellyfin-desktop-linux.rb' "$LOG"
            grep -q '/epic-games-linux.rb' "$LOG"
            for app in douyin obs blender; do
                grep -q "/$app-linux.rb" "$LOG"
            done
            ! grep -q '/jellyfin-server' "$LOG" || exit 1
            ! grep -q '/visual-studio-code-linux.rb' "$LOG" || exit 1
            if [[ $target == deepin ]]; then
                grep -q '/google-chrome-linux.rb' "$LOG"
                ! grep -q '/sunshine-linux.rb' "$LOG" || exit 1
                grep -q '/wemeet-linux.rb' "$LOG"
                ! grep -q '/thunderbird-linux.rb' "$LOG" || exit 1
            else
                ! grep -q '/google-chrome-linux.rb' "$LOG" || exit 1
                grep -q '/sunshine-linux.rb' "$LOG"
                grep -q '/thunderbird-linux.rb' "$LOG"
                ! grep -q '/wemeet-linux.rb' "$LOG" || exit 1
            fi
        else
            ! grep -q "^$target: bundle list " "$LOG" || exit 1
            ! grep -q '/racket-linux.rb' "$LOG" || exit 1
            ! grep -q '/Formula/fcitx5.rb' "$LOG" || exit 1
            ! grep -q 'install --cask' "$LOG" || exit 1
            grep -q 'no local Cask' "$fixture/out"
        fi
        [[ -L "$HOME/.docker/cli-plugins/docker-compose" ]]
        [[ $(readlink "$HOME/.docker/cli-plugins/docker-compose") == "$HOME/.brew/opt/docker-compose/bin/docker-compose" ]]
    done
done
export CPU=x86_64 HOME="$fixture/list-failure" MOCK_LIST_FAIL=1
mkdir -p "$HOME/.brew/bin"
: > "$LOG"
if bash "$repo/build.sh" pkg arch >"$fixture/out" 2>&1; then
    echo 'Expected bundle list failure to propagate' >&2
    exit 1
fi
grep -Fqx "arch: bundle list --cask --file $repo/package/Brewfile" "$LOG"
! grep -q 'install --cask' "$LOG" || exit 1
echo 'Arch/Deepin Brew-only deployment checks passed.'
