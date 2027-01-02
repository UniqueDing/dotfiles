#!/usr/bin/env bash
# Brew stages a verified DEB. Only the vendor installer owns the system service.
set -euo pipefail
DOTFILES_DIR=$(cd "$(dirname "$0")/.." && pwd -P)
source "$DOTFILES_DIR/scripts/homebrew.sh"
marker="${XDG_STATE_HOME:-$HOME/.local/state}/dotfiles/awesun-version"
case "${1:-}" in
    enable) ;;
    update) [[ -s $marker ]] || exit 0 ;;
    *) exit 2 ;;
esac
if (( EUID == 0 )) || ! homebrew_is_deepin || [[ $(uname -m) != x86_64 ]]; then
    echo 'Run Sunlogin setup as a regular user on x86_64 Deepin.' >&2
    exit 1
fi

brew=$(homebrew_bin)
prefix=$("$brew" --prefix)
caskroom=$("$brew" --caskroom)
units=(runsunloginclient.service sh.brew.sunlogin-linux.service homebrew.sunlogin-linux.service)
[[ -s $marker ]] || units+=(runawesun.service)
state=$(systemctl --system show "${units[@]}" -p LoadState --value)
if [[ -z $state || -e $prefix/opt/sunlogin-linux || -d $caskroom/sunlogin-linux ||
      -e /opt/apps/com.oray.sunlogin.client ]] || grep -Evq '^(not-found)?$' <<< "$state"; then
    echo 'Another Sunlogin installation or service exists; leaving it untouched.' >&2
    exit 1
fi

cask="$DOTFILES_DIR/Casks/awesun-linux.rb"
version=$(sed -n 's/^  version "\([0-9.]*\)"$/\1/p' "$cask")
sha=$(sed -n 's/^  sha256 "\([0-9a-f]*\)"$/\1/p' "$cask")
[[ $version =~ ^[0-9]+(\.[0-9]+)+$ && $sha =~ ^[0-9a-f]{64}$ ]] || exit 1
installed=$(dpkg-query -W -f='${db:Status-Status} ${Version}' awesun 2>/dev/null || :)
if [[ -s $marker ]]; then
    if [[ $installed != "installed $(<"$marker")" ]]; then
        echo 'Sunlogin was changed or removed outside dotfiles; refusing to reinstall it.' >&2
        exit 1
    fi
    active=false
    if systemctl --system is-enabled --quiet runawesun.service &&
       systemctl --system is-active --quiet runawesun.service; then active=true; fi
    if [[ $installed == "installed $version" ]]; then
        if [[ $1 == enable ]] && ! $active; then sudo systemctl --system enable --now runawesun.service; fi
        exit 0
    fi
    if [[ $1 == update ]] && ! $active; then
        echo 'Sunlogin is inactive or disabled; skipping the vendor installer.'
        exit 0
    fi
elif [[ $installed == installed\ * || -e /usr/local/awesun ]]; then
    echo 'An unmanaged AweSun package exists; leaving it untouched.' >&2
    exit 1
fi

deb="$caskroom/awesun-linux/$version/awesun_${version}_amd64.deb"
if [[ ! -f $deb ]]; then
    HOMEBREW_DEVELOPER=1 "$brew" install --cask "$cask"
fi
printf '%s  %s\n' "$sha" "$deb" | sha256sum -c -
[[ $(dpkg-deb -f "$deb" Package) == awesun && $(dpkg-deb -f "$deb" Version) == "$version" ]] || exit 1
echo 'The official installer starts remote access at boot and may restart a running Sunlogin session.' >&2
mkdir -p "${marker%/*}"
sudo /usr/bin/apt-get --no-remove --no-install-recommends install "$deb"
printf '%s\n' "$version" > "$marker"
systemctl --system is-enabled --quiet runawesun.service
systemctl --system is-active --quiet runawesun.service
