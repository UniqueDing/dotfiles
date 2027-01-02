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

  stage = staged_path
  preflight_steps do
    run "#{HOMEBREW_PREFIX}/opt/binutils/bin/ar", args: ["x", filename, "data.tar.xz"], chdir: ".", writable_paths: ["."]
    run "/usr/bin/tar", args: [
      "-xJf", "data.tar.xz", "-C", ".",
      "./opt/apps/com.douyin.otohime/files",
      "./opt/apps/com.douyin.otohime/entries/icons/hicolor/256x256/apps/douyin.png",
    ], chdir: ".", writable_paths: ["."]
    remove [filename, "data.tar.xz"]

    executable = stage/"opt/apps/com.douyin.otohime/files/douyin"
    exec_path = executable.to_s.gsub(/["\\`$]/) { |char| "\\#{char}" }
    icon = stage/"opt/apps/com.douyin.otohime/entries/icons/hicolor/256x256/apps/douyin.png"
    write_file "douyin-linux.desktop", <<~EOS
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
