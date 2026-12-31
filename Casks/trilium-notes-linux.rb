cask "trilium-notes-linux" do
  version "0.109.0"
  sha256 "3714481cfbaf441ed8c1f1c5f40c2a5db4bc8fc0df791a9e8576d675657b9764"

  url "https://github.com/TriliumNext/Trilium/releases/download/v#{version}/TriliumNotes-v#{version}-linux-x64.AppImage"
  name "Trilium Notes"
  desc "Hierarchical note-taking application"
  homepage "https://triliumnotes.org/"

  livecheck do
    url :url
    regex(/\Av(\d+(?:\.\d+)+)\z/i)
    strategy :github_latest
  end

  depends_on :linux
  depends_on arch: :intel

  app_image "TriliumNotes-v#{version}-linux-x64.AppImage", target: "TriliumNotes.AppImage"
end
