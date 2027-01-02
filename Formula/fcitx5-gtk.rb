class Fcitx5Gtk < Formula
  desc "GTK 3 and GTK 4 input method modules for Fcitx 5"
  homepage "https://github.com/fcitx/fcitx5-gtk"
  url "https://download.fcitx-im.org/fcitx5/fcitx5-gtk/fcitx5-gtk-5.1.8.tar.zst"
  version "5.1.8"
  sha256 "30624b941effec61e45c6f3e7012ae819c9f8809e34ee8bc39eba9d237bf6b11"
  license "LGPL-2.1-or-later"

  bottle do
    # MCP source: 860874b755f56c0a6ef0031c1b038032a58d5fbf0ad47b5f5fac744dbf0b3f2c
    root_url "https://github.com/UniqueDing/dotfiles/releases/download/mcp-bottles-53281555087-1"
    sha256 cellar: :any, x86_64_linux: "53833b0e5482fff9d6d4655f6b74c05eb7f114ee8a3704a1d008850934190f4c"
  end

  depends_on :linux
  depends_on "cmake" => :build
  depends_on "extra-cmake-modules" => :build
  depends_on "pkgconf" => :build
  depends_on "cairo"
  depends_on "gdk-pixbuf"
  depends_on "glib"
  depends_on "graphene"
  depends_on "gtk+3"
  depends_on "gtk4"
  depends_on "libx11"
  depends_on "libxkbcommon"
  depends_on "pango"

  def install
    system "cmake", "-S", ".", "-B", "build",
           "-DBUILD_ONLY_PLUGIN=ON", "-DENABLE_GTK2_IM_MODULE=OFF",
           "-DENABLE_GTK3_IM_MODULE=ON", "-DENABLE_GTK4_IM_MODULE=ON",
           "-DENABLE_GIR=OFF", *std_cmake_args
    system "cmake", "--build", "build", "--parallel", "2"
    system "cmake", "--install", "build"
  end

  test do
    require "fiddle"
    gtk3 = Dir[lib/"gtk-3.0/*/immodules/im-fcitx5.so"].fetch(0)
    gtk4 = Dir[lib/"gtk-4.0/*/immodules/libim-fcitx5.so"].fetch(0)
    assert Fiddle.dlopen(gtk3)["im_module_list"]
    assert Fiddle.dlopen(gtk4)["g_io_im_fcitx5_load"]
  end
end
