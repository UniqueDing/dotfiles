class FirefoxMcp < Formula
  desc "Model Context Protocol server for Firefox"
  homepage "https://github.com/mozilla/firefox-mcp"
  url "https://registry.npmjs.org/@mozilla/firefox-mcp/-/firefox-mcp-0.11.2.tgz"
  version "0.11.2"
  sha256 "1610f70325ab5c05fa3defc200ecacefdcbec5935274750f94fc382e4a02555c"
  license any_of: ["MIT", "Apache-2.0"]

  bottle do
    # MCP source: a9c03d7cf9df9f03fdf32d1dbd11f11d6038cada9e66be9dd4e4a6873be1a708
    root_url "https://github.com/UniqueDing/dotfiles/releases/download/mcp-bottles-53070616999-1"
    sha256 cellar: :any_skip_relocation, arm64_tahoe: "64bb76fd50c291881867167c0917dbac7501c632bf6db2a245f4284dfc1d8916"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "0d61ac6a03e2d8ebbb8e906716f4b3de9c1368a5eba0f1a9b75099ee03ba8712"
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
