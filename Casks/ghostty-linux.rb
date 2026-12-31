cask "ghostty-linux" do
  version "1.4.0"
  sha256 "50ad4f8b54a01e7d41426e7d12ffae9c88aa1c516ac140755e2bca596e1d2ae6"

  filename = "Ghostty-#{version}-x86_64.AppImage"
  url "https://github.com/pkgforge-dev/ghostty-appimage/releases/download/v#{version}/#{filename}"
  name "Ghostty"
  desc "Community AppImage of the Ghostty terminal emulator"
  homepage "https://github.com/pkgforge-dev/ghostty-appimage"

  livecheck do
    url :url
    regex(/\Av(\d+(?:\.\d+)+)\z/i)
    strategy :github_latest
  end

  depends_on :linux
  depends_on arch: :intel

  app_image filename, target: "Ghostty.AppImage"
  binary "#{self.cask.config.appimagedir}/Ghostty.AppImage", target: "ghostty"
end
