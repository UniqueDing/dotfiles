cask "firefox-linux" do
  version "162.0.2"
  sha256 "3fec95e7341150ac9056c2e84952fef9aaaf1af0cce50cda441cb43704cbec46"

  url "https://download-installer.cdn.mozilla.net/pub/firefox/releases/#{version}/linux-x86_64/zh-CN/firefox-#{version}.tar.xz"
  name "Firefox"
  homepage "https://www.mozilla.org/firefox/"

  livecheck do
    url "https://product-details.mozilla.org/1.0/firefox_versions.json"
    strategy :json do |json|
      json["LATEST_FIREFOX_VERSION"]
    end
  end

  depends_on :linux
  depends_on arch: :x86_64

  binary "firefox/firefox"
end
