cask "google-chrome-linux" do
  version "159.0.8154.112-1"
  sha256 "41145cd1d7b45a1e6138cb5dd57af3ceadd500693c011638c9befc8be8cede84"

  filename = "google-chrome-stable_#{version}_amd64.deb"
  url "https://dl.google.com/linux/chrome/deb/pool/main/g/google-chrome-stable/#{filename}"
  name "Google Chrome"
  desc "Google Chrome stable for Linux"
  homepage "https://www.google.com/chrome/"

  depends_on :linux
  depends_on arch: :intel
  depends_on formula: "binutils"
  container type: :naked

  desktop_dir = Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path/"applications"
  stage = staged_path
  preflight_steps do
    # Extract only the application; do not run package hooks or install a setuid helper.
    run "#{HOMEBREW_PREFIX}/opt/binutils/bin/ar", args: ["x", stage/filename, "data.tar.xz"], chdir: stage
    run "/usr/bin/tar", args: [
      "-xJf", stage/"data.tar.xz", "-C", stage, "--exclude=chrome-sandbox",
      "--exclude=cron", "./opt/google/chrome",
    ]
    remove [stage/filename, stage/"data.tar.xz"]
    chrome = stage/"opt/google/chrome"
    executable = (chrome/"google-chrome").to_s.gsub("%", "%%").gsub(/["\\`$]/) { |char| "\\#{char}" }
    write_file stage/"google-chrome-linux.desktop", <<~EOS
      [Desktop Entry]
      Type=Application
      Name=Google Chrome
      Exec="#{executable}" %U
      Icon=#{chrome}/product_logo_128.png
      Categories=Network;WebBrowser;
      StartupWMClass=Google-chrome
    EOS
  end

  binary "opt/google/chrome/google-chrome", target: "google-chrome"
  artifact "google-chrome-linux.desktop", target: "#{desktop_dir}/google-chrome-linux.desktop"
end
