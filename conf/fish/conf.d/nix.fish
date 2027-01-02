for brew_bin in "$HOME/.brew/bin/brew" /home/linuxbrew/.linuxbrew/bin/brew /opt/homebrew/bin/brew /usr/local/bin/brew
    if test -x "$brew_bin"
        "$brew_bin" shellenv fish | source
        break
    end
end
set -e brew_bin

if not contains -- "$HOME/.local/bin" $PATH
    set -gx PATH $PATH "$HOME/.local/bin"
end

# Keep nix-shell available for shell.nix without exposing the Nix profile on PATH.
if not command -sq nix-shell
    for nix_shell in "$HOME/.nix-profile/bin/nix-shell" /nix/var/nix/profiles/default/bin/nix-shell
        if test -x "$nix_shell"
            function nix-shell --inherit-variable nix_shell
                command "$nix_shell" $argv
            end
            break
        end
    end
    set -e nix_shell
end
