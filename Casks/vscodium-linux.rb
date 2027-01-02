cask "vscodium-linux" do
  version "1.143.17232"
  sha256 "ca1895aa040bd91a09c709d79eac7862d8c1aa0237fdc25b503deeb8bcd87efd"

  url "https://github.com/VSCodium/vscodium/releases/download/#{version}/VSCodium-linux-x64-#{version}.tar.gz"
  name "VSCodium"
  desc "Community-built binary of the VS Code editor"
  homepage "https://vscodium.com/"

  livecheck do
    url :url
    regex(/\A(\d+(?:\.\d+)+)\z/i)
    strategy :github_latest
  end

  depends_on :linux
  depends_on arch: :intel

  stage = staged_path
  exec_path = (stage/"codium").to_s.gsub("%", "%%").gsub(/["\\`$]/) { |char| "\\#{char}" }
  icon = stage/"resources/app/resources/linux/code.png"
  preflight_steps do
    write_file stage/"vscodium-linux.desktop", <<~EOS
      [Desktop Entry]
      Type=Application
      Name=VSCodium
      Exec="#{exec_path}" %F
      Icon=#{icon}
      Terminal=false
      Categories=Development;IDE;TextEditor;
      StartupWMClass=VSCodium
    EOS
  end

  binary "bin/codium", target: "codium"
  artifact "vscodium-linux.desktop",
           target: "#{Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path}/applications/vscodium-linux.desktop"
end
