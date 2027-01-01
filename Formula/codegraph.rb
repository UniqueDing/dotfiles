class Codegraph < Formula
  desc "Local-first code intelligence for AI agents"
  homepage "https://github.com/colbymchenry/codegraph"
  url "https://registry.npmjs.org/@colbymchenry/codegraph/-/codegraph-1.6.7.tgz"
  version "1.6.7"
  sha256 "9099b4baa4287111f085feae21804dc9a4c57e83710204004ae83b0e3ef8133d"
  license "MIT"

  bottle do
    # MCP source: baee2a59d70df19f6876f2cc8204b84fd9d9b521d674ba1fa29f80b5b5f83588
    root_url "https://github.com/UniqueDing/dotfiles/releases/download/mcp-bottles-53077813446-1"
    sha256 cellar: :any, arm64_tahoe: "31b80bb1b9c9efba605011281cd898ae5ba8bbd0182786c86e892c1328a8614d"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "6cb37a67b95d9890613534730ab30aeebcd383a2e72d926aab0a376a8345a040"
  end

  depends_on "node@24"

  skip_clean "libexec"

  def install
    node = Formula["node@24"].opt_bin
    ENV.prepend_path "PATH", node
    system node/"npm", "install", "--global", "--prefix", libexec,
           "--install-links", "--include=optional", "--registry=https://registry.npmjs.org", buildpath

    os = OS.mac? ? "darwin" : "linux"
    arch = Hardware::CPU.arm? ? "arm64" : "x64"
    entry = libexec/"lib/node_modules/@colbymchenry/codegraph/node_modules" \
                    "/@colbymchenry/codegraph-#{os}-#{arch}/lib/dist/bin/codegraph.js"
    odie "CodeGraph platform package is missing: #{entry}" unless entry.file?

    # The npm shim otherwise invokes the platform package's bundled Node.
    (bin/"codegraph").write <<~SH
      #!/bin/sh
      export CODEGRAPH_HOST_PPID="${CODEGRAPH_HOST_PPID:-$PPID}"
      exec "#{node}/node" --liftoff-only --disable-warning=ExperimentalWarning --max-semi-space-size=16 "#{entry}" "$@"
    SH
    chmod 0555, bin/"codegraph"
  end
end
