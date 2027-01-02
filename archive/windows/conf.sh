link_windows_configs() {
    mkdir -p "$APPDATA" "$LOCALAPPDATA" "$USERPROFILE/.config"

    link_rime_configs "$APPDATA/Rime"
    ln -sfn "$CONF_DIR/nvim"      "$LOCALAPPDATA/nvim"
    ln -sfn "$CONF_DIR/lazygit"   "$APPDATA/lazygit"
    ln -sfn "$CONF_DIR/yazi"      "$APPDATA/yazi"
    ln -sfn "$CONF_DIR/starship"  "$USERPROFILE/.config/starship"
    ln -sfn "$CONF_DIR/gitconfig" "$USERPROFILE/.gitconfig"
    # If Git Bash symlinks fail on Windows, use junctions for directories instead.
    # cmd //c mklink /J "target" "source"
}

add_windows_terminal_git_bash() {
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command '
$ErrorActionPreference = "Stop"

$settingsPath = Join-Path $env:LOCALAPPDATA "Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"
if (-not (Test-Path $settingsPath)) {
    $settingsPath = Join-Path $env:LOCALAPPDATA "Microsoft\Windows Terminal\settings.json"
}

if (-not (Test-Path $settingsPath)) {
    throw "Windows Terminal settings.json not found"
}

$settings = Get-Content $settingsPath -Raw | ConvertFrom-Json
if (-not $settings.profiles) {
    $settings | Add-Member -MemberType NoteProperty -Name profiles -Value ([pscustomobject]@{ list = @() })
}
if (-not $settings.profiles.list) {
    $settings.profiles | Add-Member -MemberType NoteProperty -Name list -Value @()
}

$commandline = "`"C:\Program Files\Git\bin\bash.exe`" --login -i"
$icon = "C:\Program Files\Git\mingw64\share\git\git-for-windows.ico"
$exists = $settings.profiles.list | Where-Object { $_.name -eq "Git Bash" }

if (-not $exists) {
    $settings.profiles.list += [pscustomobject]@{
        guid = "{00000000-0000-0000-0000-000000000001}"
        name = "Git Bash"
        commandline = $commandline
        startingDirectory = "%USERPROFILE%"
        icon = $icon
    }
}

$settings | ConvertTo-Json -Depth 100 | Set-Content -Encoding UTF8 $settingsPath
'
}
