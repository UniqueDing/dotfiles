cask "trilium-notes-linux" do
  version "0.109.1"
  sha256 "6405408a657c2fa341f060c9cc66a8f7d573fb56b8095f19f5a7e5f164457918"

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
