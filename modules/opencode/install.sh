#!/usr/bin/env bash

_install_opencode_skills() (
    set -euo pipefail
    jq -r '.skills | to_entries[] | [.key, .value.source] | @tsv' "$DOTFILES_DIR/conf/skills/.skill-lock.json" |
        while IFS=$'\t' read -r name source; do
            [[ -f "${HOME:?}/.agents/skills/$name/SKILL.md" ]] && continue
            skills add "$source" --global --agent opencode --skill "$name" || return $?
        done
)

_install_openui_tui() (
    local src="$HOME/openui-opentui"
    if [[ ! -f "$src/opencode/tui.tsx" || ! -f "$src/bun.lock" ]]; then
        printf 'OpenUI requires the local openui-opentui checkout at %s\n' "$src" >&2
        return 1
    fi
    cd "$src" || return $?
    bun install --frozen-lockfile --ignore-scripts
)

install_opencode_environment() (
    export NODE_USE_ENV_PROXY="${NODE_USE_ENV_PROXY:-1}"
    (($# <= 1)) || { printf 'Usage: bash build.sh opencode [install|help|update]\n' >&2; return 2; }
    case "${1:-install}" in
        help|-h|--help)
            cat <<'HELP'
Usage: bash build.sh opencode [install|help|update]; install is the default.
First install Homebrew dependencies, including github-mcp-server and geckodriver.
Firefox MCP uses its own profile under ~/.local/share/firefox-mcp and launches Firefox automatically.
GitHub MCP runs the local github-mcp-server with the token from gh auth token.
Boxes MCP (Linux) uses the official npm release with virsh on qemu:///system.
OpenUI uses the independent ~/openui-opentui checkout. Alt+Shift+J enters card interaction; Esc exits.
Node uses existing environment proxies by default; set NODE_USE_ENV_PROXY=0 to opt out (requires a supported Node version).
install prepares tools, skills, and MCP packages; update refreshes GitHub skills and Homebrew MCP packages without restarting services.
Install attempts all components and exits nonzero if any failed.
CodeGraph MCP uses the Homebrew binary, with a legacy installation fallback.
Configure private settings separately; never commit profiles/Cookies.
HELP
            return
            ;;
        update)
            local selected
            local -a failed=()
            if ! selected="$(jq -r '.skills | to_entries | map(select(.value.sourceType == "github") | .key) | join(" ")' "$DOTFILES_DIR/conf/skills/.skill-lock.json")"; then
                failed+=(skills)
            elif [[ -n "$selected" ]]; then
                local -a names
                read -r -a names <<<"$selected"
                skills update --global "${names[@]}" || failed+=(skills)
            else
                printf 'No recorded GitHub skills to update.\n'
            fi
            local brew
            if brew="$(homebrew_bin)"; then
                homebrew_mcp_install "$brew" update || failed+=(mcp)
            else
                failed+=(mcp)
            fi
            if ((${#failed[@]})); then
                printf 'Failed to update: %s\n' "${failed[*]}" >&2
                return 1
            fi
            return
            ;;
        install) ;;
        *) return 2 ;;
    esac
    local -a failed=()
    local brew
    if brew="$(homebrew_bin)"; then
        homebrew_mcp_install "$brew" install || failed+=(mcp)
    else
        failed+=(mcp)
    fi
    _install_openui_tui || failed+=(openui)
    _install_opencode_skills || failed+=(skills)
    command -v geckodriver >/dev/null || { echo 'geckodriver missing from PATH; install the Homebrew formula.' >&2; failed+=(geckodriver); }
    command -v github-mcp-server >/dev/null || { echo 'github-mcp-server missing from PATH; install the Homebrew formula.' >&2; failed+=(github-mcp-server); }

    if ((${#failed[@]})); then
        printf 'Failed to install: %s\n' "${failed[*]}" >&2
        return 1
    fi
)
