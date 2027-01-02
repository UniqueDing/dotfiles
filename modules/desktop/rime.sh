#!/usr/bin/env bash
# Install only the reviewed, static files for the seven selected schemas.
set -euo pipefail

root=${DOTFILES_DIR:-$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)}
root=$(cd -- "$root" && pwd -P)
source_dir="$root/conf/rime"
source_dir=$(cd -- "$source_dir" && pwd -P)
data_home=${XDG_DATA_HOME:-"$HOME/.local/share"}
if [[ $data_home != /* ]]; then
  echo "XDG_DATA_HOME must be an absolute path" >&2
  exit 1
fi
dest="$data_home/fcitx5/rime"

# Older installations linked the entire directory, including the active
# dictionaries. Do not redirect a running input method or write through it.
if [[ -L $dest && $dest -ef $source_dir ]]; then
  echo "Keeping existing Rime directory link: $dest" >&2
  exit 0
fi

# Never create files through a directory symlink into the checkout.
resolved_dest=$(realpath -m -- "$dest")
case "$resolved_dest/" in
  "$root/"*) echo "Refusing to deploy inside the dotfiles checkout: $dest" >&2; exit 1 ;;
esac
case "$resolved_dest/" in
  "$source_dir/"*) echo "Refusing to deploy inside the Rime source: $dest" >&2; exit 1 ;;
esac
if [[ -L $dest ]]; then
  echo "Refusing to deploy through a symlinked Rime directory: $dest" >&2
  exit 1
fi

files=(
  default.custom.yaml
  pinyin_simp.schema.yaml pinyin_simp.dict.yaml pinyin_simp.custom.yaml
  wubi86.schema.yaml wubi86.dict.yaml wubi86.custom.yaml
  japanese.schema.yaml japanese.dict.yaml japanese.custom.yaml
  japanese.mozc.dict.yaml japanese.jmdict.dict.yaml japanese.kana.dict.yaml
  hangeul2set.schema.yaml hangeul2set.dict.yaml hangeul2set.custom.yaml
  hangeul2set_phrase.txt
  russian_test.schema.yaml russian_test.dict.yaml russian_test.custom.yaml
  greek_colemak.schema.yaml greek_colemak.dict.yaml
  arabic_colemak.schema.yaml arabic_colemak.dict.yaml
  opencc/hira2kata.json opencc/hira2kata.txt opencc/mars.json opencc/mars.txt
  icon/pinyin.ico icon/wubi.ico icon/jp.ico icon/korean.ico
)

# Fail before creating anything if a reviewed input is missing or redirects.
for file in "${files[@]}"; do
  path="$source_dir/$file"
  if [[ ! -f $path || -L $path || $(realpath -- "$path") != "$path" ]]; then
    echo "Missing or symlinked Rime source: $path" >&2
    exit 1
  fi
done

mkdir -p -- "$dest"
for file in "${files[@]}"; do
  target="$dest/$file"
  parent=${target%/*}
  if [[ $parent != "$dest" ]]; then
    # Do not follow existing unmanaged directory symlinks, even outside the repo.
    if [[ -L $parent || ( -e $parent && ! -d $parent ) ]]; then
      echo "Preserving obstructed Rime directory: $parent" >&2
      continue
    fi
    mkdir -p -- "$parent"
  fi
  if [[ -e $target || -L $target ]]; then
    continue
  fi
  case "$file" in
    # These may be edited by the user or Rime; never point them at the checkout.
    default.custom.yaml|hangeul2set_phrase.txt)
      ( set -o noclobber; cat -- "$source_dir/$file" > "$target" )
      ;;
    *) ln -s -- "$source_dir/$file" "$target" ;;
  esac
done
profile="${XDG_CONFIG_HOME:-$HOME/.config}/fcitx5/profile"
if [[ ! -e $profile && ! -L $profile && ! -L ${profile%/*} && $(realpath -m -- "$profile") != "$root/"* ]]; then
  mkdir -p -- "${profile%/*}"
  # Fcitx rewrites its profile. Seed a private copy only on first use.
  ( set -o noclobber; cat -- "$root/conf/fcitx5/config/profile" > "$profile" )
fi
echo "Rime static files deployed to $dest; existing files were preserved."
