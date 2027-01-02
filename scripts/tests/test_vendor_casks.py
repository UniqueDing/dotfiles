import gzip
import json
import sys
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from vendor_casks import VENDORS, vendor_release


class VendorTests(unittest.TestCase):
    def test_qq_macos_metadata(self):
        base = "https://qqdl.gtimg.cn/qqfile/QQNT/9.9.39/beta/1b2a616b/"
        latest = base + "QQ_v7.0.10.56224.dmg"
        older = base + "QQ_v7.0.9.99999.dmg"
        calls = []

        def fetch(url):
            calls.append(url)
            return (f'<a href="{older}">old</a><a href="{latest}">new</a>'
                    f'<a href="{latest}">duplicate</a>').encode()

        self.assertIn("qq-macos", VENDORS)
        self.assertEqual(vendor_release("qq-macos", fetch),
                         ("7.0.10.56224", latest, None, base + "QQ_v#{version}.dmg"))
        self.assertEqual(calls, ["https://t.me/s/qq_updatelog"])

        invalid = [
            latest.replace("qqdl.gtimg.cn", "example.org"),
            latest.replace("https://", "http://"),
            latest + "?download=1",
            latest.replace("/beta/", "/release/"),
            latest.replace("1b2a616b", "1b2a616"),
            latest.replace("9.9.39", "9.9"),
            latest.replace("7.0.10.56224", "7.0.10"),
        ]
        for url in invalid:
            with self.subTest(url=url), self.assertRaises(ValueError):
                vendor_release("qq-macos", lambda _: f'<a href="{url}">bad</a>'.encode())
        ambiguous = latest.replace("1b2a616b", "abcdef12")
        with self.assertRaises(ValueError):
            vendor_release("qq-macos", lambda _: f'<a href="{latest}"></a><a href="{ambiguous}"></a>'.encode())

    def test_blender_linux_stable_archive(self):
        base = "https://download.blender.org/release/"
        archive = "blender-5.10.11-linux-x64.tar.xz"
        files = {
            base: 'href="Blender5.9/" href="Blender5.10/"',
            base + "Blender5.10/": f'href="{archive}" href="blender-5.10.12-beta-linux-x64.tar.xz"',
            base + "Blender5.10/blender-5.10.11.sha256": "c"*64 + "  " + archive,
        }
        self.assertEqual(vendor_release("blender-linux", lambda url: files[url].encode()),
                         ("5.10.11", base + "Blender5.10/" + archive, "sha256:" + "c"*64, None))

    def test_epic_version_and_origin(self):
        url = ("https://content-download-egs.distro.on.epicgames.com/Builds/EGLv2/"
               "0.139.0%2Bg4a988bb/Linux/EpicGamesLauncher-x86_64.deb")
        info = f"pkgver = 0.139.0\nsource = launcher.deb::{url}\nsha256sums = " + "d"*64
        self.assertEqual(vendor_release("epic-games-linux", lambda _: info.encode()),
                         ("0.139.0", url, "sha256:" + "d"*64, url))
        for bad in (info.replace("epicgames.com", "example.org"), info.replace("pkgver = 0", "pkgver = 1")):
            with self.assertRaises(ValueError):
                vendor_release("epic-games-linux", lambda _: bad.encode())

    def test_vlc_uses_dated_stable_snapshot(self):
        name = "VLC-media-player_3.0.24-8-archimage5.0-x86_64.AppImage"
        tag = "20261229-010607"
        url = f"https://github.com/ivan-hc/VLC-appimage/releases/download/{tag}/{name}"
        asset = {"name": name, "browser_download_url": url, "digest": "sha256:" + "a"*64}
        data = [{"tag_name": t, "draft": False, "prerelease": False, "assets": [asset]}
                for t in ("continuous", tag)]
        result = vendor_release("vlc-linux", lambda _: json.dumps(data))
        self.assertEqual(result, ("20261229.010607", url, asset["digest"], url))
        asset["browser_download_url"] = "https://example.org/fake"
        with self.assertRaises(ValueError):
            vendor_release("vlc-linux", lambda _: json.dumps(data))

    def test_chrome_selects_only_stable(self):
        filename = "pool/main/g/google-chrome-stable/google-chrome-stable_159.0.1.2-1_amd64.deb"
        index = ("Package: google-chrome-beta\nVersion: 170.0.0.0-1\n\n"
                 f"Package: google-chrome-stable\nVersion: 159.0.1.2-1\nFilename: {filename}\nSHA256: " + "a"*64)
        result = vendor_release("google-chrome-linux", lambda _: gzip.compress(index.encode()))
        self.assertEqual(result, ("159.0.1.2-1", "https://dl.google.com/linux/chrome/deb/" + filename,
                                  "sha256:" + "a"*64, None))
        with self.assertRaises(ValueError):
            vendor_release("google-chrome-linux", lambda _: gzip.compress(index.replace("amd64", "arm64").encode()))

    def test_wechat_pins_digest_for_unversioned_tencent_url(self):
        info = "pkgver = 4.1.13.29\nsha256sums_x86_64 = " + "a"*64
        result = vendor_release("wechat-linux", lambda _: info.encode())
        self.assertEqual(result, ("4.1.13.29", "https://dldir1v6.qq.com/weixin/Universal/Linux/WeChatLinux_x86_64.deb",
                                  "sha256:" + "a"*64, None))

    def test_fixed_sources_ignore_upstream_urls(self):
        for stem, host in (
            ("awesun-linux", "dw.oray.com"),
            ("wpsoffice-cn-linux", "mirrors.163.com"),
            ("baidunetdisk-linux", "pkg-ant.baidu.com"),
            ("xunlei-linux", "archive2.kylinos.cn"),
        ):
            with self.subTest(stem=stem):
                info = "pkgver = 12.3.4\nsource_x86_64 = https://example.org/fake\n"
                info += "sha256sums_x86_64 = " + "a" * 64
                version, url, digest, template = vendor_release(stem, lambda _: info.encode())
                self.assertTrue(url.startswith(f"https://{host}/"))
                self.assertIn(version, url)
                self.assertEqual(digest, "sha256:" + "a" * 64)
                self.assertIsNone(template)

    def test_awesun_uses_sunloginclient_metadata_and_requires_digest(self):
        url = "https://aur.archlinux.org/cgit/aur.git/plain/.SRCINFO?h=sunloginclient"
        info = "pkgver = 16.6.0.32198\nsha256sums_x86_64 = " + "a" * 64
        calls = []

        def fetch(source):
            calls.append(source)
            return info.encode()

        self.assertEqual(vendor_release("awesun-linux", fetch),
                         ("16.6.0.32198",
                          "https://dw.oray.com/sl/linux/awesun_16.6.0.32198_amd64.deb",
                          "sha256:" + "a" * 64, None))
        self.assertEqual(calls, [url])
        with self.assertRaises(ValueError):
            vendor_release("awesun-linux", lambda _: info.replace("a" * 64, "SKIP").encode())

    def test_wemeet_requires_matching_version_and_origin(self):
        base = "https://updatecdn.meeting.qq.com/cos/" + "a" * 32
        info = (f"pkgver = 3.2.1.0\nsource_x86_64 = local.deb::{base}/"
                "TencentMeeting_0300000000_3.2.1.0_x86_64_default.publish.deb\n"
                "sha512sums_x86_64 = " + "f" * 128)
        release = vendor_release("wemeet-linux", lambda _: info.encode())
        self.assertEqual(release[3], base + "/#{filename}")
        self.assertEqual(release[2], "sha512:" + "f" * 128)
        for bad in [info.replace("qq.com", "example.org"), info.replace("pkgver = 3", "pkgver = 4")]:
            with self.assertRaises(ValueError):
                vendor_release("wemeet-linux", lambda _: bad.encode())

    def test_qq_only_accepts_one_beta_and_does_not_reuse_deb_checksum(self):
        base = "https://qqdl.gtimg.cn/qqfile/QQNT/9.9.39/beta/0e69ce66/"
        line = f"        url: {base}linuxqq_3.2.38-56224_amd64.deb\n"
        self.assertEqual(vendor_release("qq-linux", lambda _: line.encode()),
                         ("3.2.38-56224", base + "linuxqq_3.2.38-56224_x86_64.AppImage",
                          None, base + "#{filename}"))
        for bad in [line * 2, line.replace("beta", "release"), line.replace("gtimg.cn", "example.org")]:
            with self.assertRaises(ValueError):
                vendor_release("qq-linux", lambda _: bad.encode())
