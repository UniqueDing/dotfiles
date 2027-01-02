package_list_contains() {
    local needle="$1" package
    shift
    for package in "$@"; do
        [[ "$package" == "$needle" ]] && return 0
    done
    return 1
}

install_windows_packages() {
    local package_file="$DOTFILES_DIR/archive/windows/package/windows.list"
    local msys_package_file="$DOTFILES_DIR/archive/windows/package/windows-msys2.list"
    local package
    local windows_packages=()
    local msys_packages=()
    local update_status=0

    [[ -f "$package_file" ]] || { echo "error: required WinGet list not found: $package_file" >&2; return 1; }
    [[ -f "$msys_package_file" ]] || { echo "error: required MSYS2 package list not found: $msys_package_file" >&2; return 1; }

    load_package_list "$package_file"
    for package in "${PACKAGE_LIST[@]}"; do
        [[ "$package" =~ ^[[:alnum:].-]+$ ]] || { echo "error: invalid WinGet ID in $package_file: $package" >&2; return 1; }
        package_list_contains "$package" "${windows_packages[@]}" && { echo "error: duplicate WinGet ID in $package_file: $package" >&2; return 1; }
        windows_packages+=("$package")
    done
    ((${#windows_packages[@]} > 0)) || { echo "error: WinGet list is empty: $package_file" >&2; return 1; }

    load_package_list "$msys_package_file"
    for package in "${PACKAGE_LIST[@]}"; do
        [[ "$package" =~ ^[[:alnum:].-]+$ ]] || { echo "error: invalid MSYS2 package in $msys_package_file: $package" >&2; return 1; }
        package_list_contains "$package" "${msys_packages[@]}" && { echo "error: duplicate MSYS2 package in $msys_package_file: $package" >&2; return 1; }
        msys_packages+=("$package")
    done
    ((${#msys_packages[@]} > 0)) || { echo "error: MSYS2 package list is empty: $msys_package_file" >&2; return 1; }

    [[ "${MSYSTEM:-}" == "MSYS" ]] || { echo "error: run Windows package installation from an MSYS2 MSYS shell" >&2; return 1; }
    command -v powershell.exe >/dev/null 2>&1 || { echo "error: powershell.exe is required to install Windows packages" >&2; return 1; }
    pacman -Syu || update_status=$?
    if (( update_status != 0 )); then
        printf '%s\n' 'MSYS2 update did not complete. Close and reopen the MSYS shell, then rerun package setup.' >&2
        return "$update_status"
    fi
    pacman -S --needed "${msys_packages[@]}" || return 1
    for package in "${windows_packages[@]}"; do
        powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "winget install --id '$package' --exact --source winget --accept-package-agreements --accept-source-agreements" || return 1
    done
}
