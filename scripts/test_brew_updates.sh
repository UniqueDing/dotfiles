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
trap 'rm -f -- "$diff_file"' EXIT
# A rename is treated as a deletion and an addition; deleted packages need no install.
git diff --no-renames --name-only -z --diff-filter=ACMRT "$base" HEAD -- Casks Formula > "$diff_file"

export HOMEBREW_DEVELOPER=1 HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_ANALYTICS=1
has_package() {
    local line
    while IFS= read -r line; do
        [[ ${line%% *} == "$name" ]] && return 0
    done <<< "$1"
    return 1
}
while IFS= read -r -d '' path; do
    [[ $path == *.rb ]] || continue
    if [[ ! $path =~ ^(Casks|Formula)/[a-z0-9][a-z0-9+_.-]*\.rb$ ]] ||
       [[ -L ${path%%/*} || -L $path || ! -f $path ]]; then
        printf 'Invalid package path: %q\n' "$path" >&2
        exit 1
    fi
    if [[ $path == Formula/peekaboo.rb ]]; then
        [[ $os == Darwin ]] || continue
    else
        [[ $os == Linux ]] || continue
    fi

    name=${path##*/}
    name=${name%.rb}
    if [[ $path == Casks/* ]]; then
        kind=--cask
    else
        kind=--formula
    fi
    # A pre-existing installation would make a successful install a false positive.
    installed=$(brew list "$kind" --versions)
    if has_package "$installed"; then
        echo "Already installed; cannot verify a fresh install: $path" >&2
        exit 1
    fi
    echo "Installing $path"
    brew install "$kind" "$repo/$path"
    installed=$(brew list "$kind" --versions)
    if ! has_package "$installed"; then
        echo "Install was not recorded by Homebrew: $path" >&2
        exit 1
    fi
done < "$diff_file"
