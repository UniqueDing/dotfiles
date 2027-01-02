#!/usr/bin/env bash
set -euo pipefail
source_path="${BASH_SOURCE[0]}"
while [[ -L "$source_path" ]]; do
    link_dir="$(cd -P -- "$(dirname -- "$source_path")" && pwd -P)"
    source_path="$(readlink "$source_path")"
    [[ "$source_path" == /* ]] || source_path="$link_dir/$source_path"
done
dir="$(cd -- "$(dirname -- "$source_path")" && pwd -P)"
. "$dir/../../scripts/homebrew.sh"
if brew="$(homebrew_bin 2>/dev/null)" &&
   prefix="$("$brew" --prefix 2>/dev/null)" &&
   [[ -x "$prefix/bin/codegraph" && ! "$prefix/bin/codegraph" -ef "$source_path" &&
      ! "$prefix/bin/codegraph" -ef "$dir/../../conf/opencode/scripts/codegraph.sh" ]]; then
    exec "$prefix/bin/codegraph" "$@"
fi
cli="$HOME/.local/share/codegraph/node_modules/.bin/codegraph"
if [[ ! -f "$cli" ]]; then
    # Skip both launcher entry points, including symlinks to either of them.
    rest="$PATH:"
    while [[ -n "$rest" ]]; do
        entry="${rest%%:*}"
        rest="${rest#*:}"
        candidate="${entry:-.}/codegraph"
        if [[ -f "$candidate" && -x "$candidate" &&
              ! "$candidate" -ef "$dir/codegraph.sh" &&
              ! "$candidate" -ef "$dir/../../conf/opencode/scripts/codegraph.sh" ]]; then
            exec "$candidate" "$@"
        fi
    done
    echo 'codegraph: no Homebrew, legacy, or PATH installation found' >&2
    exit 1
fi
prefix="$(homebrew_prefix node@24)"
node="$prefix/bin/node"
[[ -x "$node" && -f "$cli" ]] || { echo 'codegraph: install node@24 and run bash build.sh opencode install' >&2; exit 1; }
export PATH="$prefix/bin:$PATH"
exec "$node" "$cli" "$@"
