cask "xunlei-linux" do
  version "1.0.0.5"
  sha256 "ef9e7cfe9d22c971dd7a53af350bdb16a039901a6bbfca0926fd7bf32b287978"

  filename = "com.xunlei.download_#{version}_amd64.deb"
  url "https://archive2.kylinos.cn/DEB/KYLIN_DEB/pool/all/#{filename}"
  name "迅雷"
  desc "Xunlei download client for Linux"
  homepage "https://www.xunlei.com/"

  depends_on :linux
  depends_on arch: :intel
  depends_on formula: "binutils"
  container type: :naked

  preflight do
    desktop = Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path/"applications/xunlei-linux.desktop"
    raise "Desktop entry already exists: #{desktop}" if desktop.exist? || desktop.symlink?

    system_command "#{HOMEBREW_PREFIX}/opt/binutils/bin/ar", args: ["x", staged_path/filename, "data.tar.xz"], chdir: staged_path
    system_command "/usr/bin/tar", args: [
      "-xJf", staged_path/"data.tar.xz", "-C", staged_path,
      "./opt/apps/com.xunlei.download/files",
      "./opt/apps/com.xunlei.download/entries/icons/hicolor/256x256/apps/com.xunlei.download.png",
    ]
    FileUtils.rm [staged_path/filename, staged_path/"data.tar.xz"]

    wrapper = staged_path/"xunlei"
    wrapper.write <<~EOS
      #!/usr/bin/env bash
      set -e
      root="$(dirname -- "$(readlink -f -- "$0")")"
      cd -- "$root/opt/apps/com.xunlei.download/files"
      export LD_LIBRARY_PATH="$PWD${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      exec ./thunder -start "$@"
    EOS
    wrapper.chmod 0755

    exec_path = wrapper.to_s.gsub(/["\\`$]/) { |char| "\\#{char}" }
    icon = staged_path/"opt/apps/com.xunlei.download/entries/icons/hicolor/256x256/apps/com.xunlei.download.png"
    (staged_path/"xunlei-linux.desktop").write <<~EOS
      [Desktop Entry]
      Type=Application
      Name=迅雷
      Exec="#{exec_path}" %U
      Icon=#{icon}
      Terminal=false
      Categories=Network;FileTransfer;
      MimeType=application/x-bittorrent;
      StartupWMClass=com.xunlei.download
    EOS
  end

  binary "xunlei"
  artifact "xunlei-linux.desktop",
           target: "#{Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path}/applications/xunlei-linux.desktop"
end
