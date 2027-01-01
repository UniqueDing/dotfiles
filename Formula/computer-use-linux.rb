class ComputerUseLinux < Formula
  desc "Linux desktop-control Model Context Protocol server"
  homepage "https://github.com/agent-sh/computer-use-linux"
  url "https://registry.npmjs.org/@agent-sh/computer-use-linux/-/computer-use-linux-0.7.64.tgz"
  version "0.7.64"
  sha256 "b8da9de48dd7317513aabb582779bbe337afbe318b68436d48f7290f98d202a1"
  license "MIT"

  bottle do
    # MCP source: fc0bd7fd5f7f355c503e1b48833c054677ea7c475d416a1f213476c748291ce5
    root_url "https://github.com/UniqueDing/dotfiles/releases/download/mcp-bottles-53070616999-1"
    sha256 cellar: :any_skip_relocation, x86_64_linux: "eb3281cc2b8a2d5c21c6984e0b4f0329d96c4c6068217eaf40c7fbd62705471d"
  end

  depends_on :linux
  depends_on "node@24"

  # The npm installer uses a short idle timeout and downloads helpers again
  # on first use. Let Brew cache and verify the exact native assets instead.
  target = Hardware::CPU.arm? ? "aarch64" : "x86_64"
  release = "https://github.com/agent-sh/computer-use-linux/releases/download/v#{version}"
  {
    "computer-use-linux-x86_64-unknown-linux-gnu" => "268a90956f8207cfeab17f594b10384c953d4c2f5dc010d07e80d8ee7a1ca8be",
    "computer-use-linux-cosmic-x86_64-unknown-linux-gnu" => "dd75d17ddc266620414f3bdb435c2c650b39c4c26ba4f006d1eec545998fdd96",
    "computer-use-linux-indicator-x86_64-unknown-linux-gnu" => "42a9285e304ce9972293886ab6d129a9079cb8fc20e7f7b1bbbb4366d8374407",
    "computer-use-linux-aarch64-unknown-linux-gnu" => "9d83c0b9270d55d400a7f9f3e8fb26bb2b01fb20d1ccd9ae4b6044bda6a58eec",
    "computer-use-linux-cosmic-aarch64-unknown-linux-gnu" => "268ac39a462efe68c531e4c0aefa3ed4a5a41b958eda8dc11a2d9493db568895",
    "computer-use-linux-indicator-aarch64-unknown-linux-gnu" => "b7603d6085f57411a11e0a42f71ed27abccafaa39cebb97d748859bbf1ffc2e2",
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
