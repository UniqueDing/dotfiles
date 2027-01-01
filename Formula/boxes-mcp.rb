class BoxesMcp < Formula
  desc "Local MCP server for GNOME Boxes and libvirt"
  homepage "https://github.com/EF-Code/boxes-mcp"
  url "https://registry.npmjs.org/boxes-mcp/-/boxes-mcp-2.1.0.tgz"
  version "2.1.0"
  sha256 "519e02132838eb023c142396ab0e6e0835594e13574b78fd79c8cfe1775825ea"
  license "MIT"

  bottle do
    # MCP source: 1692a921e907857b50aaa5260a402bcc9c8973245f5e915c0eeec5361f65f11a
    root_url "https://github.com/UniqueDing/dotfiles/releases/download/mcp-bottles-53070616999-1"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "6cb19a8ef514185903ebde07d004b09ddfec50713e49a15a21c915e50fed0fcc"
  end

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
