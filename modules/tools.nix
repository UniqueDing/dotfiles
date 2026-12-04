{ config, lib, pkgs, confPath, ... }:

let
  aiDocsRoot = "${config.home.homeDirectory}/ai-docs";
  aiDocsConfig = "${config.xdg.configHome}/caddy/Caddyfile";
  aiDocsLogs = "${config.home.homeDirectory}/.local/state/ai-docs/logs";
  caddyRunArgs = [
    "${pkgs.caddy}/bin/caddy"
    "run"
    "--config"
    aiDocsConfig
    "--adapter"
    "caddyfile"
  ];
in
{
  home.packages = with pkgs; [
    # psmisc # Linux-only utility.
    atool
    bc
    bitwarden-cli
    gh
    dos2unix
    tree
    vivid
    bat
    diff-so-fancy
    delta
    httpie
    htop
    glances
    syncthing
    git
    lazygit
    lazydocker
    lazysql
    # lsb-release # Linux Standard Base metadata.
    zoxide
    tealdeer
    fzf
    gdu
    duf
    neo-cowsay
    lolcat
    fastfetch
    asciiquarium
    cmatrix
    jq
    pciutils
    bottom
    less
    # diskonaut
    gping
    # termscp
    gitui
    todo-txt-cli
    proxychains-ng
    zip
    unzip
    nettools
    # try # Linux-only utility.
    pay-respects
    curl
    caddy
    wget
    # traceroute # Provided by the host system where available.
    netcat
  ];

  # The shared static document server is available in both Linux profiles and macOS.
  # Content stays mutable in the home directory, never copied into the Nix store.
  xdg.configFile."caddy/Caddyfile".text = ''
    {
      admin 127.0.0.1:18801
    }

    http://:18800 {
      bind 0.0.0.0
      root * "${aiDocsRoot}"
      header X-Content-Type-Options nosniff
      file_server {
        hide .git .env .env.*
      }
    }
  '';

  home.activation.aiDocsDirectories = lib.hm.dag.entryBetween
    [ "reloadSystemd" "setupLaunchAgents" ]
    [ "writeBoundary" ] ''
      run ${pkgs.coreutils}/bin/mkdir -p -m 700 -- \
        ${lib.escapeShellArg aiDocsRoot} \
        ${lib.escapeShellArg aiDocsLogs}
    '';

  systemd.user.services.ai-docs-caddy = lib.mkIf pkgs.stdenv.hostPlatform.isLinux {
    Unit.Description = "Caddy for AI-generated static documents";
    Service = {
      ExecStart = lib.escapeShellArgs caddyRunArgs;
      ExecReload = lib.escapeShellArgs [
        "${pkgs.caddy}/bin/caddy" "reload"
        "--config" aiDocsConfig "--adapter" "caddyfile"
      ];
      WorkingDirectory = aiDocsRoot;
      Environment = [ "XDG_DATA_HOME=${config.xdg.dataHome}" ];
      Restart = "on-failure";
      RestartSec = 3;
      NoNewPrivileges = true;
      UMask = "0077";
    };
    Install.WantedBy = [ "default.target" ];
  };

  launchd.agents.ai-docs-caddy = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    enable = true;
    config = {
      Label = "org.nix-community.home.ai-docs-caddy";
      ProgramArguments = caddyRunArgs;
      WorkingDirectory = aiDocsRoot;
      EnvironmentVariables.XDG_DATA_HOME = config.xdg.dataHome;
      RunAtLoad = true;
      KeepAlive.SuccessfulExit = false;
      ThrottleInterval = 3;
      StandardOutPath = "${aiDocsLogs}/stdout.log";
      StandardErrorPath = "${aiDocsLogs}/stderr.log";
    };
  };

  systemd.user.services.syncthing = lib.mkIf pkgs.stdenv.isLinux {
      Unit = {
          Description = "Syncthing - Open Source Continuous File Synchronization";
      };
      Install = {
          WantedBy = [ "default.target" ];
      };
      Service = {
        Type = "simple";
        ExecStart = "${pkgs.syncthing}/bin/syncthing";
        Restart = "always";
        RestartSec = "10";
      };
  };

  launchd.agents.syncthing = lib.mkIf pkgs.stdenv.isDarwin {
    enable = true;
    config = {
      Label = "syncthing";
      ProgramArguments = [ "${pkgs.syncthing}/bin/syncthing" ];
      RunAtLoad = true;
      KeepAlive = true;
    };
  };

  home.file.".gitconfig".source = config.lib.file.mkOutOfStoreSymlink "${confPath}/gitconfig";
  xdg.configFile.lazygit.source = config.lib.file.mkOutOfStoreSymlink "${confPath}/lazygit";
  xdg.configFile.bat.source = config.lib.file.mkOutOfStoreSymlink "${confPath}/bat";
  xdg.configFile.tealdeer.source = config.lib.file.mkOutOfStoreSymlink "${confPath}/tealdeer";
  xdg.configFile.eza.source = config.lib.file.mkOutOfStoreSymlink "${confPath}/eza";
  home.file.".proxychains/proxychains.conf".source = config.lib.file.mkOutOfStoreSymlink "${confPath}/proxychains/proxychains.conf";
}
