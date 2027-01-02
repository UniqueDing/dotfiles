#!/usr/bin/env bash
# Build bottles in a fresh CI Homebrew installation, not on a developer machine.
set -euo pipefail

if [ "$#" -lt 3 ]; then
  echo "usage: $0 OUTPUT_DIR ROOT_URL FORMULA..." >&2
  exit 2
fi
output=$1
root_url=$2
shift 2
repo=$(cd "$(dirname "$0")/.." && pwd -P)
[ -n "$output" ] && [ -n "$root_url" ] || { echo "Output directory and root URL are required" >&2; exit 2; }
[ -f "$repo/scripts/mcp_bottles.py" ] || { echo "Missing scripts/mcp_bottles.py" >&2; exit 1; }
command -v brew >/dev/null
command -v git >/dev/null
command -v python3 >/dev/null
[ "$(id -u)" -ne 0 ] || { echo "Homebrew bottle jobs must not run as root" >&2; exit 1; }
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
export HOMEBREW_NO_AUTOREMOVE=1

case "$(uname -s):$(uname -m)" in
  Darwin:arm64|Linux:x86_64) ;;
  *) echo "Expected macOS ARM64 or Linux x86_64" >&2; exit 1 ;;
esac

# Refuse to replace an existing tap or installed formula. In particular, never
# uninstall an installation that predates this job.
existing_taps=$(brew tap)
if printf '%s\n' "$existing_taps" | grep -Fqx 'uniqueding/dotfiles'; then
  echo "uniqueding/dotfiles is already tapped; use a clean CI runner" >&2
  exit 1
fi
installed=$(brew list --formula --versions)
seen=' '
for name in "$@"; do
  case "$name" in
    ''|*[!a-z0-9@+_.-]*|.*|*/*) echo "Invalid formula name: $name" >&2; exit 2 ;;
  esac
  case "$seen" in *" $name "*) echo "Duplicate formula: $name" >&2; exit 2 ;; esac
  seen="$seen$name "
  [ -f "$repo/Formula/$name.rb" ] || { echo "Missing Formula/$name.rb" >&2; exit 1; }
  if printf '%s\n' "$installed" | awk -v name="$name" '$1 == name { found=1 } END { exit !found }'; then
    echo "$name is already installed; use a clean CI runner" >&2
    exit 1
  fi
done

mkdir -p "$output"
output=$(cd "$output" && pwd -P)
work=$(mktemp -d "${RUNNER_TEMP:-${TMPDIR:-/tmp}}/mcp-bottles.XXXXXXXX")
trap 'rm -rf -- "$work"' EXIT
mkdir -p "$work/tap/Formula" "$work/bottles"
paths=()
for name in "$@"; do
  cp "$repo/Formula/$name.rb" "$work/tap/Formula/$name.rb"
  paths+=("$work/tap/Formula/$name.rb")
done
python3 "$repo/scripts/mcp_bottles.py" strip "${paths[@]}"
git -C "$work/tap" init -q
git -C "$work/tap" add Formula
git -C "$work/tap" -c user.name='Bottle CI' -c user.email='bottle-ci@localhost' commit -qm 'Stage formulae for bottles'
brew tap --custom-remote uniqueding/dotfiles "$work/tap"
brew trust --tap uniqueding/dotfiles

smoke() {
  local name=$1 prefix
  prefix=$(brew --prefix "uniqueding/dotfiles/$name")
  case "$name" in
    basic-memory)
      "$prefix/bin/basic-memory" --version
      "$prefix/bin/bm" --version
      ;;
    fcitx5|fcitx5-gtk|fcitx5-qt)
      brew linkage --test "uniqueding/dotfiles/$name"
      brew test "uniqueding/dotfiles/$name"
      ;;
    *) "$prefix/bin/$name" --help ;;
  esac
}

for name in "$@"; do
  full="uniqueding/dotfiles/$name"
  mkdir "$work/bottles/$name"
  cd "$work/bottles/$name"
  # Ubuntu 24.04's GCC 13 crashes lowering Fcitx's C++20 coroutines.
  if [[ $name == fcitx5 ]]; then
    brew install gcc
    compilers=("$(brew --prefix gcc)"/bin/gcc-[0-9]*)
    [[ ${#compilers[@]} == 1 && -x ${compilers[0]} ]] || exit 1
    "${compilers[0]}" --version
    brew install --build-bottle --cc="${compilers[0]##*/}" "$full"
  else
    brew install --build-bottle "$full"
  fi
  smoke "$name"
  brew bottle --no-rebuild --json "--root-url=$root_url" "$full"

  # Extract and validate the single generated artifact; keep the Homebrew JSON
  # unchanged and use its release filename for the uploaded tarball.
  python3 - "$name" <<'PY'
import glob, hashlib, json, os, sys
name = sys.argv[1]
files = glob.glob("*.bottle.json")
if len(files) != 1:
    raise SystemExit("Expected exactly one bottle JSON for " + name)
with open(files[0], encoding="utf-8") as f:
    data = json.load(f)
entry = data.get("uniqueding/dotfiles/" + name)
if not entry or len(data) != 1 or len(entry["bottle"]["tags"]) != 1:
    raise SystemExit("Unexpected bottle JSON contents for " + name)
tag = next(iter(entry["bottle"]["tags"].values()))
local, release = tag["local_filename"], tag["filename"]
for value in (local, release):
    if not value or os.path.basename(value) != value or not value.endswith(".tar.gz"):
        raise SystemExit("Unsafe bottle filename: " + repr(value))
with open(local, "rb") as f:
    digest = hashlib.file_digest(f, "sha256").hexdigest() if hasattr(hashlib, "file_digest") else None
if digest is None:
    h = hashlib.sha256()
    with open(local, "rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    digest = h.hexdigest()
if digest != tag["sha256"]:
    raise SystemExit("Bottle checksum mismatch")
with open("artifact-paths", "w", encoding="utf-8") as f:
    f.write(local + "\n" + release + "\n" + files[0] + "\n")
PY
  {
    IFS= read -r local_file
    IFS= read -r release_file
    IFS= read -r json_file
  } < artifact-paths

  brew uninstall --ignore-dependencies "$full"
  brew install --formula --force-bottle "$PWD/$local_file"
  brew info --json=v2 "$full" | python3 -c '
import json, sys
data = json.load(sys.stdin)
formulae = data.get("formulae", [])
if len(formulae) != 1 or len(formulae[0].get("installed", [])) != 1 or formulae[0]["installed"][0].get("poured_from_bottle") is not True:
    raise SystemExit("Installed receipt does not confirm a bottle pour")
'
  smoke "$name"
  [ ! -e "$output/$release_file" ] && [ ! -e "$output/$json_file" ] || {
    echo "Refusing to overwrite bottle output for $name" >&2; exit 1;
  }
  cp "$local_file" "$output/$release_file"
  cp "$json_file" "$output/$json_file"
done
