class Fcitx5Qt < Formula
  desc "Fcitx 5 Qt input context plugins"
  homepage "https://github.com/fcitx/fcitx5-qt"
  url "https://download.fcitx-im.org/fcitx5/fcitx5-qt/fcitx5-qt-5.1.17.tar.zst"
  version "5.1.17"
  sha256 "47e5ca4b93489b60e3f51c464b06c15bc9c2447d83a224c6709e5333f7a1df8a"
  license all_of: ["BSD-3-Clause", "LGPL-2.1-or-later"]

  bottle do
    # MCP source: ae3ed66ce6e3583c298a3686c287048cd16e20e15317278621f60cb9cb32815c
    root_url "https://github.com/UniqueDing/dotfiles/releases/download/mcp-bottles-53281555087-1"
    sha256 cellar: :any, x86_64_linux: "32c56312e4a55a35580d85df568288388a6482d609cfffd9511aca37aad54fca"
  end

  depends_on :linux
  depends_on "cmake" => :build
  depends_on "extra-cmake-modules" => :build
  depends_on "pkgconf" => :build
  depends_on "vulkan-headers" => :build
  depends_on "expat"
  depends_on "libxcb"
  depends_on "libxkbcommon"
  depends_on "qt@5"
  depends_on "qtbase"
  depends_on "qtwayland"

  on_linux do
    def install
      # Superenv otherwise injects Qt 5's keg-only headers into the Qt 6 build.
      ENV.remove "HOMEBREW_INCLUDE_PATHS", Formula["qt@5"].opt_include.to_s
      args = %W[
        -DBUILD_ONLY_PLUGIN=ON
        -DENABLE_QT4=OFF
        -DENABLE_X11=ON
        -DENABLE_QT6_WAYLAND_WORKAROUND=ON
        -DVulkan_INCLUDE_DIR=#{Formula["vulkan-headers"].opt_include}
        -DCMAKE_INSTALL_QT5PLUGINDIR=#{lib}/qt5/plugins
        -DCMAKE_INSTALL_QT6PLUGINDIR=#{lib}/qt6/plugins
      ]
      [5, 6].each do |version|
        qt_args = [
          "-DENABLE_QT5=#{version == 5 ? "ON" : "OFF"}",
          "-DENABLE_QT6=#{version == 6 ? "ON" : "OFF"}",
        ]
        qt_args << "-DCMAKE_CXX_FLAGS=-I#{Formula["qt@5"].opt_include}" if version == 5
        system "cmake", "-S", ".", "-B", "build-qt#{version}", *std_cmake_args, *args, *qt_args
        system "cmake", "--build", "build-qt#{version}", "--parallel", "2"
        system "cmake", "--install", "build-qt#{version}"
      end
    end
  end

  test do
    # Python may load its host expat before Qt's Homebrew fontconfig.
    ENV.prepend_path "LD_LIBRARY_PATH", Formula["expat"].opt_lib
    ["qt5", "qt6"].each do |qt|
      plugin = lib/qt/"plugins/platforminputcontexts/libfcitx5platforminputcontextplugin.so"
      assert_path_exists plugin
      assert_includes plugin.binread, "fcitx5"
      system "/usr/bin/python3", "-c", "import ctypes,sys; ctypes.CDLL(sys.argv[1])", plugin
    end
  end
end
