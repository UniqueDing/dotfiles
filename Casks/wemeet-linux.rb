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

  stage = staged_path
  preflight_steps do
    run "#{HOMEBREW_PREFIX}/opt/binutils/bin/ar", args: ["x", stage/filename, "data.tar.xz"], chdir: stage
    run "/usr/bin/tar", args: [
      "-xJf", stage/"data.tar.xz", "-C", stage,
      "./opt/wemeet",
    ]
    remove [stage/filename, stage/"data.tar.xz"]

    executable = stage/"opt/wemeet/wemeetapp.sh"
    exec_path = executable.to_s.gsub(/["\\`$]/) { |char| "\\#{char}" }
    icon = stage/"opt/wemeet/wemeet.svg"
    write_file stage/"wemeet-linux.desktop", <<~EOS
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
