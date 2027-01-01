class FirefoxMcp < Formula
  desc "Model Context Protocol server for Firefox"
  homepage "https://github.com/mozilla/firefox-mcp"
  url "https://registry.npmjs.org/@mozilla/firefox-mcp/-/firefox-mcp-0.11.2.tgz"
  version "0.11.2"
  sha256 "1610f70325ab5c05fa3defc200ecacefdcbec5935274750f94fc382e4a02555c"
  license any_of: ["MIT", "Apache-2.0"]

  bottle do
    # MCP source: a9c03d7cf9df9f03fdf32d1dbd11f11d6038cada9e66be9dd4e4a6873be1a708
    root_url "https://github.com/UniqueDing/dotfiles/releases/download/mcp-bottles-53077813446-1"
    sha256 cellar: :any_skip_relocation, arm64_tahoe: "83da338c48c56a254fcc8029bf74c5fd49043e621b4d99ad065ae3b25eec0a13"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "9b5ec1350805d8b60679107280cda3ff9f6f86e3f2f7f655aa42ebc45ae4595e"
  end

  depends_on "node@24"

  def install
    node = Formula["node@24"].opt_bin
    ENV.prepend_path "PATH", node
    system node/"npm", "install", "--global", "--prefix", libexec,
           "--install-links", "--registry=https://registry.npmjs.org", buildpath
    (bin/"firefox-mcp").write_env_script libexec/"bin/firefox-mcp", PATH: "#{node}:$PATH"
  end
end
