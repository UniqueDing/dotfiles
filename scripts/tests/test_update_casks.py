import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import update_casks as u


class UpdateTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        root = Path(temp.name)
        self.real = root / "ghostty-linux.rb"
        self.tap = root / "tap" / self.real.name
        self.tap.parent.mkdir()
        self.text = (u.ROOT / self.real.name).read_text()
        self.real.write_text(self.text)
        self.tap.write_text(self.text)
        self.enterContext(patch.object(u, "ROOT", root))

    def test_check_and_downgrade_never_write(self):
        for version, check in [("999.0.1", True), ("0.0.1", False)]:
            response = json.dumps([{"version": {"latest": version}}])
            with patch.object(u, "brew", return_value=response) as brew:
                u.update(self.tap, check)
                brew.assert_called_once_with("livecheck", "--cask", "--json", "dotfiles/ci/ghostty-linux")
            self.assertEqual(self.real.read_text(), self.text)
            self.assertEqual(self.tap.read_text(), self.text)

    def test_invalid_version(self):
        for value in ["v2.0", "1.2.0-rc", "1.0\n", "2.0;true"]:
            with self.assertRaises(ValueError):
                u.version_key(value)

    def test_partial_failure_checks_every_package_and_fails_run(self):
        casks = self.tap.parent / "Casks"
        casks.mkdir()
        self.real.with_name("another.rb").write_text(self.text)
        with patch.object(sys, "argv", ["update_casks.py", str(casks)]), \
             patch.object(u, "brew", return_value=str(casks.parent)), \
             patch.object(u, "update", side_effect=[ValueError(), None]) as update, \
             patch("builtins.print"):
            self.assertEqual(u.main(), 1)
            self.assertEqual(update.call_count, 2)

    def test_only_jellyfin_tracks_previews(self):
        versions = ["2.0.0", "2.1.0-pre2", "2.1.0-pre10", "2.1.0"]
        keys = [u.version_key(v, "jellyfin-desktop-linux") for v in versions]
        self.assertEqual(sorted(keys), keys)
        with self.assertRaises(ValueError):
            u.version_key("2.1.0-pre2", "ghostty-linux")
        data = {"draft": False, "prerelease": True}
        for repo in ["jellyfin/jellyfin-desktop", "another/project"]:
            url = f"https://github.com/{repo}/releases/download/v2.1.0-pre2/app"
            data["assets"] = [{"name": "app", "browser_download_url": url, "digest": "sha256:abc"}]
            with patch.object(u, "download", return_value=json.dumps(data)):
                if repo.startswith("jellyfin/"):
                    self.assertEqual(u.published_digest(url), "sha256:abc")
                else:
                    with self.assertRaises(ValueError):
                        u.published_digest(url)

    def test_livecheck_can_report_errors_with_exit_zero(self):
        with patch.object(u, "brew", return_value='[{"status":"error"}]'), self.assertRaises(ValueError):
            u.update(self.tap, False)
        self.assertEqual(self.real.read_text(), self.text)

    def test_qq_macos_updates_without_linux_bump(self):
        real = u.ROOT / "qq-macos.rb"
        tap = self.tap.parent / real.name
        old = ('cask "qq-macos" do\n  version "7.0.6.1"\n  sha256 "' + "a"*64 +
               '"\n  url "https://old/QQ_v#{version}.dmg"\n  app "QQ.app"\nend\n')
        real.write_text(old)
        tap.write_text(old)
        version = "7.0.7.56224"
        template = "https://qqdl.gtimg.cn/qqfile/QQNT/9.9.39/beta/1b2a616b/QQ_v#{version}.dmg"
        url = template.replace("#{version}", version)
        with patch.object(u, "vendor_release", return_value=(version, url, None, template)), \
             patch.object(u, "brew", side_effect=AssertionError), \
             patch.object(u, "checksum", return_value="b"*64) as checksum:
            u.update(tap, True)
            self.assertEqual(real.read_text(), old)
            checksum.assert_not_called()
            u.update(tap, False)
            checksum.assert_called_once_with(url, None)
        expected = old.replace("7.0.6.1", version).replace("a"*64, "b"*64)
        self.assertEqual(real.read_text(), expected.replace("https://old/QQ_v#{version}.dmg", template))

    def test_only_scratch_version_is_linux_scoped(self):
        digest = "a" * 64
        old = self.text.split('  sha256 "')[1][:64]
        version = self.text.split('  version "')[1].split('"')[0]
        expected = self.text.replace(version, "999.0.0", 1).replace(old, digest)

        def brew(command, *args):
            if command == "livecheck":
                return '[{"version":{"latest":"999.0.0"}}]'
            if command == "info":
                return json.dumps({"casks": [{"url": "https://example.org/test", "sha256": old}]})
            self.assertIn("--version-linux-intel=999.0.0", args)
            self.assertIn(f"--sha256={digest}", args)
            self.assertIn("  on_linux do\n    version ", self.tap.read_text())
            self.tap.write_text(self.tap.read_text().replace(version, "999.0.0", 1).replace(old, digest))

        with patch.object(u, "brew", brew), patch.object(u, "published_digest", return_value=None), \
             patch.object(u, "checksum", return_value=digest):
            u.update(self.tap, False)
        self.assertEqual(self.real.read_text(), expected)

    def test_awesun_standard_cask_update_uses_vendor_digest(self):
        real = u.ROOT / "awesun-linux.rb"
        tap = self.tap.parent / real.name
        text = ('cask "awesun-linux" do\n  version "1.2.3"\n'
                f'  sha256 "{"a" * 64}"\n'
                '  url "https://dw.oray.com/sl/linux/awesun_#{version}_amd64.deb"\nend\n')
        real.write_text(text)
        tap.write_text(text)
        url = "https://dw.oray.com/sl/linux/awesun_2.3.4_amd64.deb"
        release = ("2.3.4", url, "sha256:" + "b" * 64, None)

        def brew(command, *args):
            if command == "info":
                return json.dumps({"casks": [{"url": url, "sha256": "a" * 64}]})
            self.assertEqual(command, "bump-cask-pr")
            tap.write_text(tap.read_text().replace("1.2.3", "2.3.4").replace("a" * 64, "b" * 64))

        with patch.object(u, "vendor_release", return_value=release) as vendor, \
             patch.object(u, "checksum", return_value="b" * 64) as checksum, \
             patch.object(u, "brew", side_effect=brew):
            u.update(tap, True)
            self.assertEqual(real.read_text(), text)
            self.assertEqual(tap.read_text(), text)
            checksum.assert_not_called()
            u.update(tap, False)
        self.assertEqual(vendor.call_count, 2)
        vendor.assert_called_with("awesun-linux", u.download)
        checksum.assert_called_once_with(url, release[2])
        self.assertEqual(real.read_text(), text.replace("1.2.3", "2.3.4").replace("a" * 64, "b" * 64))

    def test_download_integrity(self):
        for status, body, valid in [(b"200", b"payload", True), (b"206", b"part", False),
                                    (b"200", b"<html>", False), (b"200", b"", False)]:
            def download(url, option, path, *args):
                Path(path).write_bytes(body)
                return status

            with patch.object(u, "download", download):
                if valid:
                    for algo in ["sha256", "sha512"]:
                        digest = algo + ":" + hashlib.new(algo, body).hexdigest()
                        self.assertEqual(u.checksum("url", digest), hashlib.sha256(body).hexdigest())
                else:
                    with self.assertRaises(ValueError):
                        u.checksum("url", None)
                with self.assertRaises(ValueError):
                    u.checksum("url", "sha256:" + "0" * 64)

    def test_release_asset_must_match(self):
        url = "https://github.com/org/repo/releases/download/v1.2/app"
        data = {"draft": False, "prerelease": False, "assets": [
            {"name": "app", "browser_download_url": url, "digest": "sha256:abc"}]}
        with patch.object(u, "download", return_value=json.dumps(data)):
            self.assertEqual(u.published_digest(url), "sha256:abc")
            with self.assertRaises(ValueError):
                u.published_digest(url + "-other")

    def test_vscodium_release_digest_and_stable_tag(self):
        url = ("https://github.com/VSCodium/vscodium/releases/download/1.143.17232/"
               "VSCodium-linux-x64-1.143.17232.tar.gz")
        digest = "sha256:" + "a" * 64
        data = {"draft": False, "prerelease": False, "assets": [
            {"name": url.rsplit("/", 1)[1], "browser_download_url": url, "digest": digest}]}
        with patch.object(u, "download", return_value=json.dumps(data)) as fetch:
            self.assertEqual(u.published_digest(url), digest)
            fetch.assert_called_once_with(
                "https://api.github.com/repos/VSCodium/vscodium/releases/tags/1.143.17232")
        data["prerelease"] = True
        with patch.object(u, "download", return_value=json.dumps(data)), self.assertRaises(ValueError):
            u.published_digest(url)

    def test_reject_unexpected_brew_changes(self):
        def brew(command, *args):
            if command == "livecheck":
                return '[{"version":{"latest":"999.0.0"}}]'
            if command == "info":
                return json.dumps({"casks": [{"url": "https://example.org/test", "sha256": "a" * 64}]})
            self.assertEqual(command, "bump-cask-pr")
            self.assertIn("--write-only", args)
            self.tap.write_text(self.text + "# unrelated change\n")

        with patch.object(u, "brew", brew), patch.object(u, "published_digest", return_value=None), \
             patch.object(u, "checksum", return_value="b" * 64), self.assertRaises(ValueError):
            u.update(self.tap, False)
        self.assertEqual(self.real.read_text(), self.text)

    def test_mozilla_matches_exact_artifact(self):
        path = "linux-x86_64/zh-CN/firefox-4.0.tar.xz"
        url = "https://download-installer.cdn.mozilla.net/pub/firefox/releases/4.0/" + path
        sums = f"{'a'*128}  {path}.asc\n{'b'*128}  {path}\n"
        with patch.object(u, "download", return_value=sums.encode()):
            self.assertEqual(u.published_digest(url), "sha512:" + "b" * 128)


    def test_all_casks_have_a_source(self):
        for path in Path(__file__).resolve().parents[2].glob("Casks/*.rb"):
            self.assertNotEqual(path.stem in u.VENDORS, "livecheck do" in path.read_text(), path.name)
            if path.stem.endswith("-linux"):
                self.assertNotEqual(u.linux_copy(path.read_text()), path.read_text(), path.name)
