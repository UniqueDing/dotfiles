cask "open-orpheus-linux" do
  version "0.22.4"
  sha256 "7d3e25f8d3ed4fe0f0f2843aa31deb05753ec0f345fc9f499000a242e333568c"

  filename = "open-orpheus-#{version}-x86_64.AppImage"
  url "https://github.com/YUCLing/open-orpheus/releases/download/v#{version}/#{filename}"
  name "Open Orpheus"
  desc "Open-source browser host for NetEase Cloud Music"
  homepage "https://github.com/YUCLing/open-orpheus"

  livecheck do
    url :url
    regex(/\Av(\d+(?:\.\d+)+)\z/i)
    strategy :github_latest
  end

  depends_on :linux
  depends_on arch: :intel

  app_image filename, target: "OpenOrpheus.AppImage"
  binary "#{self.cask.config.appimagedir}/OpenOrpheus.AppImage", target: "open-orpheus"
end
