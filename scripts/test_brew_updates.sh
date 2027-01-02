#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 1 || ! $1 =~ ^[[:xdigit:]]{7,64}$ ]]; then
    echo "Usage: bash scripts/test_brew_updates.sh BASE_SHA" >&2
    exit 2
fi

repo=$(cd "$(dirname "$0")/.." && pwd -P)
cd "$repo"
base=$(git rev-parse --verify "$1^{commit}")
os=$(uname -s)
case "$os" in
    Linux|Darwin) ;;
    *) echo "Unsupported OS: $os" >&2; exit 1 ;;
esac

diff_file=$(mktemp "${TMPDIR:-/tmp}/brew-updates.XXXXXXXX")
tap=
cleanup() {
    if [[ -n $tap ]]; then
        rm -rf -- "$tap"
    fi
    rm -f -- "$diff_file"
}
trap cleanup EXIT
# A rename is treated as a deletion and an addition; deleted packages need no install.
git diff --no-renames --name-only -z --diff-filter=ACMRT "$base" HEAD -- Casks Formula > "$diff_file"

export HOMEBREW_DEVELOPER=1 HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1
has_package() {
    local line token
    while IFS= read -r line; do
        token=${line%%[[:space:]]*}
        [[ ${token##*/} == "$name" ]] && return 0
    done <<< "$1"
    return 1
}
packages=()
package_count=0
while IFS= read -r -d '' path; do
    [[ $path == *.rb ]] || continue
    if [[ ! $path =~ ^(Casks|Formula)/[a-z0-9][a-z0-9+_.-]*\.rb$ ]] ||
       [[ -L ${path%%/*} || -L $path || ! -f $path ]]; then
        printf 'Invalid package path: %q\n' "$path" >&2
        exit 1
    fi
    if [[ $path == Formula/peekaboo.rb || $path == Casks/*-macos.rb ]]; then
        [[ $os == Darwin ]] || continue
    else
        [[ $os == Linux ]] || continue
    fi
    packages+=("$path")
    package_count=$((package_count + 1))
done < "$diff_file"

if [[ $package_count -eq 0 ]]; then
    echo "No packages to test on $os."
    exit 0
fi

brew_repo=$(brew --repository < /dev/null) || { echo "Cannot locate Homebrew repository" >&2; exit 1; }
tap_path="$brew_repo/Library/Taps/dotfiles/homebrew-ci"
if [[ -e $tap_path || -L $tap_path ]]; then
    echo "Tap already exists: $tap_path" >&2
    exit 1
fi
mkdir -p "$(dirname "$tap_path")"
mkdir "$tap_path" || { echo "Cannot create tap: $tap_path" >&2; exit 1; }
tap=$tap_path
git init -q "$tap" < /dev/null
mkdir -p "$tap/Casks" "$tap/Formula"
for path in "${packages[@]}"; do
    cp "$repo/$path" "$tap/$path" || { echo "Cannot copy $path" >&2; exit 1; }
done
brew trust --tap dotfiles/ci < /dev/null || { echo "Cannot trust test tap" >&2; exit 1; }

for path in "${packages[@]}"; do
    name=${path##*/}
    name=${name%.rb}
    if [[ $path == Casks/* ]]; then
        kind=--cask
    else
        kind=--formula
    fi
    # A pre-existing installation would make a successful install a false positive.
    installed=$(brew list "$kind" --versions < /dev/null) || { echo "Cannot list installed packages" >&2; exit 1; }
    if has_package "$installed"; then
        echo "Already installed; cannot verify a fresh install: $path" >&2
        exit 1
    fi
    echo "Installing $path"
    brew install "$kind" "dotfiles/ci/$name" < /dev/null || { echo "Install failed: $path" >&2; exit 1; }
    installed=$(brew list "$kind" --versions < /dev/null) || { echo "Cannot list installed packages" >&2; exit 1; }
    if ! has_package "$installed"; then
        echo "Install was not recorded by Homebrew: $path" >&2
        exit 1
    fi
    if [[ $name == fcitx5 || $name == fcitx5-gtk || $name == fcitx5-qt ]]; then
        brew test "dotfiles/ci/$name"
    fi
done
