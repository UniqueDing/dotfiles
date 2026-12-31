class ComputerUseLinux < Formula
  desc "Linux desktop-control Model Context Protocol server"
  homepage "https://github.com/agent-sh/computer-use-linux"
  url "https://registry.npmjs.org/@agent-sh/computer-use-linux/-/computer-use-linux-0.7.16.tgz"
  version "0.7.16"
  sha256 "71b2d5efb2b3c05783bfd11a3a633eba633c595d1d1d1d68bf67bb8e21c95314"
  license "MIT"

  depends_on :linux
  depends_on "node@24"

  # The npm installer uses a short idle timeout and downloads helpers again
  # on first use. Let Brew cache and verify the exact native assets instead.
  target = Hardware::CPU.arm? ? "aarch64" : "x86_64"
  release = "https://github.com/agent-sh/computer-use-linux/releases/download/v#{version}"
  {
    "computer-use-linux-x86_64-unknown-linux-gnu" => "56ee62ea1a01be74c555529b66570c71dd1b79907178792f2c525072b9265558",
    "computer-use-linux-cosmic-x86_64-unknown-linux-gnu" => "a7b3126f0b5851109dcea9de7b1d103234bb8c5fb9c41b256561f76438e0fad5",
    "computer-use-linux-indicator-x86_64-unknown-linux-gnu" => "3b4734802afd2a89315fd3770dada02183d99e31d4e5bed170fce572afa5f567",
    "computer-use-linux-aarch64-unknown-linux-gnu" => "fbb67bfb114f68087edb6f5c1aab4a2efa0c74383c89f9ebbdd19aefe50674a1",
    "computer-use-linux-cosmic-aarch64-unknown-linux-gnu" => "debf4ce94cb9ff8c917116d6b7faa53b59947afc037c79a32c8c9250b40c14cb",
    "computer-use-linux-indicator-aarch64-unknown-linux-gnu" => "9e2e1a1060d62c99f7e5d009b591f5b75b29978b7a13f48aaf40ee178098dda1",
  }.each do |filename, digest|
    next unless filename.end_with?("-#{target}-unknown-linux-gnu")

    resource filename do
      url "#{release}/#{filename}", using: :nounzip
      sha256 digest
    end
  end

  def install
    arch = Hardware::CPU.arm? ? "arm64" : "x64"
    libexec.install "npm/bin/computer-use-linux.js"
    resources.each do |asset|
      name = asset.name.sub(/-(x86_64|aarch64)-unknown-linux-gnu$/, "")
      name = "computer-use-linux-linux-#{arch}" if name == "computer-use-linux"
      asset.stage { libexec.install asset.name => name }
      chmod 0755, libexec/name
    end
    (bin/"computer-use-linux").write_env_script Formula["node@24"].opt_bin/"node",
                                               "\"#{libexec}/computer-use-linux.js\"", {}
  end
end
