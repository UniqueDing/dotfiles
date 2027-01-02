install_windows_fonts() {
    FONT_DIR="$LOCALAPPDATA/Microsoft/Windows/Fonts"
    install_nerd_fonts
    register_windows_fonts
}

register_windows_fonts() {
    powershell.exe -NoProfile -ExecutionPolicy Bypass -Command '
$ErrorActionPreference = "Stop"
$fontDir = Join-Path $env:LOCALAPPDATA "Microsoft\Windows\Fonts"
$registryPath = "HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts"
Get-ChildItem -Path $fontDir -Include *.ttf,*.otf -Recurse | ForEach-Object {
    $fontType = if ($_.Extension -ieq ".otf") { "OpenType" } else { "TrueType" }
    $name = "$($_.BaseName) ($fontType)"
    New-ItemProperty -Path $registryPath -Name $name -Value $_.FullName -PropertyType String -Force | Out-Null
}
'
}
