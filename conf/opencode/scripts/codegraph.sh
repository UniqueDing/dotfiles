#!/usr/bin/env bash
set -euo pipefail
dir="$(cd -P -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
exec bash "$dir/../../../modules/opencode/codegraph.sh" "$@"
