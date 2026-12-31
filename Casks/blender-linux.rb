cask "blender-linux" do
  version "5.3.1"
  sha256 "32949925325bb85ee4273ea4c05841aa7abad81c5549c1543409f6824bc182fe"

  url "https://download.blender.org/release/Blender#{version.major_minor}/blender-#{version}-linux-x64.tar.xz"
  name "Blender"
  desc "3D creation suite"
  homepage "https://www.blender.org/"

  depends_on :linux
  depends_on arch: :intel

  desktop_dir = Pathname(ENV.fetch("HOMEBREW_XDG_DATA_HOME", "~/.local/share")).expand_path/"applications"
  preflight do
    desktop = desktop_dir/"blender-linux.desktop"
    raise "Desktop entry already exists: #{desktop}" if desktop.exist? || desktop.symlink?

    root = staged_path/"blender-#{version}-linux-x64"
    executable = (root/"blender").to_s.gsub("%", "%%").gsub(/["\\`$]/) { |char| "\\#{char}" }
    entry = (root/"blender.desktop").read
    entry.sub!(/^Exec=blender\b/) { "Exec=\"#{executable}\"" }
    entry.sub!(/^Icon=.*$/) { "Icon=#{root}/blender.svg" }
    (staged_path/desktop.basename).write entry
  end

  binary "blender-#{version}-linux-x64/blender", target: "blender"
  artifact "blender-linux.desktop", target: "#{desktop_dir}/blender-linux.desktop"
end
