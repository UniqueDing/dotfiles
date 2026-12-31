class RacketLinux < Formula
  desc "Programming language and environment"
  homepage "https://racket-lang.org/"
  url "https://download.racket-lang.org/releases/9.4/installers/racket-9.4-x86_64-linux-buster-cs.sh",
      using: :nounzip
  version "9.4"
  sha256 "cd30e3c303a3ceb3b60614989765f0faad323051ece79d743124ce0e41a26a59"
  license any_of: ["Apache-2.0", "MIT"]

  depends_on :linux
  depends_on arch: :x86_64

  skip_clean "libexec"

  def install
    libexec.mkpath
    system "/bin/sh", cached_download, "--in-place", "--dest", libexec/"racket"
    bin.install_symlink Dir[libexec/"racket/bin/*"]
  end

  test do
    assert_equal "42", shell_output("#{bin}/racket -e '(+ 40 2)'").strip
  end
end
