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
  preflight do
    desktop = desktop_dir/"google-chrome-linux.desktop"
    raise "Desktop entry already exists: #{desktop}" if desktop.exist? || desktop.symlink?

    # Extract only the application; do not run package hooks or install a setuid helper.
    system_command "#{HOMEBREW_PREFIX}/opt/binutils/bin/ar", args: ["x", staged_path/filename, "data.tar.xz"], chdir: staged_path
    system_command "/usr/bin/tar", args: [
      "-xJf", staged_path/"data.tar.xz", "-C", staged_path, "--exclude=chrome-sandbox",
      "--exclude=cron", "./opt/google/chrome",
    ]
    FileUtils.rm [staged_path/filename, staged_path/"data.tar.xz"]
    chrome = staged_path/"opt/google/chrome"
    executable = (chrome/"google-chrome").to_s.gsub("%", "%%").gsub(/["\\`$]/) { |char| "\\#{char}" }
    (staged_path/desktop.basename).write <<~EOS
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
