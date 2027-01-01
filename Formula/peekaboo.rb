class Peekaboo < Formula
  desc "macOS automation and screen capture CLI"
  homepage "https://github.com/openclaw/Peekaboo"
  url "https://registry.npmjs.org/@steipete/peekaboo/-/peekaboo-4.11.1.tgz"
  version "4.11.1"
  sha256 "3b6b13196578fd65ea7d31c764ebd66ce0ecffada7b1cf05c8c0c294223cd3c3"
  license "MIT"

  bottle do
    # MCP source: fe9f8008af81b077a1e1c1f59f1053f1734f0dc7ea8af2e73e4b712876b5826b
    root_url "https://github.com/UniqueDing/dotfiles/releases/download/mcp-bottles-53077813446-1"
    sha256 cellar: :any_skip_relocation, arm64_tahoe: "27bf9c52ac7ebd9263f20cad7774b62008c125ce3c3f6b10fcf0557d73086b77"
  end

  depends_on :macos

  # The binary loads its accompanying Swift compatibility library in place.
  skip_clean "libexec"

  def install
    libexec.install "peekaboo", *Dir["libswiftCompatibility*.dylib"]
    bin.install_symlink libexec/"peekaboo"
  end
end
