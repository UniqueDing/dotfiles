cask "telegram-linux" do
  version "7.6.0"
  sha256 "87530c37e04a4957a3483f50c4ab35f44926a69ff46c14a4c9491ac06990c205"

  url "https://github.com/telegramdesktop/tdesktop/releases/download/v#{version}/td-setup-linux-x64-#{version}.tar.xz"
  name "Telegram Desktop"
  homepage "https://desktop.telegram.org/"

  livecheck do
    url :url
    regex(/\Av(\d+(?:\.\d+)+)\z/i)
    strategy :github_latest
  end

  depends_on :linux
  depends_on arch: :x86_64

  binary "Telegram/Telegram", target: "telegram-desktop"
end
