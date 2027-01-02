cask "bilibili-linux" do
  version "1.21.2-2"
  sha256 "451b9469e0dd21caee403f5f094525a82a43f5fecf67d6c831acd8a284267278"

  filename = "bilibili-#{version.split("-").first}-x86_64.AppImage"
  url "https://github.com/msojocs/bilibili-linux/releases/download/v#{version}/#{filename}"
  name "Bilibili Linux"
  desc "Community Linux build of the Bilibili desktop client"
  homepage "https://github.com/msojocs/bilibili-linux"

  livecheck do
    url :url
    regex(/\Av(\d+(?:\.\d+)+-\d+)\z/i)
    strategy :github_latest
  end

  depends_on :linux
  depends_on arch: :intel

  app_image filename, target: "Bilibili.AppImage"
end
