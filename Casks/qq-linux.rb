cask "qq-linux" do
  version "3.2.38-56224"
  sha256 "150de1d7e864b236df053392460c01534c26d4d10f299fefe069866958e7971b"

  filename = "linuxqq_#{version}_x86_64.AppImage"
  url "https://qqdl.gtimg.cn/qqfile/QQNT/9.9.39/beta/0e69ce66/#{filename}"
  name "QQ"
  desc "QQ instant messaging client for Linux"
  homepage "https://linux.qq.com/"

  depends_on :linux
  depends_on arch: :intel

  app_image filename, target: "QQ.AppImage"
  binary "#{self.cask.config.appimagedir}/QQ.AppImage", target: "qq"

  stage = staged_path
  postflight_steps do
    # Homebrew links the desktop entry generated from Tencent's AppImage here.
    run ::RbConfig.ruby, args: ["-e", <<~'RUBY', (stage/"qq.desktop").to_s], writable_paths: [stage]
      require "pathname"
      desktop = Pathname(ARGV.fetch(0))
      desktop.write(desktop.read.sub(/^(Exec=.*?) --no-sandbox(?=\s|$)/, '\1'))
    RUBY
  end
end
