class ComputerUseLinux < Formula
  desc "Linux desktop-control Model Context Protocol server"
  homepage "https://github.com/agent-sh/computer-use-linux"
  url "https://registry.npmjs.org/@agent-sh/computer-use-linux/-/computer-use-linux-0.7.16.tgz"
  version "0.7.16"
  sha256 "71b2d5efb2b3c05783bfd11a3a633eba633c595d1d1d1d68bf67bb8e21c95314"
  license "MIT"

  depends_on :linux
  depends_on "node@24"

  def install
    node = Formula["node@24"].opt_bin
    ENV.prepend_path "PATH", node
    system node/"npm", "install", "--global", "--prefix", libexec,
           "--install-links", "--ignore-scripts=false", "--allow-scripts=@agent-sh/computer-use-linux",
           "--registry=https://registry.npmjs.org", buildpath
    arch = Hardware::CPU.arm? ? "arm64" : "x64"
    native_bin = libexec/"lib/node_modules/@agent-sh/computer-use-linux/npm/bin"
    odie "Computer Use native binary is missing" unless (native_bin/"computer-use-linux-linux-#{arch}").file?
    odie "Computer Use COSMIC helper is missing" unless (native_bin/"computer-use-linux-cosmic").file?
    (bin/"computer-use-linux").write_env_script libexec/"bin/computer-use-linux", PATH: "#{node}:$PATH"
  end
end
