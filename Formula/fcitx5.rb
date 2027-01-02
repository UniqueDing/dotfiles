class Fcitx5 < Formula
  desc "Fcitx 5 input method with X11, Wayland, and Rime"
  homepage "https://fcitx-im.org/"
  url "https://download.fcitx-im.org/fcitx5/fcitx5/fcitx5-5.1.25.tar.zst"
  version "5.1.25"
  sha256 "4437c094a193130532771065af86045bd32264070c267f1d62db450a41dbc72f"

  bottle do
    # MCP source: 63e357ba5be62211abc6af4de0c29000242b9079581f6ea08beaedc66e0b8601
    root_url "https://github.com/UniqueDing/dotfiles/releases/download/mcp-bottles-53266416206-1"
    sha256 x86_64_linux: "79c0b27dd869fcbb0286b213cfee4ffc1d6f3996dac1b018d56175fc973a3b76"
  end

  depends_on :linux
  depends_on "cmake" => :build
  depends_on "extra-cmake-modules" => :build
  depends_on "ninja" => :build
  depends_on "nlohmann-json" => :build
  depends_on "pkgconf" => :build
  depends_on "cairo"
  depends_on "dbus"
  depends_on "expat"
  depends_on "gcc" # libstdc++ for the C++20 modules, including on bottle installs
  depends_on "gdk-pixbuf"
  depends_on "gettext"
  depends_on "glib"
  depends_on "iso-codes"
  depends_on "librime"
  depends_on "librsvg"
  depends_on "libuv"
  depends_on "libx11"
  depends_on "libxcb"
  depends_on "libxkbcommon"
  depends_on "libxkbfile"
  depends_on "pango"
  depends_on "wayland"
  depends_on "wayland-protocols"
  depends_on "xcb-util"
  depends_on "xcb-util-keysyms"
  depends_on "xcb-util-wm"
  depends_on "xkeyboard-config"
  depends_on "zlib-ng-compat"

  fails_with :gcc do
    version "13"
    cause "GCC 13 crashes in morph_fn_to_coro when compiling the Fcitx frontends"
  end

  resource "xcb-imdkit" do
    url "https://download.fcitx-im.org/fcitx5/xcb-imdkit/xcb-imdkit-1.0.11.tar.zst"
    sha256 "f11871d2cad60c48a002ba4f4b8f43f665b226017f30321c846086ff06f644f4"
  end

  resource "fcitx5-rime" do
    url "https://download.fcitx-im.org/fcitx5/fcitx5-rime/fcitx5-rime-5.1.17.tar.zst"
    sha256 "564b53c00784214550f88c0a6d7e90e8087e84223c267c732fc2d96b201f380d"
  end

  # Public dictionaries only. Personal schemas and learned data stay out of bottles.
  resource "rime-prelude" do
    url "https://codeload.github.com/rime/rime-prelude/tar.gz/f84155789a78912f7b7dada7549618a7146345b7"
    version "f841557"
    sha256 "90b701e9a1b6ec2456e4228d07c1010689ac4071e13fb045987eec1b17ab47d9"
  end

  resource "rime-essay" do
    url "https://codeload.github.com/rime/rime-essay/tar.gz/231c194e114d0cdd33cb8efb436d31faac55b8bc"
    version "231c194"
    sha256 "239244600801628ce66a81f2e04ba555ca503a2407ab86a2fae697ec835fc70c"
  end

  resource "rime-luna-pinyin" do
    url "https://codeload.github.com/rime/rime-luna-pinyin/tar.gz/f37b542c8cc41e79682e5e3040154ce6e3f17ff8"
    version "f37b542"
    sha256 "39b21cef74b0dbb0b43233be4089c3b3a39579b261d31473efb5054b5ebbeb95"
  end

  resource "rime-stroke" do
    url "https://codeload.github.com/rime/rime-stroke/tar.gz/f82e1d854e8bed022a743e6bbdeb798b6193ce07"
    version "f82e1d8"
    sha256 "81aa94e30ae6a81ec4e46bd65a7539ea577bc5b95933a02f45013e9ad1b3976b"
  end

  def build_part(*args)
    # Find the SDK installed earlier in this keg. Do not mix host pthread.h
    # with Homebrew GCC's glibc headers when building under a private prefix.
    system "cmake", "-S", ".", "-B", "out", "-G", "Ninja", *std_cmake_args,
           "-DCMAKE_POLICY_VERSION_MINIMUM=3.5",
           "-DCMAKE_PREFIX_PATH=#{prefix};#{HOMEBREW_PREFIX}",
           "-DCMAKE_INCLUDE_PATH=#{HOMEBREW_PREFIX}/opt/glibc/include",
           "-DCMAKE_INSTALL_LIBDIR=lib", "-DCMAKE_INSTALL_RPATH=#{lib};#{HOMEBREW_PREFIX}/lib",
           "-DENABLE_TEST=OFF", *args
    system "cmake", "--build", "out", "--parallel", [ENV.make_jobs, 3].min.to_s
    system "cmake", "--install", "out"
  end

  def install
    system ENV.cxx, "--version"
    notices = share/"licenses/fcitx5"
    notices.install "LICENSES"
    notices.install "third_party/yoga/LICENSE" => "yoga"
    %w[rime-prelude rime-luna-pinyin rime-stroke rime-essay].each do |name|
      resource(name).stage do
        (share/"rime-data").install(name == "rime-essay" ? "essay.txt" : Dir["*.yaml"])
        notices.install "LICENSE" => name
      end
    end
    resource("xcb-imdkit").stage do
      build_part "-DUSE_SYSTEM_UTHASH=OFF"
      (notices/"xcb-imdkit").install "LICENSES", "src/xlibi18n/lcUniConv/COPYRIGHT"
    end
    build_part "-DENABLE_TESTING_ADDONS=OFF", "-DENABLE_ENCHANT=OFF",
               "-DENABLE_XDGAUTOSTART=OFF", "-DEVENT_LOOP_BACKEND=libuv",
               "-DENABLE_LIBUUID=OFF", "-DUSE_SYSTEM_PLASMA_WAYLAND_PROTOCOLS=OFF",
               "-DBUILD_SPELL_DICT=OFF"
    resource("fcitx5-rime").stage do
      build_part "-DRIME_DATA_DIR=#{share}/rime-data"
      (notices/"fcitx5-rime").install "LICENSES"
    end
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/fcitx5 --version")
    %w[rime xim waylandim classicui dbusfrontend].each do |addon|
      assert_path_exists lib/"fcitx5/lib#{addon}.so"
    end
    (testpath/"build").mkpath
    (testpath/"default.custom.yaml").write("patch:\n  schema_list:\n    - schema: luna_pinyin\n")
    system Formula["librime"].opt_bin/"rime_deployer", "--build", testpath, share/"rime-data", testpath/"build"
    assert_path_exists testpath/"build/luna_pinyin.table.bin"
  end
end
