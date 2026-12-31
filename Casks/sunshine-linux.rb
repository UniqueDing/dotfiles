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

  stage = staged_path
  image = stage/filename
  preflight_steps do
    set_permissions image, "0755", recursive: false
    run image, args: ["--appimage-extract"], chdir: stage, writable_paths: [stage]
    remove image
  end

  binary "squashfs-root/AppRun", target: "sunshine"
end
