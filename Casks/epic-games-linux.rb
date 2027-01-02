cask "epic-games-linux" do
  version "0.139.0"
  sha256 "f69906bb4bbad3301e877dbc159e3f0b07d5d12bc5791573b4d997c7da81c973"

  url "https://content-download-egs.distro.on.epicgames.com/Builds/EGLv2/0.139.0%2Bg4a988bb/Linux/EpicGamesLauncher-x86_64.deb"
  name "Epic Games Launcher"
  desc "Epic Games Store client for Linux"
  homepage "https://store.epicgames.com/"

  depends_on :linux
  depends_on arch: :intel
  depends_on formula: "binutils"
  container type: :naked

  stage = staged_path
  preflight_steps do
    run "#{HOMEBREW_PREFIX}/opt/binutils/bin/ar",
        args: ["x", "EpicGamesLauncher-x86_64.deb", "data.tar.xz"], chdir: ".", writable_paths: ["."]
    run "/usr/bin/tar", args: [
      "-xJf", "data.tar.xz", "-C", ".",
      "./usr/bin/EpicGamesLauncher", "./usr/lib/epic-games-launcher",
      "./usr/share/icons/hicolor/256x256/apps/EpicGamesLauncher.png",
    ], chdir: ".", writable_paths: ["."]
    remove ["EpicGamesLauncher-x86_64.deb", "data.tar.xz"]

    executable = stage/"usr/bin/EpicGamesLauncher"
    exec_path = executable.to_s.gsub(/["\\`$]/) { |char| "\\#{char}" }
    icon = stage/"usr/share/icons/hicolor/256x256/apps/EpicGamesLauncher.png"
    write_file "epic-games-linux.desktop", <<~EOS
      [Desktop Entry]
      Type=Application
      Name=Epic Games Launcher
      Exec="#{exec_path}" %u
      Icon=#{icon}
      Terminal=false
      Categories=Game;
      StartupWMClass=EpicGamesLauncher
      MimeType=x-scheme-handler/com.epicgames.launcher;
    EOS
  end

  binary "usr/bin/EpicGamesLauncher", target: "epic-games-launcher"
  artifact "epic-games-linux.desktop",
           target: "#{Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path}/applications/epic-games-linux.desktop"

  caveats "Requires the system GTK 3 and WebKitGTK 4.1 runtime libraries."
end
