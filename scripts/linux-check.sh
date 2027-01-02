#!/usr/bin/env bash
# Advisory only: no package managers, service operations, or configuration changes.
set -u

if [[ $# != 1 || ( $1 != arch && $1 != deepin ) ]]; then
    printf 'usage: bash scripts/linux-check.sh <arch|deepin>\n' >&2
    exit 2
fi
target=$1
arch=$(uname -m 2>/dev/null || printf unknown)
# A Nix profile can hide a missing tool until the profile is removed.
IFS=: read -ra paths <<< "$PATH"
PATH=
using_nix=false
for dir in "${paths[@]}"; do
    case "$dir" in
        '') continue ;;
        */.nix-profile/*|/nix/*|/run/current-system/sw/*) using_nix=true; continue ;;
    esac
    PATH="${PATH:+$PATH:}$dir"
done

check_app() {
    local label=$1 item
    shift
    for item in "$@"; do
        if [[ $item == /* ]]; then
            [[ -e $item ]] && return 0
        elif command -v "$item" >/dev/null 2>&1; then
            return 0
        fi
    done
    printf 'WARN: %s not found\n' "$label"
}

printf 'Linux prerequisite check (%s); warnings are advisory.\n' "$target"
if $using_nix; then printf 'Ignoring Nix profile paths for this check.\n'; fi
check_app 'fcitx5' fcitx5
check_app 'Racket' racket
if [[ $arch != x86_64 ]]; then
    check_app 'VSCodium' codium
    check_app 'Jellyfin Desktop' jellyfin-desktop
    check_app 'VLC' vlc /opt/apps/org.videolan.www.vlc
    check_app 'WeChat' wechat wechat-universal /opt/apps/com.tencent.wechat
elif command -v fc-list >/dev/null && [[ -z $(fc-list :lang=zh family 2>/dev/null) ]]; then
    printf 'WARN: no Chinese font detected for WeChat\n'
fi

# The rime addon is a shared library rather than a command.
rime_found=false
for rime in /usr/lib/fcitx5/librime.so /usr/lib64/fcitx5/librime.so \
    /usr/lib/*/fcitx5/librime.so /usr/local/lib/fcitx5/librime.so \
    /home/linuxbrew/.linuxbrew/lib/fcitx5/librime.so "${HOME:-/nonexistent}"/.brew/lib/fcitx5/librime.so; do
    [[ ! -e $rime ]] || rime_found=true
done
if [[ $rime_found == false ]]; then
    printf 'WARN: fcitx5 Rime plugin not found in standard library paths\n'
fi

if [[ $target == arch ]]; then
    check_app 'Sunshine' sunshine
    check_app 'Fcitx Qt settings (optional)' fcitx5-config-qt
    check_app 'Steam' steam
else
    if [[ $arch == x86_64 && ! -x /usr/local/awesun/awesun && ! -d /opt/apps/com.oray.sunlogin.client ]]; then
        printf 'Sunlogin remote access is optional: bash build.sh services enable sunlogin\n'
    fi
    if [[ $arch != x86_64 ]]; then
        check_app 'Google Chrome' google-chrome google-chrome-stable /opt/apps/cn.google.chrome
    elif command -v unshare >/dev/null && ! unshare -Ur true 2>/dev/null; then
        printf 'WARN: user namespaces unavailable; Chrome may not start with its sandbox enabled\n'
    fi
fi

check_app 'Docker CLI (Brew docker formula)' docker
check_app 'Docker Compose (Brew docker-compose formula)' docker-compose
check_app 'virt-manager' virt-manager
check_app 'libvirt (virsh)' virsh
check_app 'QEMU' "qemu-system-$arch"
if [[ ! -r /dev/kvm || ! -w /dev/kvm ]]; then
    printf 'WARN: /dev/kvm is unavailable or inaccessible; local KVM acceleration requires read/write access\n'
fi
# A socket is only a hint: Docker can also use a remote host or context.
if [[ -z ${DOCKER_HOST:-} && -z ${DOCKER_CONTEXT:-} && ! -S /var/run/docker.sock && ! -S ${XDG_RUNTIME_DIR:-/nonexistent}/docker.sock ]]; then
    printf 'WARN: no local Docker socket detected; to enable the Brew Docker Engine explicitly run: bash build.sh services enable docker (remote contexts may still work)\n'
fi

check_app 'ar (Debian archive extraction)' ar
check_app 'tar (archive extraction)' /usr/bin/tar
check_app 'readelf (Kanata checks)' readelf

# These are common runtime prerequisites, not an exhaustive per-app dependency list.
if command -v ldconfig >/dev/null 2>&1 && cache=$(ldconfig -p 2>/dev/null); then
    declare -A available=()
    while read -r lib rest; do
        [[ $lib == *.so* ]] && available[$lib]=1
    done <<< "$cache"
    libs=(libX11.so.6 libXext.so.6 libXrender.so.1 libXrandr.so.2 libXi.so.6 libXcursor.so.1
          libXcomposite.so.1 libXdamage.so.1 libXfixes.so.3 libxcb.so.1 libxkbcommon.so.0
          libnss3.so libnspr4.so libasound.so.2 libgtk-3.so.0 libgbm.so.1 libgtk-x11-2.0.so.0
          libdbus-glib-1.so.2 libXtst.so.6 libXss.so.1 libgtkmm-2.4.so.1 libatomic.so.1
          libcups.so.2 libGLU.so.1 libSM.so.6 libfontconfig.so.1 libxkbcommon-x11.so.0
          libfreetype.so.6 libglib-2.0.so.0 libpulse.so.0 libdbus-1.so.3)
    missing=()
    [[ ${available[libbz2.so.1]:-} || ${available[libbz2.so.1.0]:-} ]] || missing+=(libbz2)
    if [[ $target == deepin ]]; then libs+=(libgcrypt.so.20 libsystemd.so.0 libudev.so.1); fi
    if [[ $arch == x86_64 && ! ${available[libwebkit2gtk-4.1.so.0]:-} ]]; then
        printf 'WARN: Epic Games Launcher requires WebKitGTK 4.1\n'
    fi
    for lib in "${libs[@]}"; do
        [[ ${available[$lib]:-} ]] || missing+=("$lib")
    done
    if ((${#missing[@]})); then
        apps='Xunlei/WPS/Baidu'
        [[ $target == deepin ]] && apps+=/Wemeet
        printf 'WARN: common GUI libraries for %s missing from ldconfig cache: %s\n' "$apps" "${missing[*]}"
    fi
else
    printf 'WARN: ldconfig cache unavailable; GUI libraries could not be checked\n'
fi
exit 0
