cask "jellyfin-desktop-linux" do
  version "2.1.0-pre2"
  sha256 "a4b8a26e8b569c0623db1cada9c7899302a4844b26ebf8d6fd7bc645278e4bbf"

  url "https://github.com/jellyfin/jellyfin-desktop/releases/download/v#{version}/jellyfin-desktop-v#{version}-linux-appimage-x86_64.zip"
  name "Jellyfin Desktop"
  desc "Desktop client for Jellyfin"
  homepage "https://github.com/jellyfin/jellyfin-desktop"

  livecheck do
    url "https://api.github.com/repos/jellyfin/jellyfin-desktop/releases?per_page=100"
    regex(/\Av(\d+(?:\.\d+)+(?:-pre\d+)?)\z/i)
    strategy :json do |json, regex|
      json.filter_map do |release|
        next if release["draft"]

        match = release["tag_name"]&.match(regex)
        next unless match
        next unless release["assets"].any? { |asset| asset["name"] == "jellyfin-desktop-v#{match[1]}-linux-appimage-x86_64.zip" }

        match[1]
      end
    end
  end

  depends_on :linux
  depends_on arch: :intel

  desktop_dir = Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path/"applications"
  preflight do
    desktop = desktop_dir/"jellyfin-desktop-linux.desktop"
    raise "Desktop entry already exists: #{desktop}" if desktop.exist? || desktop.symlink?

    # Upstream AppRun disables QtWebEngine's sandbox. Use the extracted launcher
    # for both the command and desktop entry, without that override.
    image = staged_path/"JellyfinDesktop-x86_64.AppImage"
    image.chmod 0755
    system_command image.to_s, args: ["--appimage-extract"], chdir: staged_path
    image.unlink
    root = staged_path/"squashfs-root"
    launcher = root/"AppRun"
    script = launcher.read.sub(/^export QTWEBENGINE_DISABLE_SANDBOX=1$/, "unset QTWEBENGINE_DISABLE_SANDBOX")
    raise "Review Jellyfin sandbox settings" if script.match?(/QTWEBENGINE_DISABLE_SANDBOX=|--no-sandbox/)
    launcher.write script

    id = "org.jellyfin.JellyfinDesktop"
    exec_path = launcher.to_s.gsub("%", "%%").gsub(/["\\`$]/) { |char| "\\#{char}" }
    entry = (root/"#{id}.desktop").read
    entry.gsub!(/^Exec=jellyfin-desktop\b/) { "Exec=\"#{exec_path}\"" }
    entry.sub!(/^Icon=.*$/) { "Icon=#{root}/usr/share/icons/hicolor/scalable/apps/#{id}.svg" }
    (staged_path/desktop.basename).write entry
  end

  binary "squashfs-root/AppRun", target: "jellyfin-desktop"
  artifact "jellyfin-desktop-linux.desktop", target: "#{desktop_dir}/jellyfin-desktop-linux.desktop"
end
