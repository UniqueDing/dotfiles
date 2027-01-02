# Dotfiles for Linux and macOS

Homebrew installs packages. Bash links configurations directly to this checkout.
Nix is optional for project `shell.nix` files; the historical Home Manager and
nix-darwin definitions in `archive/home-manager/` are not used by the installer.
The former WinGet, MSYS2, Windows Terminal, font and config deployment helpers
are kept under `archive/windows/`, outside the active installer.

```bash
bash build.sh dotfiles --dry-run     # preview shared links
bash build.sh services install --dry-run
bash build.sh brew                  # install without upgrading existing packages
bash build.sh dotfiles              # create shared links
bash build.sh conf                  # initialize shell/editor plugins
bash build.sh opencode install      # MCP formulae, OpenUI and skills
```

`package/Brewfile` loads the `Brewfile` in each functional module:

| Module | Contents |
| --- | --- |
| `shell` | Shells, prompt, terminal multiplexers and monitoring |
| `editor` | Neovim, plugin initialization and Linux VSCodium |
| `opencode` | OpenCode, MCP dependencies, installer and CodeGraph launcher |
| `dev` | Toolchains, language servers and Android SDK setup |
| `files` | Yazi, search, file previews and archive tools |
| `tools` | Git, networking, sync and miscellaneous CLI tools |
| `desktop` | Desktop apps, fonts and Bing wallpaper |

The development bundle includes Android command-line tools (`sdkmanager`).
Run `bash build.sh sdk` separately to review the licenses and initialize the
Android 36 SDK for Flutter. It uses `ANDROID_HOME`, then `ANDROID_SDK_ROOT`,
then a writable `/opt/android-sdk`, otherwise the platform's user SDK directory.
Neovim uses Brew's SQL language server and, on Linux, `systemd-lsp`. Mason
installs LemMinX for XML and `nil` for Nix.

Homebrew manages six Nerd Font families on Linux and macOS. Use
`bash build.sh fonts deepin` (or `arch` / `macos`) to install just the fonts.
The installer skips families with unmanaged files. Move those files to a
backup outside the font directory before retrying to switch them to Brew.
`bash build.sh fonts termux` downloads the upstream archives without Homebrew.

Optional `modules/*/links` files contain `source destination [profile]`.
Sources are relative to the checkout, destinations to home; `.config/`
respects `XDG_CONFIG_HOME`. `build.sh conf` runs the module `init.sh` scripts.
The linker keeps existing files and unrelated links. It can replace the old
Home Manager link for the same destination. Remove obsolete links manually.

`bash build.sh pkg deepin` and `bash build.sh pkg arch` install packages only
through Homebrew and link the Linux configuration. They do not add distribution
repositories, upgrade the OS, remove existing software or start Docker.
Both install Docker CLI, Engine and Compose via Brew. On a fresh machine,
`bash build.sh services enable docker` explicitly starts the root service at
boot via `sudo --preserve-env=HOME brew services start docker-engine`.
Only do this if you trust the Brew prefix owner with root access. Keep an
existing system daemon instead if that is not appropriate. The command refuses
to replace another active or enabled Docker service or socket, and does not
grant Docker group membership or migrate container data.

Arch and Deepin also install QEMU, libvirt and virt-manager. Provisioning does
not start a second system daemon, change `/dev/kvm` permissions or create a
host network bridge. Use `virt-manager --connect qemu:///session` for personal
VMs with user-mode networking. Existing `qemu:///system` guests are separate.

Both x86_64 targets use `Formula/racket-linux.rb` for Racket and DrRacket.
Run `bash scripts/linux-check.sh deepin` (or `arch`) for a read-only check of
external apps, input methods and desktop libraries. Warnings do not trigger
installation. Missing build tools or runtime libraries can still prevent installation
or startup. The check ignores Nix profile paths. Arch Steam is check-only.

### Fcitx 5 and Rime

The x86_64 Arch and Deepin profiles install `Formula/fcitx5.rb` (XIM, Wayland,
Rime with Homebrew librime's Lua plugin, and public Pinyin/stroke data).
CI builds bottles for the standard Linux Cellar. A private prefix such as
`~/.brew` builds from source because the input-method modules embed paths.
`bash build.sh pkg arch` or `bash build.sh pkg deepin` also runs
`bash modules/desktop/rime.sh`. Run that command separately after a Brew-only
install to deploy the seven personal schemas. Existing profiles, dictionaries
and legacy directory links are preserved; no learned data enters the bottle.

The installer does not start another input method or change session variables.
Choose Fcitx 5 in your desktop settings and add Rime if your existing profile
lacks it. Keep toolkit-matched GTK and Qt input modules; the optional Qt settings
GUI, Mozc and Chinese Addons are not part of this formula.

For Linux apps built against Homebrew's toolkits, `Formula/fcitx5-gtk.rb`
(GTK 3/4) and `Formula/fcitx5-qt.rb` (Qt 5/6) are optional. CI checks their
signed releases independently and builds Linux x86_64 bottles in the same
update PR as Fcitx 5. The desktop profiles do not install them by default.
Use the following settings **only for the matching application**, not in
your shell profile. System and bundled toolkits can have incompatible GLib,
Qt or C++ runtimes.

```sh
# GTK 3: rebuild this private module list after upgrading the plugin.
gtk_prefix="$(brew --prefix fcitx5-gtk)"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/fcitx5-gtk3"
mkdir -p "$cache"
"$(brew --prefix gtk+3)/bin/gtk-query-immodules-3.0" \
  "$gtk_prefix"/lib/gtk-3.0/*/immodules/im-fcitx5.so > "$cache/immodules.cache"
GTK_IM_MODULE=fcitx5 GTK_IM_MODULE_FILE="$cache/immodules.cache" my-gtk3-app

# GTK 4
GTK_IM_MODULE=fcitx5 GTK_PATH="$gtk_prefix/lib/gtk-4.0" my-gtk4-app

# Qt 6: replace qt6 with qt5 for a Qt 5 application.
QT_IM_MODULE=fcitx5 QT_PLUGIN_PATH="$(brew --prefix fcitx5-qt)/lib/qt6/plugins${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}" my-qt6-app
```

On x86_64 Deepin, `awesun-linux` stages Oray's official DEB without starting
remote access. `bash build.sh services enable sunlogin` verifies the DEB and
uses APT with sudo to install it. Oray's installer owns `runawesun.service`
and enables remote access at boot. Existing unmanaged installations are not
adopted. After opt-in, `bash build.sh update` applies newer DEBs only for an
active, enabled service; the vendor installer may interrupt remote sessions.
Removing the cask does not uninstall the system package. macOS uses Homebrew's
`awesun` cask and Oray's native installer.

Both x86_64 targets install VSCodium and extract Tencent's WeChat DEB without
running system hooks or adding the Arch bubblewrap sandbox. Deepin also
extracts Chrome Stable from Google's DEB. Chrome needs
user namespaces for its sandbox. Apply browser update PRs promptly: this Cask
does not configure Google's system updater. Tencent replaces the same download
URL; checksum mismatches must be resolved by reviewing an updated pin.
Both x86_64 targets use dated community VLC AppImages from `ivan-hc/VLC-appimage`.
Both track Jellyfin Desktop's AppImage channel, including preview
builds. The cask extracts the image to avoid the upstream launcher's QtWebEngine
sandbox override. Arch x86_64 also installs Sunshine without enabling a service
or changing capture and input permissions.

On both x86_64 Linux targets, Douyin comes from Hokeshi's unofficial Linux
build and OBS Studio from pkgforge-dev's community AppImage. Blender uses
the upstream Linux archive. Epic Games Launcher uses Epic's Linux preview
and needs GTK 3 and WebKitGTK 4.1. No Jellyfin server is installed.

Declare each desktop app once in its module's `Brewfile`. `app "wechat"` selects
the upstream macOS cask and `Casks/wechat-linux.rb` on x86_64 Arch and Deepin.
Use `linux: "open-orpheus"` for a different local name, `linux: :brew` for an
upstream x86_64 Linux cask, or `linux: :universal` for all Linux architectures.
Restrict targets with `only: :macos`, `only: :linux` or `only: %i[macos arch]`.
`bash build.sh brew` installs local files after the regular bundle. Other Linux
architectures skip local files without falling back to distribution packages.

`app "qq", macos: :local` selects `Casks/qq-macos.rb` instead of the disabled
upstream `qq` cask. QQ beta links are discovered via the QQ/TIM Update Log;
the DMG must come from Tencent's CDN. The cask checks the SHA-256 digest,
bundle identifier and Tencent signing team before installing. An existing
`QQ.app` is not replaced. To migrate from Homebrew's `qq`, quit QQ, back up
your data, uninstall the old cask without `--zap`, then run `bash build.sh brew`.

The **Update Homebrew casks and formulae** workflow checks `Casks/` and the
local formulae (MCP tools, Fcitx 5, Clash Party, Racket and Kanata Controller) daily
and on manual dispatch. A failed source check blocks the update PR.
It opens or refreshes one PR and merges only after installation tests pass. Enable
**Allow GitHub Actions to create and approve pull requests** in the repository's
Actions settings. CI uses a temporary tap for release checks and installation.
On macOS, local installs stage only the selected files in a temporary tap;
the installer removes it and its isolated trust settings on exit. Use
**Run workflow → check_only** to check versions without downloading installers
or opening a PR. Review the PR and any source warnings;
after merging, pull the changes and run `bash build.sh update`. This updates
the managed Brew packages, including MCP servers. The Sunlogin exception is
described above.

`bash build.sh brew` installs Basic Memory, CodeGraph and Firefox MCP plus
Computer Use and Boxes on Linux or Peekaboo on macOS. GitHub MCP and
geckodriver use the upstream Brew packages. `bash build.sh opencode update`
refreshes skills and the local MCP formulae only. Launchers prefer Brew over
existing npm/uv installations, which are not removed. Boxes uses the official
`boxes-mcp` npm package; version 2.1.0 includes the former local fixes.

**Build Homebrew bottles** runs before opening the update PR. CI creates
a temporary tap, builds on Linux x86_64 and macOS 26 Apple Silicon, reinstalls
each bottle and checks its CLI or loads its input modules. CI includes the checksums in the same PR as
the source updates and publishes the archives to GitHub Releases. Pull the
merged changes and run `bash build.sh update` to use them. No permanent tap is required.
Homebrew may build from source for an incompatible prefix or platform.
For manual formula changes, remove the old `bottle do` block and update the
version or revision. Use **Run workflow → force** to rebuild unchanged sources.

### User services

Each `modules/*/autostart` row lists an ID, Linux Brew executable and macOS
bundle ID, separated by tabs. `bash build.sh services install --dry-run` previews
the next-login entries in XDG autostart or `~/Library/LaunchAgents`. These apps
start once, not after a manual quit. The installer skips unrelated files and
removes only its own entries when a row is removed. Disable the app's built-in
login item before switching to the managed one to avoid duplicate launches.

Review `services/launch.sh` and prepare private environment files before
deployment. `bash build.sh services install` writes systemd user units or
launchd plists for the next login; it does not restart current jobs. The
existing OpenCode and Caddy settings listen on all interfaces. Only deploy
these services on a trusted network. For example:

```bash
bash build.sh services install
bash build.sh services start syncthing
bash build.sh services status syncthing
```

Syncthing and Caddy use `brew services` on Linux and macOS. Install the Brew bundle
first. When migrating, stop the old service (`systemctl --user stop syncthing.service`
on Linux, or `launchctl bootout gui/$(id -u)/syncthing` for the old macOS agent)
before the commands above. `services install` retires managed legacy definitions
without stopping a running instance. The first explicit `start syncthing`
starts it now and enables future login launches. Glances remains manual.

For Caddy, plan the handoff separately: verify the shared site's existing
listener, then stop the legacy `ai-docs-caddy` job only when ready to switch.
`bash build.sh services start ai-docs-caddy` links the managed Caddyfile to
`$(brew --prefix)/etc/Caddyfile` and starts `brew services start caddy` as
the current user. It refuses to replace an unrelated Brew configuration.
The Brew service uses its own log and data paths and does not inherit the old
systemd unit's `NoNewPrivileges`, `UMask` or `ExecReload` directives.

`bash build.sh all [light|app]` combines Brew installation, links, service
installation and plugin initialization. It does not install private settings,
the separate OpenUI checkout or OpenCode skills.
Keep your existing environment available until you verify the replacement.

## list

* deepin
* archlinux 
* hyprland
* eww
* sway
* rime
* zsh
* zinit
* nvim
* ~~ranger~~
* tmux
* yazi
* ~~lf~~
* foot
* ~~kitty~~
* ~~alacritty~~
* ~~dwm~~
* ~~st~~
* ~~fish~~
* ~~coc.nvim~~

## manual

> [manual](doc/manaul.md)

## Bing daily wallpaper (Deepin 25 / macOS)

`modules/desktop/bing-wallpaper.py` uses only the Python 3 standard library. It runs once
and exits, with no window or tray icon. Defaults: US market (`en-US`), UHD,
and eight cached images. Each image has a JSON sidecar with English (`text.en-US`)
and Chinese (`text.zh-CN`) titles, descriptions, copyrights, and source links.
Captions are matched to the same image across the two eight-day feeds. Missing
official captions are `null`; no machine translation is used. Bing can override
the requested market based on location; the script does not relabel those captions.

```bash
bing-wallpaper --dry-run       # Preview without writing or applying
bing-wallpaper --download-only # Download image and metadata only
bing-wallpaper                 # Apply to the current desktop's displays
bing-wallpaper --info          # Read last applied image metadata offline
bing-wallpaper --force         # Reapply the cached image
```

Options: `--market en-US`, `--keep 8`, `--cache-dir PATH`.
Cache: `${XDG_CACHE_HOME:-~/.cache}/bing-wallpaper` on Linux;
`~/Library/Caches/bing-wallpaper` on macOS. Updates skip unchanged images.
Failed applications leave the previous success record intact and retry next run.
Multi-display updates are not atomic. Disable existing wallpaper rotation manually.
macOS may request System Events automation permission; not all Spaces are guaranteed.

`bash build.sh dotfiles` links `bing-wallpaper` under `~/.local/bin`. The
Linux `light` service installation enables the hourly timer (`zh-CN`).
Use `DOTFILES_PROFILE=app bash build.sh services install` to omit the timer.
On macOS automatic updates are off unless explicitly started.

Linux uses a systemd user timer (one minute after user-manager startup, then hourly).
macOS uses launchd (at load, then hourly). Both require a logged-in desktop session.
Linux logs: `journalctl --user -u bing-wallpaper.service`.
macOS logs: `~/.local/state/bing-wallpaper/{stdout,stderr}.log` (under XDG stateHome).
