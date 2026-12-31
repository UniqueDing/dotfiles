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

  preflight do
    desktop = Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path/"applications/epic-games-linux.desktop"
    raise "Desktop entry already exists: #{desktop}" if desktop.exist? || desktop.symlink?

    system_command "#{HOMEBREW_PREFIX}/opt/binutils/bin/ar",
                   args: ["x", staged_path/"EpicGamesLauncher-x86_64.deb", "data.tar.xz"], chdir: staged_path
    system_command "/usr/bin/tar", args: [
      "-xJf", staged_path/"data.tar.xz", "-C", staged_path,
      "./usr/bin/EpicGamesLauncher", "./usr/lib/epic-games-launcher",
      "./usr/share/icons/hicolor/256x256/apps/EpicGamesLauncher.png",
    ]
    FileUtils.rm [staged_path/"EpicGamesLauncher-x86_64.deb", staged_path/"data.tar.xz"]

    executable = staged_path/"usr/bin/EpicGamesLauncher"
    exec_path = executable.to_s.gsub(/["\\`$]/) { |char| "\\#{char}" }
    icon = staged_path/"usr/share/icons/hicolor/256x256/apps/EpicGamesLauncher.png"
    (staged_path/"epic-games-linux.desktop").write <<~EOS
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
