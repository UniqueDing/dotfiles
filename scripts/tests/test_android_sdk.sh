#!/usr/bin/env bash
set -euo pipefail

repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd -P)"
work="$(mktemp -d "${TMPDIR:-/tmp/opencode}/android-sdk-test.XXXXXX")"
trap 'rm -rf -- "$work"' EXIT
export HOME="$work/home with spaces" TEST_PREFIX="$work/brew with spaces" TEST_LOG="$work/log"
mkdir -p "$HOME/.brew/bin" "$TEST_PREFIX/bin" "$TEST_PREFIX/opt/openjdk/libexec/bin" \
    "$TEST_PREFIX/opt/openjdk/libexec/openjdk.jdk/Contents/Home/bin" "$work/nix"
cat > "$HOME/.brew/bin/brew" <<'EOF'
#!/usr/bin/env bash
[[ "$1" == --prefix ]] || exit 1
printf '%s\n' "$TEST_PREFIX"
EOF
cat > "$TEST_PREFIX/bin/sdkmanager" <<'EOF'
#!/usr/bin/env bash
printf 'sdk <%s> <%s> <%s>\n' "$JAVA_HOME" "$ANDROID_HOME" "$ANDROID_SDK_ROOT" >> "$TEST_LOG"
printf 'arg <%s>\n' "$@" >> "$TEST_LOG"
[[ "${FAIL_AT:-}" != "$2" ]]
EOF
cat > "$TEST_PREFIX/bin/flutter" <<'EOF'
#!/usr/bin/env bash
printf 'flutter' >> "$TEST_LOG"
printf ' <%s>' "$@" >> "$TEST_LOG"
printf '\n' >> "$TEST_LOG"
[[ "${FAIL_AT:-}" != "$1" ]]
EOF
cat > "$work/nix/uname" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "${TEST_OS:-Linux}"
EOF
cat > "$work/nix/sdkmanager" <<'EOF'
#!/usr/bin/env bash
exit 99
EOF
cp "$work/nix/sdkmanager" "$work/nix/java"
printf '#!/usr/bin/env bash\nexit 0\n' > "$TEST_PREFIX/opt/openjdk/libexec/bin/java"
cp "$TEST_PREFIX/opt/openjdk/libexec/bin/java" "$TEST_PREFIX/opt/openjdk/libexec/openjdk.jdk/Contents/Home/bin/java"
chmod +x "$HOME/.brew/bin/brew" "$TEST_PREFIX/bin/"* "$work/nix/"* \
    "$TEST_PREFIX/opt/openjdk/libexec/bin/java" "$TEST_PREFIX/opt/openjdk/libexec/openjdk.jdk/Contents/Home/bin/java"
export PATH="$work/nix:/usr/bin:/bin"
export JAVA_HOME="$work/nix" ANDROID_HOME="$work/custom sdk" ANDROID_SDK_ROOT="$work/other sdk"

bash "$repo/build.sh" sdk
grep -Fx "sdk <$TEST_PREFIX/opt/openjdk/libexec> <$ANDROID_HOME> <$ANDROID_HOME>" "$TEST_LOG"
grep -Fx "arg <--sdk_root=$ANDROID_HOME>" "$TEST_LOG"
grep -Fx 'arg <cmdline-tools;latest>' "$TEST_LOG"
grep -Fx 'arg <platform-tools>' "$TEST_LOG"
grep -Fx 'arg <platforms;android-36>' "$TEST_LOG"
grep -Fx 'arg <build-tools;36.0.0>' "$TEST_LOG"
grep -Fx "flutter <config> <--android-sdk> <$ANDROID_HOME>" "$TEST_LOG"
grep -Fx 'flutter <doctor> <--android-licenses>' "$TEST_LOG"

: > "$TEST_LOG"
unset ANDROID_HOME
export ANDROID_SDK_ROOT="$work/root only" TEST_OS=Darwin
bash "$repo/build.sh" sdk
grep -Fx "sdk <$TEST_PREFIX/opt/openjdk/libexec/openjdk.jdk/Contents/Home> <$ANDROID_SDK_ROOT> <$ANDROID_SDK_ROOT>" "$TEST_LOG"

: > "$TEST_LOG"
unset ANDROID_SDK_ROOT
bash "$repo/build.sh" sdk
grep -Fx "flutter <config> <--android-sdk> <$HOME/Library/Android/sdk>" "$TEST_LOG"

: > "$TEST_LOG"
export TEST_OS=Linux
if [[ ! -d /opt/android-sdk || ! -w /opt/android-sdk ]]; then
    bash "$repo/build.sh" sdk
    grep -Fx "flutter <config> <--android-sdk> <$HOME/Android/Sdk>" "$TEST_LOG"
fi

: > "$TEST_LOG"
export ANDROID_HOME="$TEST_PREFIX/share/android-commandlinetools"
bash "$repo/build.sh" sdk
if grep -Fq 'arg <cmdline-tools;latest>' "$TEST_LOG"; then
    echo 'Unexpected command-line tools installation in Brew SDK' >&2
    exit 1
fi

: > "$TEST_LOG"
export FAIL_AT=--licenses
if bash "$repo/build.sh" sdk; then
    echo 'License failure was ignored' >&2
    exit 1
fi
if grep -Fq 'flutter' "$TEST_LOG" || grep -Fq 'arg <--install>' "$TEST_LOG"; then
    echo 'Continued after license failure' >&2
    exit 1
fi

: > "$TEST_LOG"
export FAIL_AT=--install
if bash "$repo/build.sh" sdk; then
    echo 'Install failure was ignored' >&2
    exit 1
fi
if grep -Fq 'flutter' "$TEST_LOG"; then
    echo 'Continued after install failure' >&2
    exit 1
fi

: > "$TEST_LOG"
export FAIL_AT=config
if bash "$repo/build.sh" sdk; then
    echo 'Flutter configuration failure was ignored' >&2
    exit 1
fi
if grep -Fq 'flutter <doctor>' "$TEST_LOG"; then
    echo 'Continued after Flutter configuration failure' >&2
    exit 1
fi
echo 'Android SDK mock tests passed'
