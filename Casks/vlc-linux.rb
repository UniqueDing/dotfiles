cask "vlc-linux" do
  # Pin a dated snapshot instead of the replaceable continuous tag.
  version "20261229.010607"
  sha256 "dc2eb31a611c000543257db4f15b5e2ab7be35aad90b4f2173d1fd1f0f90575d"

  url "https://github.com/ivan-hc/VLC-appimage/releases/download/20261229-010607/VLC-media-player_3.0.24-8-archimage5.0-x86_64.AppImage"
  name "VLC"
  desc "Community ArchImage build of VLC with plugins"
  homepage "https://github.com/ivan-hc/VLC-appimage"

  depends_on :linux
  depends_on arch: :intel

  app_image File.basename(url.to_s), target: "VLC.AppImage"
  binary "#{self.cask.config.appimagedir}/VLC.AppImage", target: "vlc"
end
