#!/usr/bin/env bash
set -euo pipefail

prefix="${ANDROID_BREW_PREFIX:?Run this script through build.sh sdk}"
sdkmanager="$prefix/bin/sdkmanager"
flutter="$prefix/bin/flutter"
case "$(uname -s)" in
    Darwin) JAVA_HOME="$prefix/opt/openjdk/libexec/openjdk.jdk/Contents/Home" ;;
    *) JAVA_HOME="$prefix/opt/openjdk/libexec" ;;
esac
export JAVA_HOME
export PATH="$JAVA_HOME/bin:$prefix/bin:$prefix/sbin:$PATH"

for executable in "$sdkmanager" "$flutter" "$JAVA_HOME/bin/java"; do
    if [[ ! -x "$executable" ]]; then
        echo "Missing Homebrew executable: $executable" >&2
        exit 1
    fi
done

if [[ -n "${ANDROID_HOME:-}" ]]; then
    sdk_root="$ANDROID_HOME"
elif [[ -n "${ANDROID_SDK_ROOT:-}" ]]; then
    sdk_root="$ANDROID_SDK_ROOT"
elif [[ -d /opt/android-sdk && -w /opt/android-sdk ]]; then
    sdk_root=/opt/android-sdk
elif [[ "$(uname -s)" == Darwin ]]; then
    sdk_root="$HOME/Library/Android/sdk"
else
    sdk_root="$HOME/Android/Sdk"
fi
mkdir -p "$sdk_root"
sdk_root="$(cd "$sdk_root" && pwd -P)"
export ANDROID_HOME="$sdk_root" ANDROID_SDK_ROOT="$sdk_root"

"$sdkmanager" "--sdk_root=$sdk_root" --licenses
brew_sdk="$prefix/share/android-commandlinetools"
if [[ -d "$brew_sdk" ]]; then
    brew_sdk="$(cd "$brew_sdk" && pwd -P)"
fi
if [[ "$sdk_root" != "$brew_sdk" ]]; then
    "$sdkmanager" "--sdk_root=$sdk_root" --install "cmdline-tools;latest"
fi
"$sdkmanager" "--sdk_root=$sdk_root" --install \
    "platform-tools" "platforms;android-36" "build-tools;36.0.0"
"$flutter" config --android-sdk "$sdk_root"
"$flutter" doctor --android-licenses
