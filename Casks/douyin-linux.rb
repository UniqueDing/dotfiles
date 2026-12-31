cask "douyin-linux" do
  version "8.7.1"
  sha256 "6c574628f3df4cbc71f6d361136d289f0c564cd6bacafa6b280210b4ec2a865e"

  filename = "com.douyin.otohime_#{version}_amd64.deb"
  url "https://github.com/kota-rina3/hokeshi/releases/download/douyin#{version}/#{filename}"
  name "抖音"
  desc "Third-party Douyin client for Linux"
  homepage "https://github.com/kota-rina3/hokeshi"

  livecheck do
    url "https://api.github.com/repos/kota-rina3/hokeshi/releases?per_page=100"
    regex(/\Adouyin(\d+(?:\.\d+)+)\z/)
    strategy :json do |json, regex|
      json.filter_map do |release|
        next if release["draft"] || release["prerelease"]

        match = release["tag_name"]&.match(regex)
        next unless match
        next unless release["assets"].any? { |asset| asset["name"] == "com.douyin.otohime_#{match[1]}_amd64.deb" }

        match[1]
      end
    end
  end

  depends_on :linux
  depends_on arch: :intel
  depends_on formula: "binutils"
  container type: :naked

  preflight do
    desktop = Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path/"applications/douyin-linux.desktop"
    raise "Desktop entry already exists: #{desktop}" if desktop.exist? || desktop.symlink?

    system_command "#{HOMEBREW_PREFIX}/opt/binutils/bin/ar", args: ["x", staged_path/filename, "data.tar.xz"], chdir: staged_path
    system_command "/usr/bin/tar", args: [
      "-xJf", staged_path/"data.tar.xz", "-C", staged_path,
      "./opt/apps/com.douyin.otohime/files",
      "./opt/apps/com.douyin.otohime/entries/icons/hicolor/256x256/apps/douyin.png",
    ]
    FileUtils.rm [staged_path/filename, staged_path/"data.tar.xz"]

    executable = staged_path/"opt/apps/com.douyin.otohime/files/douyin"
    exec_path = executable.to_s.gsub(/["\\`$]/) { |char| "\\#{char}" }
    icon = staged_path/"opt/apps/com.douyin.otohime/entries/icons/hicolor/256x256/apps/douyin.png"
    (staged_path/"douyin-linux.desktop").write <<~EOS
      [Desktop Entry]
      Type=Application
      Name=抖音
      Exec="#{exec_path}" %U
      Icon=#{icon}
      Terminal=false
      Categories=AudioVideo;Video;
      StartupWMClass=抖音
    EOS
  end

  binary "opt/apps/com.douyin.otohime/files/douyin", target: "douyin"
  artifact "douyin-linux.desktop",
           target: "#{Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path}/applications/douyin-linux.desktop"
end
