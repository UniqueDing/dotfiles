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

  stage = staged_path
  preflight_steps do
    run "#{HOMEBREW_PREFIX}/opt/binutils/bin/ar", args: ["x", stage/filename, "data.tar.xz"], chdir: stage
    run "/usr/bin/tar", args: [
      "-xJf", stage/"data.tar.xz", "-C", stage,
      "./opt/apps/com.xunlei.download/files",
      "./opt/apps/com.xunlei.download/entries/icons/hicolor/256x256/apps/com.xunlei.download.png",
    ]
    remove [stage/filename, stage/"data.tar.xz"]

    wrapper = stage/"xunlei"
    write_file wrapper, <<~EOS
      #!/usr/bin/env bash
      set -e
      root="$(dirname -- "$(readlink -f -- "$0")")"
      cd -- "$root/opt/apps/com.xunlei.download/files"
      export LD_LIBRARY_PATH="$PWD${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
      exec ./thunder -start "$@"
    EOS
    set_permissions wrapper, "0755", recursive: false

    exec_path = wrapper.to_s.gsub(/["\\`$]/) { |char| "\\#{char}" }
    icon = stage/"opt/apps/com.xunlei.download/entries/icons/hicolor/256x256/apps/com.xunlei.download.png"
    write_file stage/"xunlei-linux.desktop", <<~EOS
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
