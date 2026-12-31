class Codegraph < Formula
  desc "Local-first code intelligence for AI agents"
  homepage "https://github.com/colbymchenry/codegraph"
  url "https://registry.npmjs.org/@colbymchenry/codegraph/-/codegraph-1.6.7.tgz"
  version "1.6.7"
  sha256 "9099b4baa4287111f085feae21804dc9a4c57e83710204004ae83b0e3ef8133d"
  license "MIT"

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
