class FirefoxMcp < Formula
  desc "Model Context Protocol server for Firefox"
  homepage "https://github.com/mozilla/firefox-mcp"
  url "https://registry.npmjs.org/@mozilla/firefox-mcp/-/firefox-mcp-0.11.2.tgz"
  version "0.11.2"
  sha256 "1610f70325ab5c05fa3defc200ecacefdcbec5935274750f94fc382e4a02555c"
  license any_of: ["MIT", "Apache-2.0"]

  depends_on "node@24"

  def install
    node = Formula["node@24"].opt_bin
    ENV.prepend_path "PATH", node
    system node/"npm", "install", "--global", "--prefix", libexec,
           "--install-links", "--registry=https://registry.npmjs.org", buildpath
    (bin/"firefox-mcp").write_env_script libexec/"bin/firefox-mcp", PATH: "#{node}:$PATH"
  end
end
