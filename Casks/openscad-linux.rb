cask "openscad-linux" do
  version "2021.01"
  sha256 "f758528f2cd213f773c7a105fb63bf3b45bf754b0f586fbb7c9cd653ffcd0882"

  url "https://github.com/openscad/openscad/releases/download/openscad-#{version}/OpenSCAD-#{version}-x86_64.AppImage"
  name "OpenSCAD"
  desc "Script-based 3D CAD modeller"
  homepage "https://openscad.org/"

  livecheck do
    url :url
    regex(/\Aopenscad-(\d{4}\.\d{2})\z/i)
    strategy :github_latest
  end

  depends_on :linux
  depends_on arch: :intel

  app_image "OpenSCAD-#{version}-x86_64.AppImage", target: "OpenSCAD.AppImage"
  binary "#{self.cask.config.appimagedir}/OpenSCAD.AppImage", target: "openscad"
end
