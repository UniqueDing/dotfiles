class BoxesMcp < Formula
  desc "Local MCP server for GNOME Boxes and libvirt"
  homepage "https://github.com/EF-Code/boxes-mcp"
  url "https://registry.npmjs.org/boxes-mcp/-/boxes-mcp-2.1.0.tgz"
  version "2.1.0"
  sha256 "519e02132838eb023c142396ab0e6e0835594e13574b78fd79c8cfe1775825ea"
  license "MIT"

  depends_on :linux
  depends_on "node@24"

  def install
    node = Formula["node@24"].opt_bin
    ENV.prepend_path "PATH", node
    system node/"npm", "install", "--global", "--prefix", libexec, "--install-links",
           "--ignore-scripts", "--no-audit", "--registry=https://registry.npmjs.org", buildpath
    (bin/"boxes-mcp").write_env_script libexec/"bin/boxes-mcp", PATH: "#{node}:$PATH"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/boxes-mcp --version")
  end
end
