class Peekaboo < Formula
  desc "macOS automation and screen capture CLI"
  homepage "https://github.com/openclaw/Peekaboo"
  url "https://registry.npmjs.org/@steipete/peekaboo/-/peekaboo-4.11.1.tgz"
  version "4.11.1"
  sha256 "3b6b13196578fd65ea7d31c764ebd66ce0ecffada7b1cf05c8c0c294223cd3c3"
  license "MIT"

  depends_on :macos

  # The binary loads its accompanying Swift compatibility library in place.
  skip_clean "libexec"

  def install
    libexec.install "peekaboo", *Dir["libswiftCompatibility*.dylib"]
    bin.install_symlink libexec/"peekaboo"
  end
end
