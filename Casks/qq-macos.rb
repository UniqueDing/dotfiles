cask "qq-macos" do
  version "7.0.7.56224"
  sha256 "a19356f56a9312caf28f2dc9aa58455b2fd987cb49df2965319d265225f5e4a5"

  url "https://qqdl.gtimg.cn/qqfile/QQNT/9.9.39/beta/1b2a616b/QQ_v#{version}.dmg"
  name "QQ Beta"
  desc "Tencent QQ instant messaging client for macOS"
  homepage "https://im.qq.com/index/#/macos"

  conflicts_with cask: "qq"
  depends_on :macos

  # The release index is not a trust anchor. Verify the team and the build
  # inside the signed app before Homebrew moves it into Applications.
  release, _, build = version.to_s.rpartition(".")
  requirement = 'anchor apple generic and identifier "com.tencent.qq" and certificate leaf[subject.OU] = "FN2V63AD2J"' \
                " and info[CFBundleShortVersionString] = \"#{release}\" and info[CFBundleVersion] = \"#{build}\""
  bundle = staged_path/"QQ.app"
  preflight_steps do
    run "/usr/bin/codesign", args: ["--verify", "--deep", "--strict", "-R=#{requirement}", bundle.to_s]
  end

  app "QQ.app"
end
