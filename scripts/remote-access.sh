#!/usr/bin/env bash
set -euo pipefail
umask 077
say() { printf "remote: %s\n" "$*"; }
die() { printf "remote: error: %s\n" "$*" >&2; exit 1; }
config_guidance() {
    printf '%s\n' 'Prepare ~/.config/.links/ under the configuration owner home: xray.json (required), frpc-NAME.toml (optional).'
}
missing_config() { printf 'remote: error: missing %s\n' "$1" >&2; config_guidance >&2; exit 1; }
action=${1:-help}
tailscale_socks_addr=127.0.0.1:1055
tailscale_socks_flag="--socks5-server=$tailscale_socks_addr"
[[ $# == 0 ]] || shift
case "$action" in
    help|-h|--help)
        [[ $# == 0 ]] || die "help takes no options"
        echo "Commands: install check start stop restart enable disable status logs; option: --dry-run"
        config_guidance
        exit;;
    install|check|start|stop|restart|enable|disable|status|logs) ;;
    *) die "unknown command: $action";;
esac
dry=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --dry-run) dry=1;;
        *) die "unknown option: $1";;
    esac
    shift
done
case "$(uname -s)" in
    Linux) platform=linux;;
    Darwin) platform=darwin;;
    *) die "Linux and macOS only";;
esac
owner=${SUDO_USER:-$(id -un)}
[[ "$owner" =~ ^[A-Za-z_][A-Za-z0-9_-]*$ && "$owner" != root ]] || die "a non-root configuration owner is required"
uid=$(id -u "$owner") || die "unknown owner"
[[ "$uid" =~ ^[0-9]+$ && "$uid" != 0 ]] || die "invalid owner"
caller_uid=$(id -u) || die "cannot determine caller identity"
[[ "$caller_uid" == 0 || "$caller_uid" == "$uid" ]] || die "caller must be root or the configuration owner"
if [[ "$platform" == linux ]]; then
    (( uid >= 1000 )) || die "configuration owner must be a regular user"
    record=$(getent passwd "$owner") || die "cannot read account metadata"
    IFS=: read -r name password account_uid group gecos home shell <<< "$record"
    [[ "$name" == "$owner" && "$account_uid" == "$uid" ]] || die "inconsistent account metadata"
    [[ "$home" == "/home/$owner" ]] || die "unsupported home path"
    statinfo() { stat -c "%u %a" "$1"; }
    as_owner() {
        if [[ "$caller_uid" == "$uid" ]]; then "$@"; else runuser -u "$owner" -- "$@"; fi
    }
    service_dir=/etc/systemd/system
    distro=$(awk '
        /^ID=/ {
            count++
            value=substr($0,4)
            if (value ~ /^"[a-z]+"$/ || value ~ /^\047[a-z]+\047$/) value=substr(value,2,length(value)-2)
        }
        END { if (count != 1 || value !~ /^[a-z]+$/) exit 1; print value }
    ' /etc/os-release) || die "cannot determine Linux distribution"
    case "$distro" in
        arch)
            xray=/usr/bin/xray
            frpc=/usr/bin/frpc
            assets=/usr/share/xray;;
        deepin)
            xray=/home/linuxbrew/.linuxbrew/opt/xray/libexec/xray
            frpc=/home/linuxbrew/.linuxbrew/opt/frpc/bin/frpc
            assets=/home/linuxbrew/.linuxbrew/opt/xray/share/xray;;
        *) die "Linux supports Deepin and Arch only";;
    esac
    home_parent=/home
else
    (( uid >= 500 )) || die "configuration owner must be a regular user"
    home=$(/usr/bin/dscl . -read "/Users/$owner" NFSHomeDirectory) || die "cannot read account metadata"
    home=${home#NFSHomeDirectory: }
    [[ "$home" == "/Users/$owner" ]] || die "unsupported home path"
    statinfo() { stat -f "%u %Lp" "$1"; }
    as_owner() {
        if [[ "$caller_uid" == "$uid" ]]; then "$@"; else /usr/bin/sudo -u "$owner" -- "$@"; fi
    }
    service_dir=/Library/LaunchDaemons
    home_parent=/Users
    case "$(uname -m)" in
        arm64) prefix=/opt/homebrew;;
        x86_64) prefix=/usr/local;;
        *) die "unsupported architecture";;
    esac
    xray=$prefix/opt/xray/libexec/xray
    frpc=$prefix/opt/frpc/bin/frpc
    assets=$prefix/opt/xray/share/xray
fi
safe_dir() {
    local path=$1 expected=$2 actual mode
    [[ -d "$path" && ! -L "$path" ]] || die "unsafe directory: $path"
    read -r actual mode < <(statinfo "$path")
    [[ "$actual" == "$expected" ]] && (( (8#$mode & 022) == 0 )) || die "unsafe directory ownership or mode: $path"
}
safe_config_file() {
    local path=$1 actual mode
    [[ -f "$path" && ! -L "$path" ]] || die "unsafe configuration file: $path"
    read -r actual mode < <(statinfo "$path")
    [[ "$actual" == "$uid" && "$mode" == 600 ]] || die "configuration must be owner-only: $path"
}
safe_root_file() {
    local file=$1 actual mode
    [[ -f "$file" && ! -L "$file" ]] || die "$2"
    read -r actual mode < <(statinfo "$file")
    [[ "$actual" == 0 ]] && (( (8#$mode & 022) == 0 )) || die "${3:-$2}"
}
[[ -d "$home_parent" && ! -L "$home_parent" && -d "$home" && ! -L "$home" ]] || die "unsafe home directory"
if [[ "$action" == install ]]; then
    safe_dir / 0
    safe_dir "$home_parent" 0
    read -r actual mode < <(statinfo "$home")
    [[ "$actual" == "$uid" ]] || die "unsafe home directory owner: $home"
fi
config=$home/.config/.links
if [[ ( "$action" == install || "$action" == check ) && ! -L "$home/.config" && ( ! -e "$home/.config" || -d "$home/.config" ) && ! -e "$config" && ! -L "$config" ]]; then
    missing_config "configuration directory: $config"
fi
if [[ "$action" == install ]]; then
    safe_dir "$home/.config" "$uid"
    safe_dir "$config" "$uid"
else
    [[ -d "$home/.config" && ! -L "$home/.config" && -d "$config" && ! -L "$config" ]] || die "unsafe configuration directory"
fi
shopt -s nullglob dotglob
ids=(xray)
for path in "$config"/*; do
    name=${path##*/}
    case "$name" in
        xray.json|.DS_Store) ;;
        *)
            if [[ ! "$name" =~ ^frpc-[A-Za-z0-9_-]+\.toml$ ]]; then
                [[ "$action" != install && "$action" != check ]] || die "unexpected configuration entry"
                continue
            fi
            ids+=("${name%.toml}");;
    esac
done
if [[ "$dry" == 1 ]]; then
    say "would $action for $owner using $config (no writes or service calls)"
    if [[ "$action" == install ]]; then
        say "would reuse matching services and install missing services; conflicting definitions fail"
        say "would configure SOCKS5 at $tailscale_socks_addr for system Homebrew Tailscale on macOS or the verified Deepin APT service; other Linux layouts require manual configuration"
        say "a Tailscale reload or restart may be needed"
    fi
    exit
fi
case "$action" in
    install|start|stop|restart|enable|disable)
        [[ "$caller_uid" == 0 ]] || die "run as root explicitly";;
esac
if [[ "$action" == install || "$action" == check ]]; then
    if [[ ! -e "$config/xray.json" && ! -L "$config/xray.json" ]]; then
        missing_config "configuration file: $config/xray.json"
    fi
    if [[ "$action" == install ]]; then
        read -r actual mode < <(statinfo "$config")
        [[ "$mode" == 700 ]] || die "configuration directory must be mode 0700"
    fi
    for id in "${ids[@]}"; do
        file=$config/$id.toml
        if [[ "$id" == xray ]]; then file=$config/xray.json; fi
        if [[ "$action" == install ]]; then
            safe_config_file "$file"
        else
            [[ -f "$file" && ! -L "$file" ]] || die "unsafe configuration file: $file"
        fi
    done
    [[ -x "$xray" && -d "$assets" ]] || die "required Xray program or assets are missing"
    if (( ${#ids[@]} > 1 )); then
        [[ -x "$frpc" ]] || die "required frpc program is missing"
    fi
    as_owner env "HOME=$home" "XRAY_LOCATION_ASSET=$assets" "$xray" run -test -c "$config/xray.json" >/dev/null 2>&1 || die "Xray configuration validation failed"
    for id in "${ids[@]}"; do
        [[ "$id" == xray ]] && continue
        as_owner env "HOME=$home" "$frpc" verify -c "$config/$id.toml" >/dev/null 2>&1 || die "frpc configuration validation failed: $id"
    done
    if [[ "$action" == check ]]; then
        say "configuration valid"
        exit
    fi
fi
service_path() {
    if [[ "$platform" == linux ]]; then
        printf "%s/remote-access-%s.service\n" "$service_dir" "$1"
    else
        printf "%s/com.remote-access.%s.plist\n" "$service_dir" "$1"
    fi
}
service_label() {
    if [[ "$platform" == linux ]]; then printf "remote-access-%s.service\n" "$1"
    else printf "com.remote-access.%s\n" "$1"; fi
}
safe_dir "$service_dir" 0
if [[ "$action" == install || "$action" == start || "$action" == stop || "$action" == restart || "$action" == enable || "$action" == disable ]]; then
    lock=/var/run/remote-access-thin.lock
    mkdir -m 700 "$lock" 2>/dev/null || die "another command is running or lock exists: $lock"
    trap 'rmdir -- "$lock"' EXIT
fi
launchd_query() {
    local label=$1 path=$2 jobpath
    job_loaded=0
    if job=$(LC_ALL=C launchctl print "system/$label" 2>&1); then
        job_loaded=1
        jobpath=$(printf "%s\n" "$job" | awk '$1 == "path" && $2 == "=" { print $3 }')
        [[ "$jobpath" == "$path" ]] || die "unexpected loaded job path: $label"
    else
        case "$job" in
            *"Could not find service \"$label\" in domain for system"*) ;;
            *) die "cannot inspect launchd system job: $label";;
        esac
    fi
}
match_service() {
    safe_root_file "$path" "unsafe service: $label"
    legacy_match=0
    if ! cmp -s "$path" "$stage/$id"; then
        if [[ "$platform" == linux && "$id" == frpc-* ]] && cmp -s "$path" "$stage/$id.legacy"; then
            legacy_match=1
        else
            die "existing service differs: $label"
        fi
    fi
}
check_fragment() {
    fragment=$(systemctl show -p FragmentPath --value "$label") || die "cannot inspect service fragment"
    [[ "$fragment" == "$path" ]] || die "unexpected service fragment: $label"
}
if [[ "$action" == install ]]; then
    stage=$(mktemp -d "$service_dir/.remote-access-thin.XXXXXX") || die "cannot create staging directory"
    ts_stage_dir=
    trap '
        rm -rf -- "$stage"
        if [[ -n "$ts_stage_dir" ]]; then rm -rf -- "$ts_stage_dir"; fi
        rmdir -- "$lock"
    ' EXIT
    logdir=/Library/Logs/remote-access-thin
    for id in "${ids[@]}"; do
        binary=$frpc
        args="-c $config/$id.toml"
        if [[ "$id" == xray ]]; then binary=$xray; args="run -c $config/xray.json"; fi
        if [[ "$platform" == linux ]]; then
            restart_delay=
            # Don't exhaust systemd's start limit while DNS is coming up.
            if [[ "$id" == frpc-* ]]; then restart_delay=$'RestartSec=5s\n'; fi
            cat > "$stage/$id" <<EOF
# remote-access-thin-v1
[Unit]
Description=Remote access thin $id
After=network-online.target
[Service]
User=$owner
Environment=HOME=$home
Environment=XRAY_LOCATION_ASSET=$assets
ExecStart=$binary $args
Restart=on-failure
${restart_delay}UMask=0077
[Install]
WantedBy=multi-user.target
EOF
            if [[ "$id" == frpc-* ]]; then
                grep -vxF 'RestartSec=5s' "$stage/$id" > "$stage/$id.legacy" || die "cannot render legacy service: $id"
            fi
        else
            if [[ "$id" == xray ]]; then
                argv="<string>run</string><string>-c</string><string>$config/xray.json</string>"
            else
                argv="<string>-c</string><string>$config/$id.toml</string>"
            fi
            cat > "$stage/$id" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>Comment</key><string>remote-access-thin-v1</string>
<key>Label</key><string>$(service_label "$id")</string>
<key>UserName</key><string>$owner</string>
<key>ProgramArguments</key><array><string>$binary</string>$argv</array>
<key>EnvironmentVariables</key><dict><key>HOME</key><string>$home</string><key>XRAY_LOCATION_ASSET</key><string>$assets</string></dict>
<key>RunAtLoad</key><true/><key>KeepAlive</key><true/><key>Disabled</key><true/>
<key>StandardOutPath</key><string>$logdir/$id.log</string>
<key>StandardErrorPath</key><string>$logdir/$id.err</string>
</dict></plist>
EOF
            /usr/bin/plutil -lint "$stage/$id" >/dev/null || die "invalid service definition: $id; earlier changes may remain"
        fi
        chmod 644 "$stage/$id"
    done
    new_ids=()
    new_count=0
fi
for id in "${ids[@]}"; do
    path=$(service_path "$id")
    label=$(service_label "$id")
    if [[ "$platform" == linux ]]; then
        state=$(systemctl show -p LoadState --value "$label") || die "cannot inspect service load state"
        drops=$(systemctl show -p DropInPaths --value "$label") || die "cannot inspect service drop-ins"
        [[ -z "$drops" && ! -e "$service_dir/$label.d" && ! -L "$service_dir/$label.d" && ! -e "/usr/lib/systemd/system/$label.d" && ! -L "/usr/lib/systemd/system/$label.d" && ! -e "/run/systemd/system/$label.d" && ! -L "/run/systemd/system/$label.d" ]] || die "service drop-in conflict: $label"
    else
        launchd_query "$label" "$path"
    fi
    if [[ "$action" == install ]]; then
        if [[ -e "$path" || -L "$path" ]]; then
            match_service
            if [[ "$platform" == linux ]]; then
                [[ "$state" == loaded ]] || die "existing service not loaded: $label"
                check_fragment
                if (( legacy_match )); then say "existing $label has no RestartSec=5s; retry delay remains unchanged"; fi
            fi
            continue
        fi
        if [[ "$platform" == linux ]]; then
            [[ "$state" == not-found ]] || die "existing service: $label"
            registered=$(systemctl list-unit-files --no-legend --no-pager) || die "cannot inspect service registration: $label"
            registered=$(printf '%s\n' "$registered" | awk -v label="$label" '$1 == label { print "found" }') || die "cannot inspect service registration: $label"
            [[ -z "$registered" ]] || die "service already registered: $label"
            for link in "$service_dir"/*.wants/"$label" "$service_dir"/*.requires/"$label" /run/systemd/system/*.wants/"$label" /run/systemd/system/*.requires/"$label" /usr/lib/systemd/system/*.wants/"$label" /usr/lib/systemd/system/*.requires/"$label"; do
                [[ ! -e "$link" && ! -L "$link" ]] || die "service already enabled: $label"
            done
        else
            [[ "$job_loaded" == 0 ]] || die "existing service: $label"
        fi
        new_ids+=("$id")
        (( new_count += 1 ))
        continue
    fi
    if [[ "$platform" == linux ]]; then
        [[ "$state" == loaded ]] || die "service not loaded: $label"
        check_fragment
    fi
    safe_root_file "$path" "missing managed service: $label" "unsafe service: $label"
    grep -Fq "remote-access-thin-v1" "$path" || die "unmanaged service: $label"
    if [[ "$platform" == linux ]]; then
        service_user=$(systemctl show -p User --value "$label") || die "cannot inspect service user: $label"
    else
        service_user=$(/usr/bin/plutil -extract UserName raw -o - "$path") || die "cannot inspect service user: $label"
    fi
    [[ "$service_user" == "$owner" ]] || die "service owner differs from configuration owner: $label"
done
if [[ "$action" != install ]]; then
    rc=0
    for id in "${ids[@]}"; do
        label=$(service_label "$id")
        if [[ "$platform" == linux ]]; then
            if [[ "$action" == logs ]]; then
                journalctl --no-pager -n 200 -u "$label" || rc=1
            elif [[ "$action" == status ]]; then
                systemctl --no-pager --full status "$label" || rc=1
            else
                systemctl "$action" "$label" || rc=1
            fi
        else
            launchd_query "$label" "$(service_path "$id")"
            case "$action" in
                start)
                    if [[ "$job_loaded" == 1 ]]; then launchctl kickstart "system/$label" || rc=1
                    else launchctl bootstrap system "$(service_path "$id")" || rc=1; fi;;
                stop) if [[ "$job_loaded" == 1 ]]; then launchctl bootout "system/$label" || rc=1; fi;;
                restart)
                    if [[ "$job_loaded" == 1 ]]; then launchctl kickstart -k "system/$label" || rc=1
                    else launchctl bootstrap system "$(service_path "$id")" || rc=1; fi;;
                status)
                    if [[ "$job_loaded" == 1 ]]; then printf "%s\n" "$job"
                    else printf 'remote: service not loaded: %s\n' "$label" >&2; rc=1; fi;;
                logs)
                    logdir=/Library/Logs/remote-access-thin
                    safe_dir /Library/Logs 0
                    safe_dir "$logdir" 0
                    for file in "$logdir/$id.log" "$logdir/$id.err"; do
                        safe_config_file "$file"
                        tail -n 200 "$file" || rc=1
                    done;;
                *) launchctl "$action" "system/$label" || rc=1;;
            esac
        fi
    done
    exit "$rc"
fi
# Inspect one argument at a time so plist extraction and validation stay ordered.
check_socks_arg() {
    local arg=$1
    if (( ts_pending )); then
        [[ "$arg" == "$tailscale_socks_addr" ]] || die "conflicting Tailscale SOCKS5 listener"
        ts_pending=0
        return
    fi
    case "$arg" in
        --) die "$2";;
        -socks5-server|--socks5-server) ts_pending=1;;
        -socks5-server=*|--socks5-server=*)
            [[ "${arg#*=}" == "$tailscale_socks_addr" ]] || die "conflicting Tailscale SOCKS5 listener";;
        *) return 0;;
    esac
    (( ts_seen += 1 ))
    (( ts_seen <= 1 )) || die "duplicate Tailscale SOCKS5 listener"
}
parse_env_value() {
    ts_value=${1#*=}
    case "$ts_value" in
        \"*\") ts_value=${ts_value#\"}; ts_value=${ts_value%\"};;
        \'*\') ts_value=${ts_value#\'}; ts_value=${ts_value%\'};;
    esac
    [[ "$ts_value" =~ ^[A-Za-z0-9_./:=,@+\ -]*$ ]] || die "$2"
}
stage_tailscale() {
    ts_target=$1
    ts_original=$2/tailscale.original
    ts_updated=$2/tailscale
    ts_kind=$3
    ts_effects=$4
    ts_apply=$5
    cp -p "$ts_target" "$ts_original" || die "cannot snapshot Tailscale $ts_kind"
    safe_root_file "$ts_original" "unsafe staged Tailscale $ts_kind"
    cp -p "$ts_original" "$ts_updated" || die "cannot stage Tailscale $ts_kind"
}
tailscale_change=0
tailscale_present=0
if [[ "$platform" == darwin ]]; then
    tailscale_plist=$service_dir/sh.brew.tailscale.plist
    if [[ -e "$tailscale_plist" || -L "$tailscale_plist" ]]; then
        tailscale_present=1
        safe_dir /Library 0
        safe_root_file "$tailscale_plist" "unsafe Tailscale plist: $tailscale_plist" "unsafe Tailscale plist ownership or mode"
        stage_tailscale "$tailscale_plist" "$stage" plist "earlier services or logs may remain" reload
        /usr/bin/plutil -lint "$stage/tailscale" >/dev/null || die "invalid Tailscale plist"
        ts_label=$(/usr/bin/plutil -extract Label raw -expect string -n -o - "$stage/tailscale" && printf '.') || die "invalid Tailscale label"
        ts_label=${ts_label%.}
        [[ "$ts_label" == sh.brew.tailscale ]] || die "unexpected Tailscale label"
        ts_count=$(/usr/bin/plutil -extract ProgramArguments raw -expect array -o - "$stage/tailscale") || die "invalid Tailscale arguments"
        [[ "$ts_count" =~ ^[0-9]+$ && "$ts_count" -gt 0 ]] || die "empty Tailscale arguments"
        ts_binary=$(/usr/bin/plutil -extract ProgramArguments.0 raw -expect string -n -o - "$stage/tailscale" && printf '.') || die "invalid Tailscale binary"
        ts_binary=${ts_binary%.}
        [[ "$ts_binary" == "$prefix/opt/tailscale/bin/tailscaled" ]] || die "unexpected Tailscale binary: $ts_binary"
        if /usr/bin/plutil -type Program "$stage/tailscale" >/dev/null 2>&1; then
            ts_program=$(/usr/bin/plutil -extract Program raw -expect string -n -o - "$stage/tailscale" && printf '.') || die "invalid Tailscale Program"
            ts_program=${ts_program%.}
            [[ "$ts_program" == "$ts_binary" ]] || die "unexpected Tailscale Program"
        fi
        ts_seen=0
        ts_pending=0
        for (( ts_i=1; ts_i<ts_count; ts_i++ )); do
            # The sentinel preserves trailing newlines in arguments during command substitution.
            ts_arg=$(/usr/bin/plutil -extract "ProgramArguments.$ts_i" raw -expect string -n -o - "$stage/tailscale" && printf '.') || die "invalid Tailscale argument"
            ts_arg=${ts_arg%.}
            check_socks_arg "$ts_arg" "Tailscale argument terminator prevents safe SOCKS5 configuration"
        done
        (( ts_pending == 0 )) || die "missing Tailscale SOCKS5 listener value"
        if (( ts_seen == 0 )); then
            /usr/bin/plutil -insert ProgramArguments -string "$tailscale_socks_flag" -append "$stage/tailscale" || die "cannot update Tailscale arguments"
            /usr/bin/plutil -lint "$stage/tailscale" >/dev/null || die "invalid staged Tailscale plist"
            tailscale_change=1
        fi
    else
        say "system Homebrew Tailscale plist absent; skipping SOCKS5 configuration"
    fi
else
    # Only the verified Deepin APT unit is automatically configured.
    ts_properties=
    ts_supported=1
    if [[ "$distro" == deepin ]] && ts_properties=$(systemctl show --all -p LoadState -p FragmentPath -p EnvironmentFiles -p DropInPaths -p Environment -p PassEnvironment -p UnsetEnvironment tailscaled.service | LC_ALL=C sort); then
        ts_expected='DropInPaths=
Environment=
EnvironmentFiles=/etc/default/tailscaled (ignore_errors=no)
FragmentPath=/usr/lib/systemd/system/tailscaled.service
LoadState=loaded
PassEnvironment=
UnsetEnvironment='
        if [[ "$ts_properties" != "$ts_expected" ]] ||
           ! ts_exec=$(systemctl show -p ExecStart --value tailscaled.service) ||
           [[ "$ts_exec" != '{ path=/usr/sbin/tailscaled ; argv[]=/usr/sbin/tailscaled --state=/var/lib/tailscale/tailscaled.state --socket=/run/tailscale/tailscaled.sock --port=${PORT} $FLAGS ; ignore_errors=no ; '* ||
              "$ts_exec" != *' }' || "$ts_exec" == *'} ; {'* ]]; then
            ts_supported=0
        fi
    else
        ts_supported=0
    fi
    if [[ $'\n'"$ts_properties"$'\n' == *$'\nLoadState=not-found\n'* ]]; then
        say "Tailscale service absent; skipping SOCKS5 configuration"
    elif [[ "$ts_supported" != 1 ]]; then
        say "Tailscale service layout is not the verified Deepin APT setup; configure SOCKS5 at $tailscale_socks_addr manually"
    else
        ts_env=/etc/default/tailscaled
        safe_dir /etc 0
        safe_dir "${ts_env%/*}" 0
        safe_root_file "$ts_env" "unsafe or missing Tailscale environment file: $ts_env" "unsafe Tailscale environment file"
        ts_stage_dir=$(mktemp -d "${ts_env%/*}/.remote-access-thin.XXXXXX") || die "cannot stage Tailscale environment"
        stage_tailscale "$ts_env" "$ts_stage_dir" environment "earlier services may remain" restart
        ts_found=0
        ts_seen=0
        ts_pending=0
        {
            while IFS= read -r ts_line || [[ -n "$ts_line" ]]; do
                case "$ts_line" in
                    ''|\#*) ;;
                    FLAGS=*)
                        (( ts_found += 1 ))
                        (( ts_found == 1 )) || die "duplicate FLAGS assignment"
                        parse_env_value "$ts_line" "unsupported Tailscale FLAGS syntax"
                        read -r -a ts_words <<< "$ts_value"
                        for ts_word in ${ts_words[@]+"${ts_words[@]}"}; do
                            check_socks_arg "$ts_word" "Tailscale argument terminator prevents SOCKS5 configuration"
                        done
                        (( ts_pending == 0 )) || die "missing Tailscale SOCKS5 listener value"
                        if (( ts_seen == 0 )); then
                            ts_line="FLAGS=\"${ts_value:+$ts_value }$tailscale_socks_flag\""
                            tailscale_change=1
                        fi;;
                    *)
                        [[ "$ts_line" =~ ^[A-Za-z_][A-Za-z0-9_]*= ]] || die "unsupported Tailscale environment syntax"
                        parse_env_value "$ts_line" "unsupported Tailscale environment value";;
                esac
                printf '%s\n' "$ts_line"
            done < "$ts_original"
            if (( ts_found == 0 )); then
                printf 'FLAGS="%s"\n' "$tailscale_socks_flag"
                tailscale_change=1
            fi
        } > "$ts_updated"
        tailscale_present=1
    fi
fi
if [[ "$platform" == darwin ]]; then
    safe_dir /Library/Logs 0
    if [[ -e "$logdir" || -L "$logdir" ]]; then
        safe_dir "$logdir" 0
        read -r actual mode < <(statinfo "$logdir")
        [[ "$mode" == 755 ]] || die "unsafe log directory mode"
    fi
    for id in "${ids[@]}"; do
        path=$(service_path "$id")
        if [[ -e "$path" ]]; then
            safe_config_file "$logdir/$id.log"
            safe_config_file "$logdir/$id.err"
        else
            for file in "$logdir/$id.log" "$logdir/$id.err"; do
                [[ ! -e "$file" && ! -L "$file" ]] || die "existing log file: $file"
            done
        fi
    done
    for id in ${new_ids[@]+"${new_ids[@]}"}; do
        launchctl disable "system/$(service_label "$id")" || die "could not disable job; previous changes may remain"
    done
    if [[ ! -d "$logdir" ]]; then mkdir -m 755 "$logdir" || die "cannot create log directory"; fi
    safe_dir "$logdir" 0
    for id in ${new_ids[@]+"${new_ids[@]}"}; do
        for file in "$logdir/$id.log" "$logdir/$id.err"; do
            (set -o noclobber; : > "$file") || die "cannot create log; earlier changes may remain"
            chown "$owner" "$file"
            chmod 600 "$file"
        done
    done
fi
for id in ${new_ids[@]+"${new_ids[@]}"}; do
    ln "$stage/$id" "$(service_path "$id")" || die "could not register $id; earlier services or logs may remain"
done
if (( tailscale_change )); then
    safe_root_file "$ts_original" "unsafe staged Tailscale $ts_kind; $ts_effects"
    safe_root_file "$ts_updated" "unsafe staged Tailscale $ts_kind; $ts_effects"
    safe_root_file "$ts_target" "Tailscale $ts_kind changed; $ts_effects" "unsafe Tailscale $ts_kind; $ts_effects"
    cmp -s "$ts_target" "$ts_original" || die "Tailscale $ts_kind changed; $ts_effects"
    mv -f "$ts_updated" "$ts_target" || die "cannot install Tailscale $ts_kind; $ts_effects"
    say "Tailscale SOCKS5 configured at $tailscale_socks_addr; $ts_apply Tailscale separately to apply it"
elif (( tailscale_present )); then
    say "Tailscale SOCKS5 already configured at $tailscale_socks_addr; reload or restart Tailscale separately if needed"
fi
if [[ "$platform" == linux ]]; then
    if (( new_count )); then systemctl daemon-reload || die "daemon-reload failed; registered services remain"; fi
fi
say "install complete; new services are not enabled or started, and existing services are unchanged"
