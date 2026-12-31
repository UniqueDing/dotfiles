cask "wemeet-linux" do
  version "3.26.10.401"
  sha256 "70f37b029209c0ef91be9813eebf6650c6cb9a00f7c718490158773e2fe6acaf"

  filename = "TencentMeeting_0300000000_#{version}_x86_64_default.publish.deb"
  url "https://updatecdn.meeting.qq.com/cos/72e0e0023e1d1e6d4123fba28821aea1/#{filename}"
  name "腾讯会议"
  desc "Tencent Meeting client for Linux"
  homepage "https://meeting.tencent.com/"

  depends_on :linux
  depends_on arch: :intel
  depends_on formula: "binutils"
  container type: :naked

  preflight do
    desktop = Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path/"applications/wemeet-linux.desktop"
    raise "Desktop entry already exists: #{desktop}" if desktop.exist? || desktop.symlink?

    system_command "#{HOMEBREW_PREFIX}/opt/binutils/bin/ar", args: ["x", staged_path/filename, "data.tar.xz"], chdir: staged_path
    system_command "/usr/bin/tar", args: [
      "-xJf", staged_path/"data.tar.xz", "-C", staged_path,
      "./opt/wemeet",
    ]
    FileUtils.rm [staged_path/filename, staged_path/"data.tar.xz"]

    executable = staged_path/"opt/wemeet/wemeetapp.sh"
    exec_path = executable.to_s.gsub(/["\\`$]/) { |char| "\\#{char}" }
    icon = staged_path/"opt/wemeet/wemeet.svg"
    (staged_path/"wemeet-linux.desktop").write <<~EOS
      [Desktop Entry]
      Type=Application
      Name=腾讯会议
      Exec="#{exec_path}" %u
      Icon=#{icon}
      Terminal=false
      Categories=AudioVideo;
      MimeType=x-scheme-handler/wemeet;
    EOS
  end

  binary "opt/wemeet/wemeetapp.sh", target: "wemeet"
  artifact "wemeet-linux.desktop",
           target: "#{Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path}/applications/wemeet-linux.desktop"
end
