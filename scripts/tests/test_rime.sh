#!/usr/bin/env bash
set -euo pipefail

repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)
test_root=$(mktemp -d "${TMPDIR:-/tmp/opencode}/rime-test.XXXXXXXX")
trap 'rm -rf -- "$test_root"' EXIT
export HOME="$test_root/home"
export XDG_DATA_HOME="$test_root/data"
export XDG_CONFIG_HOME="$test_root/config"
export DOTFILES_DIR="$repo"
mkdir -p -- "$HOME"
script="$repo/modules/desktop/rime.sh"
dest="$XDG_DATA_HOME/fcitx5/rime"

bash "$script"
profile="$XDG_CONFIG_HOME/fcitx5/profile"
[[ ! -L $profile ]]
grep -qx 'DefaultIM=rime' "$profile"
printf 'my profile\n' > "$profile"
for schema in pinyin_simp wubi86 japanese hangeul2set russian_test greek_colemak arabic_colemak; do
  [[ -L $dest/$schema.schema.yaml && -L $dest/$schema.dict.yaml ]]
done
[[ -f $dest/default.custom.yaml && ! -L $dest/default.custom.yaml ]]
[[ -f $dest/hangeul2set_phrase.txt && ! -L $dest/hangeul2set_phrase.txt ]]
[[ -L $dest/opencc/hira2kata.txt && -L $dest/opencc/mars.txt ]]
[[ ! -e $dest/build && ! -e $dest/user.yaml && ! -e $dest/japanese.userdb ]]

# Existing regular files, dangling links, and user data are never replaced.
rm -- "$dest/pinyin_simp.schema.yaml" "$dest/wubi86.schema.yaml"
printf 'mine\n' > "$dest/pinyin_simp.schema.yaml"
ln -s -- "$test_root/missing" "$dest/wubi86.schema.yaml"
mkdir -- "$dest/japanese.userdb"
printf 'private\n' > "$dest/japanese.userdb/data"
bash "$script"
[[ $(cat "$dest/pinyin_simp.schema.yaml") == mine ]]
[[ $(readlink -- "$dest/wubi86.schema.yaml") == "$test_root/missing" ]]
[[ $(cat "$dest/japanese.userdb/data") == private ]]
[[ $(cat "$profile") == 'my profile' ]]

# A pre-existing source link is preserved without writing through it.
rm -- "$dest/default.custom.yaml"
ln -s -- "$repo/conf/rime/default.custom.yaml" "$dest/default.custom.yaml"
before=$(sha256sum -- "$repo/conf/rime/default.custom.yaml")
bash "$script"
[[ $(sha256sum -- "$repo/conf/rime/default.custom.yaml") == "$before" ]]

# Preserve the existing directory-level deployment without touching its data.
export XDG_DATA_HOME="$test_root/link-data"
mkdir -p -- "$XDG_DATA_HOME/fcitx5"
ln -s -- "$repo/conf/rime" "$XDG_DATA_HOME/fcitx5/rime"
bash "$script"
[[ -L $XDG_DATA_HOME/fcitx5/rime ]]
rm "$XDG_DATA_HOME/fcitx5/rime"
ln -s -- "$repo/conf" "$XDG_DATA_HOME/fcitx5/rime"
if bash "$script"; then
  echo "Expected repository destination refusal" >&2
  exit 1
fi

# A linked subdirectory is preserved, not populated.
export XDG_DATA_HOME="$test_root/subdir-data"
mkdir -p -- "$XDG_DATA_HOME/fcitx5/rime" "$test_root/external"
ln -s -- "$test_root/external" "$XDG_DATA_HOME/fcitx5/rime/opencc"
bash "$script"
[[ -z $(ls -A -- "$test_root/external") ]]

echo "Rime isolated tests passed."
