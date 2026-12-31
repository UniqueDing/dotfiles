class BasicMemory < Formula
  desc "Local-first knowledge management system for AI"
  homepage "https://github.com/basicmachines-co/basic-memory"
  url "https://files.pythonhosted.org/packages/9d/69/3d1276c5956fa3c89d7a949ebdd17dc276889dd3dc3e6d1c8577457c8267/basic_memory-1.1.0-py3-none-any.whl", using: :nounzip
  version "1.1.0"
  sha256 "34038922b28502e047d124728f128740fea82a2dc0eb1ea7267dc19c0baaa80f"
  license "AGPL-3.0-or-later"

  depends_on "python@3.13"
  depends_on "uv" => :build

  # The py_rust_stemmers wheel has no header space for an absolute Cellar ID.
  preserve_rpath if OS.mac?

  def install
    ENV["UV_NO_MANAGED_PYTHON"] = "1"
    ENV["UV_CACHE_DIR"] = buildpath/".uv-cache"
    python = Formula["python@3.13"].opt_bin/"python3.13"
    uv = Formula["uv"].opt_bin/"uv"

    system uv, "venv", "--python", python, libexec
    system uv, "pip", "install", "--python", libexec/"bin/python",
           buildpath/"basic_memory-#{version}-py3-none-any.whl"
    bin.install_symlink libexec/"bin/basic-memory", libexec/"bin/bm"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/basic-memory --version")
    assert_match version.to_s, shell_output("#{bin}/bm --version")
  end
end
