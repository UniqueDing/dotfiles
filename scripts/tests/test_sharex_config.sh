#!/usr/bin/env bash
set -euo pipefail
repo="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
fixture="$(mktemp -d "${TMPDIR:-/tmp}/sharex-test.XXXXXX")"
trap 'rm -rf -- "$fixture"' EXIT
export DOTFILES_DIR="$repo" PATH="$fixture/bin:$PATH"
mkdir -p "$fixture/bin"
printf '#!/usr/bin/env bash\n[[ "${SHAREX_TEST_RUNNING:-0}" == 1 ]]\n' > "$fixture/bin/pgrep"
chmod +x "$fixture/bin/pgrep"
source "$repo/scripts/conf.sh"

for platform in macos linux; do
    export HOME="$fixture/$platform/home" XDG_CONFIG_HOME="$fixture/$platform/xdg"
    if [[ "$platform" == macos ]]; then dir="$HOME/Documents/ShareX"; gif='D6, Shift, Alt'
    else dir="$XDG_CONFIG_HOME/ShareX"; gif='PrintScreen, Shift, Control'; fi
    [[ "$HOME" == "$fixture/"* && "$XDG_CONFIG_HOME" == "$fixture/"* && "$dir" == "$fixture/"* ]]
    mkdir -p "$dir"
    app="$dir/ApplicationConfig.json" hot="$dir/HotkeysConfig.json"
    printf '%s\n' '{"CustomOption":{"keep":true},"DefaultTaskSettings":{"CustomTask":"keep","CaptureSettings":{"CustomCapture":42,"RegionCaptureOptions":{"CustomRegion":"keep","QuickCapture":true},"FFmpegOptions":{"OverrideCLIPath":false,"CLIPath":"/custom/ffmpeg","CustomFFmpeg":"keep"}}}}' > "$app"
    printf '%s\n' '{"Hotkeys":[{"TaskSettings":{"Job":"CustomJob"},"HotkeyInfo":{"Hotkey":"F12"}}]}' > "$hot"
    configure_sharex "$platform"
    jq -e '.CustomOption.keep == true and .DefaultTaskSettings.CustomTask == "keep" and
      (.DefaultTaskSettings | .AfterCaptureJob == "CopyImageToClipboard, SaveImageToFile" and
       (.CaptureSettings | .CustomCapture == 42 and .ScreenRecordFPS == 30 and .GIFFPS == 15 and .ScreenRecordShowCursor == true and
        (.RegionCaptureOptions | .CustomRegion == "keep" and .QuickCapture == false and .UseCustomToolbarButtonSize == true and .ToolbarButtonSize == 72) and
        .FFmpegOptions.CustomFFmpeg == "keep"))' "$app" >/dev/null
    jq -e '.DefaultTaskSettings.CaptureSettings.FFmpegOptions == {
      "OverrideCLIPath": false, "CLIPath": "/custom/ffmpeg", "CustomFFmpeg": "keep"
    }' "$app" >/dev/null
    jq -e --arg gif "$gif" '.Hotkeys | length == 5 and ([.[] | select(.TaskSettings.Job == "ScreenRecorderGIF" and .HotkeyInfo.Hotkey == $gif)] | length == 1)' "$hot" >/dev/null
    diff -u <(jq -S . "$repo/conf/sharex/hotkeys-$platform.json") <(jq -S . "$hot")
    cp "$app" "$fixture/app-before"; cp "$hot" "$fixture/hot-before"
    configure_sharex "$platform"
    cmp "$fixture/app-before" "$app"; cmp "$fixture/hot-before" "$hot"
    printf '%s\n' '{"custom":"running"}' > "$app"
    printf '%s\n' '{"Hotkeys":[]}' > "$hot"
    cp "$app" "$fixture/app-before"; cp "$hot" "$fixture/hot-before"
    export SHAREX_TEST_RUNNING=1
    configure_sharex "$platform" || true
    unset SHAREX_TEST_RUNNING
    cmp "$fixture/app-before" "$app"; cmp "$fixture/hot-before" "$hot"
done
printf '%s\n' 'ShareX configuration tests passed.'
