cask "awesun-linux" do
  version "16.6.0.32198"
  sha256 "76d2d534413a58a8bbf5c577b5e6178e3eaf8a685304c027af02fa4e922d5639"

  url "https://dw.oray.com/sl/linux/awesun_#{version}_amd64.deb"
  name "向日葵"
  name "AweSun"
  desc "Official Sunlogin installer for Deepin Linux"
  homepage "https://sunlogin.oray.com/download/linux"

  depends_on :linux
  depends_on arch: :intel
  container type: :naked

  # Oray's postinst enables remote access. Do not execute it during provisioning.
  stage_only true

  caveats <<~EOS
    The vendor DEB is staged only. To install it and enable remote access,
    run bash build.sh services enable sunlogin from the dotfiles directory.
    Removing this cask does not uninstall the system package.
  EOS
end
