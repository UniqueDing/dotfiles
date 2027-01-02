#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "$0")/../.." && pwd -P)"
fixture="$(mktemp -d "${TMPDIR:-/tmp/opencode}/linux-check.XXXXXX")"
trap '/bin/rm -rf -- "$fixture"' EXIT
mkdir "$fixture/bin" "$fixture/home"
export HOME="$fixture/home" XDG_RUNTIME_DIR="$fixture/no-runtime"
unset DOCKER_HOST DOCKER_CONTEXT

cat > "$fixture/bin/ldconfig" <<'EOF'
#!/bin/bash
printf '\t%s (libc6,x86-64) => /fake/%s\n' libX11.so.6 libX11.so.6 libbz2.so.1.0 libbz2.so.1.0
EOF
chmod +x "$fixture/bin/ldconfig"
export PATH="$fixture/bin"

arch="$(/bin/bash "$repo/scripts/linux-check.sh" arch)"
[[ $arch == *'WARN: Sunshine not found'* ]]
[[ $arch == *'WARN: Docker CLI'* ]]
[[ $arch == *'Xunlei/WPS/Baidu'* && $arch == *'VSCodium not found'* ]]
[[ $arch != *'Wemeet'* && $arch != *'Sunlogin'* ]]
[[ $arch != *'libX11.so.6'* ]]
[[ $arch != *'libbz2'* ]]
mkdir_bin="$HOME/.nix-profile/bin"
/bin/mkdir -p "$mkdir_bin"
/bin/ln -s /bin/true "$mkdir_bin/racket"
[[ $(PATH="$mkdir_bin:$PATH" /bin/bash "$repo/scripts/linux-check.sh" deepin) == *'WARN: Racket not found'* ]]

deepin="$(/bin/bash "$repo/scripts/linux-check.sh" deepin)"
[[ $deepin == *'Xunlei/WPS/Baidu/Wemeet'* ]]
[[ $deepin == *'WARN: Docker CLI'* && $deepin == *'WARN: Docker Compose'* ]]
[[ $deepin != *'Sunshine'* ]]
printf '#!/bin/sh\necho x86_64\n' > "$fixture/bin/uname"
printf '#!/bin/sh\nexit 1\n' > "$fixture/bin/unshare"
/bin/chmod +x "$fixture/bin/uname" "$fixture/bin/unshare"
deepin="$(/bin/bash "$repo/scripts/linux-check.sh" deepin)"
[[ $deepin == *'user namespaces unavailable'* && $deepin != *'WARN: Google Chrome not found'* ]]
arch="$(/bin/bash "$repo/scripts/linux-check.sh" arch)"
for output in "$arch" "$deepin"; do
    [[ $output == *'virt-manager not found'* && $output == *'libvirt (virsh) not found'* && $output == *'QEMU not found'* ]]
    [[ $output != *'Jellyfin Desktop not found'* ]]
    [[ $output == *'Epic Games Launcher requires WebKitGTK 4.1'* ]]
done
[[ ! $arch$deepin =~ Chromium|FUSE|libfuse|Code\ OSS|VS\ Code|VSCodium|WeChat\ not\ found ]]
if /bin/bash "$repo/scripts/linux-check.sh" invalid >/dev/null 2>&1; then exit 1; fi
if /bin/bash "$repo/scripts/linux-check.sh" arch extra >/dev/null 2>&1; then exit 1; fi

/bin/rm "$fixture/bin/ldconfig"
for target in arch deepin; do
    output="$(/bin/bash "$repo/scripts/linux-check.sh" "$target")"
    [[ $output == *'ldconfig cache unavailable'* ]]
    if [[ ! -S /var/run/docker.sock ]]; then
        [[ $output == *'Brew Docker Engine'* && $output == *'bash build.sh services enable docker'* ]]
    fi
    for variable in DOCKER_HOST DOCKER_CONTEXT; do
        output="$(/usr/bin/env "$variable"=remote /bin/bash "$repo/scripts/linux-check.sh" "$target")"
        [[ $output != *'no local Docker socket detected'* ]]
    done
done
for tool in docker docker-compose; do
    printf '#!/bin/sh\necho invoked >> "$HOME/docker-invoked"\nexit 99\n' > "$fixture/bin/$tool"
    /bin/chmod +x "$fixture/bin/$tool"
done
for target in arch deepin; do
    output="$(/bin/bash "$repo/scripts/linux-check.sh" "$target")"
    [[ $output != *'WARN: Docker CLI'* && $output != *'WARN: Docker Compose'* ]]
done
[[ ! -e "$HOME/docker-invoked" ]]
printf 'linux-check tests passed\n'
