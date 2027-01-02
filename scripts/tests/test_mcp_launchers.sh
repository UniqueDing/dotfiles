#!/usr/bin/env bash
set -euo pipefail
root="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd -P)"
work="$(mktemp -d "${TMPDIR:-/tmp}/mcp-launchers.XXXXXXXX")"
trap 'rm -rf -- "$work"' EXIT
export HOME="$work/home" TEST_PREFIX="$work/brew" TEST_LOG="$work/log"
export XDG_DATA_HOME="$HOME/.local/share" XDG_CACHE_HOME="$HOME/.cache" XDG_BIN_HOME="$HOME/.local/bin"
unset UV_TOOL_BIN_DIR
mkdir -p "$HOME/.brew/bin" "$TEST_PREFIX/bin" "$work/path" "$HOME/.config"
ln -s "$root/conf/opencode" "$HOME/.config/opencode"
cat > "$HOME/.brew/bin/brew" <<'MOCK'
#!/usr/bin/env bash
[[ "$1" == --prefix ]] || exit 1
if [[ ${2:-} == node@24 ]]; then printf '%s\n' "$TEST_PREFIX/opt/node@24"; else printf '%s\n' "$TEST_PREFIX"; fi
MOCK
cat > "$work/mock" <<'MOCK'
#!/usr/bin/env bash
printf 'bin=%s\n' "$(basename "$0")" >> "$TEST_LOG"
printf 'path=%s\n' "$0" >> "$TEST_LOG"
printf 'arg=%s\n' "$@" >> "$TEST_LOG"
printf 'proxy=%s library=%s shell=%s uri=%s backend=%s promos=%s offline=%s\n' "${http_proxy-unset}" "${LD_LIBRARY_PATH-unset}" "${COMPUTER_USE_LINUX_ENABLE_SHELL-unset}" "${LIBVIRT_URI-unset}" "${BOXES_INPUT_BACKEND-unset}" "${BASIC_MEMORY_NO_PROMOS-unset}" "${SE_OFFLINE-unset}" >> "$TEST_LOG"
MOCK
chmod +x "$HOME/.brew/bin/brew" "$work/mock"
for name in basic-memory boxes-mcp firefox-mcp computer-use-linux codegraph; do cp "$work/mock" "$TEST_PREFIX/bin/$name"; done
cp "$work/mock" "$work/path/firefox"
cp "$work/mock" "$work/path/codegraph"
export PATH="$work/path:$PATH" http_proxy=bad LD_LIBRARY_PATH=bad
run() { : > "$TEST_LOG"; bash "$@"; }
check() { grep -Fx -- "$1" "$TEST_LOG" >/dev/null || { cat "$TEST_LOG" >&2; echo "missing: $1" >&2; exit 1; }; }
run "$HOME/.config/opencode/scripts/basic-memory.sh" extra
check 'bin=basic-memory'; check 'arg=mcp'; check 'arg=extra'; grep -q 'proxy=unset .*promos=1' "$TEST_LOG"
run "$HOME/.config/opencode/scripts/boxes-mcp.sh" extra
check 'bin=boxes-mcp'; check 'arg=extra'; grep -q 'library=unset .*uri=qemu:///system backend=qmp' "$TEST_LOG"
run "$HOME/.config/opencode/scripts/firefox-mcp.sh" extra
check 'bin=firefox-mcp'; check 'arg=--tool-preset'; check 'arg=slim'; check 'arg=extra'; grep -q 'library=unset .*offline=true' "$TEST_LOG"
[[ -f "$HOME/.local/share/firefox-mcp/firefox_mcp_profile/.firefox-mcp" ]]
run "$HOME/.config/opencode/scripts/computer-use.sh"
check 'bin=computer-use-linux'; check 'arg=mcp'; grep -q 'library=unset shell=0' "$TEST_LOG"
run "$HOME/.config/opencode/scripts/codegraph.sh" serve --mcp
check 'bin=codegraph'; check 'arg=serve'; check 'arg=--mcp'
check "path=$TEST_PREFIX/bin/codegraph"
# Older symlink entry points must also choose the Homebrew binary.
mkdir -p "$HOME/.local/bin"
ln -s ../../.config/opencode/../../modules/opencode/codegraph.sh "$HOME/.local/bin/codegraph"
run "$HOME/.local/bin/codegraph" serve --mcp
check 'bin=codegraph'; check 'arg=--mcp'
check "path=$TEST_PREFIX/bin/codegraph"
# With no formula, legacy CLI, or Brew Node, use PATH and skip launcher symlinks.
rm -- "$TEST_PREFIX/bin/codegraph"
mkdir -p "$work/shadow"
ln -s "$root/modules/opencode/codegraph.sh" "$work/shadow/codegraph"
PATH="$work/shadow:$PATH"
run "$HOME/.config/opencode/scripts/codegraph.sh" serve --mcp
check "path=$work/path/codegraph"; check 'arg=serve'; check 'arg=--mcp'
run "$HOME/.local/bin/codegraph" serve --mcp
check "path=$work/path/codegraph"
rm -- "$work/shadow/codegraph"
ln -s "$root/conf/opencode/scripts/codegraph.sh" "$work/shadow/codegraph"
run "$HOME/.config/opencode/scripts/codegraph.sh" serve --mcp
check "path=$work/path/codegraph"
# When formulas are absent, the old managed installations remain usable.
rm -- "$TEST_PREFIX/bin/basic-memory" "$TEST_PREFIX/bin/boxes-mcp" "$TEST_PREFIX/bin/firefox-mcp" "$TEST_PREFIX/bin/computer-use-linux"
cp "$work/mock" "$HOME/.local/bin/basic-memory"
mkdir -p "$HOME/.local/share/boxes-mcp-current/dist/src" "$HOME/.local/share/mozilla-firefox-mcp/node_modules/.bin" "$HOME/.local/share/computer-use-linux/node_modules/.bin"
touch "$HOME/.local/share/boxes-mcp-current/dist/src/index.js"
cp "$work/mock" "$work/path/node"
cp "$work/mock" "$HOME/.local/share/mozilla-firefox-mcp/node_modules/.bin/firefox-mcp"
cp "$work/mock" "$HOME/.local/share/computer-use-linux/node_modules/.bin/computer-use-linux"
run "$HOME/.config/opencode/scripts/basic-memory.sh"; check 'bin=basic-memory'; check 'arg=mcp'
run "$HOME/.config/opencode/scripts/boxes-mcp.sh"; check 'bin=node'; check "arg=$HOME/.local/share/boxes-mcp-current/dist/src/index.js"
run "$HOME/.config/opencode/scripts/firefox-mcp.sh"; check 'bin=firefox-mcp'; check 'arg=slim'
run "$HOME/.config/opencode/scripts/computer-use.sh"; check 'bin=computer-use-linux'; check 'arg=mcp'
# Darwin uses Peekaboo with foreground permission, including its legacy path.
cat > "$work/path/uname" <<'MOCK'
#!/usr/bin/env bash
if [[ "$1" == -s ]]; then echo Darwin; else /usr/bin/uname "$@"; fi
MOCK
chmod +x "$work/path/uname"
cp "$work/mock" "$TEST_PREFIX/bin/peekaboo"
run "$HOME/.config/opencode/scripts/computer-use.sh" extra
check "path=$TEST_PREFIX/bin/peekaboo"; check 'arg=mcp'; check 'arg=--allow-foreground'; check 'arg=extra'
rm -- "$TEST_PREFIX/bin/peekaboo"
mkdir -p "$HOME/.local/share/peekaboo/node_modules/.bin"
cp "$work/mock" "$HOME/.local/share/peekaboo/node_modules/.bin/peekaboo"
run "$HOME/.config/opencode/scripts/computer-use.sh"
check "path=$HOME/.local/share/peekaboo/node_modules/.bin/peekaboo"; check 'arg=--allow-foreground'
printf 'MCP launcher mocks passed\n'
