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
  stage = staged_path
  root = stage/"blender-#{version}-linux-x64"
  desktop = desktop_dir/"blender-linux.desktop"
  preflight_steps do
    run ::RbConfig.ruby, args: ["-e", <<~'RUBY', stage.to_s, root.to_s, desktop.to_s], writable_paths: [stage]
      require "pathname"
      stage, root, desktop = ARGV.map { |arg| Pathname(arg) }
      raise "Desktop entry already exists: #{desktop}" if desktop.exist? || desktop.symlink?
      executable = (root/"blender").to_s.gsub("%", "%%").gsub(/["\\`$]/) { |char| "\\#{char}" }
      entry = (root/"blender.desktop").read
      entry.sub!(/^Exec=blender\b/) { "Exec=\"#{executable}\"" }
      entry.sub!(/^Icon=.*$/) { "Icon=#{root}/blender.svg" }
      (stage/desktop.basename).write entry
    RUBY
  end

  binary "blender-#{version}-linux-x64/blender", target: "blender"
  artifact "blender-linux.desktop", target: "#{desktop_dir}/blender-linux.desktop"
end
