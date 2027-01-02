import hashlib
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import update_fcitx as u


def formula(revision=""):
    return (
        'class Fcitx5 < Formula\n'
        f'  url "{u.BASE}/fcitx5/fcitx5-5.1.25.tar.zst"\n'
        '  version "5.1.25"\n'
        f'  sha256 "{"a" * 64}"\n'
        f'{revision}'
        '\n  bottle do\n    sha256 x86_64_linux: "abc"\n  end\n\n'
        '  resource "xcb-imdkit" do\n'
        f'    url "{u.BASE}/xcb-imdkit/xcb-imdkit-1.0.11.tar.zst"\n'
        f'    sha256 "{"b" * 64}"\n  end\n'
        '  resource "fcitx5-rime" do\n'
        f'    url "{u.BASE}/fcitx5-rime/fcitx5-rime-5.1.17.tar.zst"\n'
        f'    sha256 "{"c" * 64}"\n  end\n'
        '  resource "rime-prelude" do\n    version "snapshot"\n  end\nend\n'
    )


def plugin_formula(name, version, revision=""):
    return (
        f'class Plugin < Formula\n  url "{u.BASE}/{name}/{name}-{version}.tar.zst"\n'
        f'  version "{version}"\n  sha256 "{"e" * 64}"\n{revision}'
        '\n  bottle do\n    sha256 x86_64_linux: "abc"\n  end\n\nend\n'
    )


class UpdateTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = Path(temp.name) / "fcitx5.rb"
        self.text = formula()
        self.path.write_text(self.text)
        self.versions = dict(fcitx5="5.1.25", **{"xcb-imdkit": "1.0.11", "fcitx5-rime": "5.1.17"})

    def run_update(self, check=False):
        with patch.object(u, "latest", side_effect=lambda name: self.versions[name]), \
             patch.object(u, "verified_checksum", return_value="d" * 64) as verify:
            u.update(self.path, check)
            return verify

    def test_check_noop_and_downgrade(self):
        self.run_update().assert_not_called()
        self.versions["fcitx5"] = "5.1.24"
        self.run_update().assert_not_called()
        self.versions["fcitx5"] = "5.2.0"
        self.run_update(check=True).assert_not_called()
        self.assertEqual(self.path.read_text(), self.text)

    def test_core_and_resource_update(self):
        self.versions.update(fcitx5="5.2.0", **{"fcitx5-rime": "5.1.18"})
        verify = self.run_update()
        self.assertEqual(verify.call_count, 2)
        text = self.path.read_text()
        self.assertIn("fcitx5-5.2.0.tar.zst", text)
        self.assertIn('  version "5.2.0"', text)
        self.assertIn("fcitx5-rime-5.1.18.tar.zst", text)
        self.assertNotIn("bottle do", text)
        self.assertIn('    version "snapshot"', text)
        self.assertNotIn("  revision ", text)

    def test_resource_revision_and_core_reset(self):
        for old, expected in [("", "1"), ("  revision 4\n", "5")]:
            self.path.write_text(formula(old))
            self.versions["xcb-imdkit"] = "1.0.12"
            self.run_update()
            self.assertIn(f"  revision {expected}\n", self.path.read_text())
        self.path.write_text(formula("  revision 4\n"))
        self.versions["fcitx5"] = "5.2.0"
        self.run_update()
        self.assertNotIn("  revision ", self.path.read_text())

    def test_failure_does_not_write(self):
        self.versions.update(fcitx5="5.2.0", **{"xcb-imdkit": "1.0.12"})
        with patch.object(u, "latest", side_effect=lambda name: self.versions[name]), \
             patch.object(u, "verified_checksum", side_effect=["d" * 64, ValueError("bad signature")]), \
             self.assertRaises(ValueError):
            u.update(self.path)
        self.assertEqual(self.path.read_text(), self.text)

    def test_verify_signature_and_bad_signature(self):
        def download(url, option, path, *args):
            Path(path).write_bytes(b"signature" if url.endswith(".sig") else b"payload")
            return b"200"
        good = subprocess.CompletedProcess([], 0, f"[GNUPG:] VALIDSIG {u.SIGNER} rest\n", "")
        bad = subprocess.CompletedProcess([], 0, "[GNUPG:] VALIDSIG BAD rest\n", "")
        with patch.object(u, "download", side_effect=download), \
             patch.object(u.subprocess, "run", return_value=good) as run:
            self.assertEqual(u.verified_checksum("fcitx5", "5.2.0"), hashlib.sha256(b"payload").hexdigest())
            self.assertIn(str(u.KEYRING), run.call_args.args[0])
        with patch.object(u, "download", side_effect=download), \
             patch.object(u.subprocess, "run", return_value=bad), self.assertRaises(ValueError):
            u.verified_checksum("fcitx5", "5.2.0")
        with patch.object(u, "download", side_effect=download), \
             patch.object(u.subprocess, "run", side_effect=subprocess.CalledProcessError(1, "gpgv")), \
             self.assertRaises(subprocess.CalledProcessError):
            u.verified_checksum("fcitx5", "5.2.0")

    def test_numeric_tags(self):
        tags = [{"name": name} for name in ("5.1.9", "5.1.25", "5.2.0-rc1", "v9.0.0", "5.1.17")]
        with patch.object(u, "download", return_value=json.dumps(tags).encode()) as download:
            self.assertEqual(u.latest("fcitx5"), "5.1.25")
            download.assert_called_once_with("https://api.github.com/repos/fcitx/fcitx5/tags?per_page=100&page=1")

    def test_plugins_update_independently_and_strip_bottles(self):
        paths = [(name, self.path.parent / f"{name}.rb") for name in u.PLUGINS]
        originals = {}
        for name, path in paths:
            originals[name] = plugin_formula(name, "5.1.0", "  revision 2\n")
            path.write_text(originals[name])
        self.versions.update({"fcitx5-gtk": "5.2.0", "fcitx5-qt": "5.1.0"})
        with patch.object(u, "latest", side_effect=lambda name: self.versions[name]), \
             patch.object(u, "verified_checksum", return_value="d" * 64) as verify:
            u.update(self.path, plugin_paths=paths)
        verify.assert_called_once_with("fcitx5-gtk", "5.2.0")
        gtk = paths[0][1].read_text()
        self.assertIn("fcitx5-gtk-5.2.0.tar.zst", gtk)
        self.assertIn('  version "5.2.0"', gtk)
        self.assertIn('  sha256 "' + "d" * 64 + '"', gtk)
        self.assertNotIn("bottle do", gtk)
        self.assertNotIn("  revision ", gtk)
        self.assertEqual(paths[1][1].read_text(), originals["fcitx5-qt"])
        self.assertEqual(self.path.read_text(), self.text)

    def test_plugins_check_and_verification_failure_do_not_write(self):
        paths = [(name, self.path.parent / f"{name}.rb") for name in u.PLUGINS]
        for name, path in paths:
            path.write_text(plugin_formula(name, "5.1.0"))
        originals = {path: path.read_text() for _, path in paths}
        originals[self.path] = self.text
        self.versions.update({"fcitx5": "5.2.0", "fcitx5-gtk": "5.2.0", "fcitx5-qt": "5.2.0"})
        with patch.object(u, "latest", side_effect=lambda name: self.versions[name]), \
             patch.object(u, "verified_checksum") as verify:
            u.update(self.path, check=True, plugin_paths=paths)
            verify.assert_not_called()
        with patch.object(u, "latest", side_effect=lambda name: self.versions[name]), \
             patch.object(u, "verified_checksum", side_effect=["d" * 64, "d" * 64, ValueError("bad signature")]), \
             self.assertRaises(ValueError):
            u.update(self.path, plugin_paths=paths)
        for path, original in originals.items():
            self.assertEqual(path.read_text(), original)

    def test_plugin_url_version_mismatch_fails(self):
        path = self.path.parent / "fcitx5-gtk.rb"
        text = plugin_formula("fcitx5-gtk", "5.1.0").replace('version "5.1.0"', 'version "5.0.0"')
        path.write_text(text)
        with self.assertRaisesRegex(ValueError, "URL/version mismatch"):
            u.update(self.path, check=True, plugin_paths=[("fcitx5-gtk", path)])
        self.assertEqual(path.read_text(), text)

    def test_main_includes_plugins_in_check_mode(self):
        with patch.object(sys, "argv", ["update_fcitx.py", "--check"]), \
             patch.object(u, "update") as update:
            self.assertEqual(u.main(), 0)
        update.assert_called_once_with(
            u.FORMULA, True, [(name, u.ROOT / f"Formula/{name}.rb") for name in u.PLUGINS]
        )


if __name__ == "__main__":
    unittest.main()
