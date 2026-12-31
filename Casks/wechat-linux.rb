cask "wechat-linux" do
  version "4.1.13.29"
  sha256 "d5b21c6e21186a58b2c2fd41712a4ef90f9452735931a6b8500e85c5b0913b0b"

  filename = "WeChatLinux_x86_64.deb"
  # Tencent replaces this unversioned URL; a new release will fail checksum
  # verification until its version and checksum are reviewed and updated.
  url "https://dldir1v6.qq.com/weixin/Universal/Linux/#{filename}"
  name "WeChat"
  desc "Tencent WeChat client for Linux"
  homepage "https://linux.weixin.qq.com/"

  depends_on :linux
  depends_on arch: :intel
  depends_on formula: "binutils"
  container type: :naked

  preflight do
    desktop = Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path/"applications/wechat-linux.desktop"
    raise "Desktop entry already exists: #{desktop}" if desktop.exist? || desktop.symlink?

    system_command "#{HOMEBREW_PREFIX}/opt/binutils/bin/ar", args: ["x", staged_path/filename, "data.tar.xz"], chdir: staged_path
    system_command "/usr/bin/tar", args: [
      "-xJf", staged_path/"data.tar.xz", "-C", staged_path,
      "./opt/wechat", "./usr/share/icons/hicolor/512x512/apps/wechat.png",
    ]
    FileUtils.rm [staged_path/filename, staged_path/"data.tar.xz"]

    executable = staged_path/"opt/wechat/wechat"
    exec_path = executable.to_s.gsub(/["\\`$]/) { |char| "\\#{char}" }
    icon = staged_path/"usr/share/icons/hicolor/512x512/apps/wechat.png"
    (staged_path/"wechat-linux.desktop").write <<~EOS
      [Desktop Entry]
      Type=Application
      Name=WeChat
      Name[zh_CN]=微信
      Exec="#{exec_path}" %U
      Icon=#{icon}
      Terminal=false
      Categories=Network;InstantMessaging;
      StartupWMClass=wechat
    EOS
  end

  binary "opt/wechat/wechat", target: "wechat"
  artifact "wechat-linux.desktop",
           target: "#{Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path}/applications/wechat-linux.desktop"
end
