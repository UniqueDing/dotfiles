cask "obs-linux" do
  # The release tag includes a build date and timestamp, even for the same OBS version.
  version "33.0.3.1.20261222.1797964803"
  sha256 "0862c411ad8af185c7a9a9a94a25f73d8cbf574eb958c2b3f7257f296e3e37bc"

  parts = version.to_s.split(".")
  upstream_version = parts[0, 3].join(".")
  release_version = "#{upstream_version}-#{parts[3]}"
  # bump-cask-pr also evaluates the Linux-only version on other platforms.
  date = parts[4].to_s.sub(/\A(\d{4})(\d{2})(\d{2})\z/, '\1-\2-\3')
  url "https://github.com/pkgforge-dev/OBS-Studio-AppImage/releases/download/#{release_version}%40#{date}_#{parts[5]}/OBS_Studio-#{release_version}-anylinux-x86_64.AppImage"
  name "OBS Studio"
  desc "Community AppImage build of OBS Studio"
  homepage "https://github.com/pkgforge-dev/OBS-Studio-AppImage"

  livecheck do
    url "https://api.github.com/repos/pkgforge-dev/OBS-Studio-AppImage/releases?per_page=100"
    regex(/\A(\d+\.\d+\.\d+)-(\d+)@(\d{4})-(\d{2})-(\d{2})_(\d+)\z/i)
    strategy :json do |json, regex|
      json.filter_map do |release|
        next if release["draft"] || release["prerelease"]

        match = release["tag_name"]&.match(regex)
        next unless match
        next unless release["assets"].any? { |asset| asset["name"] == "OBS_Studio-#{match[1]}-#{match[2]}-anylinux-x86_64.AppImage" }

        "#{match[1]}.#{match[2]}.#{match[3]}#{match[4]}#{match[5]}.#{match[6]}"
      end
    end
  end

  depends_on :linux
  depends_on arch: :intel

  app_image File.basename(url.to_s), target: "OBS-Studio.AppImage"
  binary "#{self.cask.config.appimagedir}/OBS-Studio.AppImage", target: "obs"
end
