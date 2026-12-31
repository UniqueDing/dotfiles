cask "sunshine-linux" do
  version "2026.914.233613"
  sha256 "6f80297a853bcf8cda114ff131b5c0a8c9a4d96a2a9c3dee1f04c39c54206846"

  filename = "Sunshine_#{version}_x86_64.AppImage"
  url "https://github.com/SunshineStream/Sunshine/releases/download/v#{version}/#{filename}"
  name "Sunshine"
  desc "Self-hosted game stream host"
  homepage "https://app.lizardbyte.dev/Sunshine/"

  container type: :naked

  livecheck do
    url :url
    regex(/\Av(\d+(?:\.\d+)+)\z/i)
    strategy :github_latest
  end

  depends_on :linux
  depends_on arch: :intel

  preflight do
    image = staged_path/filename
    image.chmod 0755
    system_command image.to_s, args: ["--appimage-extract"], chdir: staged_path
    image.unlink
  end

  binary "squashfs-root/AppRun", target: "sunshine"
end
