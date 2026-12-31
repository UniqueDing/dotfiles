cask "baidunetdisk-linux" do
  version "8.11.2"
  sha256 "6c0f438f98e46beb09efdef18ff735858a9955ac12ef354a410c4f894d0bbc3a"

  filename = "baidunetdisk_#{version}_amd64.deb"
  url "https://pkg-ant.baidu.com/issue/netdisk/LinuxGuanjia/#{version}/#{filename}"
  name "百度网盘"
  desc "Baidu Netdisk client for Linux"
  homepage "https://pan.baidu.com/"

  depends_on :linux
  depends_on arch: :intel
  depends_on formula: "binutils"
  container type: :naked

  preflight do
    desktop = Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path/"applications/baidunetdisk-linux.desktop"
    raise "Desktop entry already exists: #{desktop}" if desktop.exist? || desktop.symlink?

    system_command "#{HOMEBREW_PREFIX}/opt/binutils/bin/ar", args: ["x", staged_path/filename, "data.tar.bz2"], chdir: staged_path
    system_command "/usr/bin/tar", args: [
      "-xjf", staged_path/"data.tar.bz2", "-C", staged_path,
      "./opt/baidunetdisk",
    ]
    FileUtils.rm [staged_path/filename, staged_path/"data.tar.bz2"]

    executable = staged_path/"opt/baidunetdisk/baidunetdisk"
    exec_path = executable.to_s.gsub(/["\\`$]/) { |char| "\\#{char}" }
    icon = staged_path/"opt/baidunetdisk/baidunetdisk.svg"
    (staged_path/"baidunetdisk-linux.desktop").write <<~EOS
      [Desktop Entry]
      Type=Application
      Name=百度网盘
      Exec="#{exec_path}" %U
      Icon=#{icon}
      Terminal=false
      Categories=Network;FileTransfer;
      MimeType=x-scheme-handler/baiduyunguanjia;
      StartupWMClass=baidunetdisk
    EOS
  end

  binary "opt/baidunetdisk/baidunetdisk", target: "baidunetdisk"
  artifact "baidunetdisk-linux.desktop",
           target: "#{Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path}/applications/baidunetdisk-linux.desktop"
end
