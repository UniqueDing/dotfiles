cask "thunderbird-linux" do
  version "162.0"
  sha256 "32a0905eab745f0e8487495cc9604a8e95548b500cca48b876c9815d1231da20"

  url "https://download-installer.cdn.mozilla.net/pub/thunderbird/releases/#{version}/linux-x86_64/zh-CN/thunderbird-#{version}.tar.xz"
  name "Thunderbird"
  homepage "https://www.thunderbird.net/"

  livecheck do
    url "https://product-details.mozilla.org/1.0/thunderbird_versions.json"
    strategy :json do |json|
      json["LATEST_THUNDERBIRD_VERSION"]
    end
  end

  depends_on :linux
  depends_on arch: :x86_64

  binary "thunderbird/thunderbird"
end
