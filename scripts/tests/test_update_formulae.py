import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import update_formulae as m


def release(name, version, prefix):
    return {"tag_name": prefix + version, "draft": False, "prerelease": False,
            "assets": [{"name": url.rsplit("/", 1)[1], "browser_download_url": url,
                        "digest": "sha256:" + "a" * 64} for url in m.urls(name, version)]}


class FormulaUpdates(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)

    def copy(self, name):
        path = Path(self.temp.name) / (name + ".rb")
        path.write_text((m.ROOT / path.name).read_text())
        return path

    def test_github_sources_are_strict_and_kanata_ignores_other_tags(self):
        good = release("kanata-controller", "0.2.0", "kanata-controller-v")
        unrelated = release("kanata-controller", "9.0.0", "kanata-controller-v")
        unrelated["tag_name"] = "v9.0.0"
        preview = release("kanata-controller", "1.0.0", "kanata-controller-v")
        preview["prerelease"] = True
        with patch.object(m, "download", return_value=json.dumps([unrelated, preview, good])):
            version, artifacts = m.latest("kanata-controller")
        self.assertEqual(version, "0.2.0")
        self.assertEqual(len(artifacts), 3)
        self.assertTrue(artifacts[-1][0].endswith("/LICENSE"))
        good["assets"][-1]["digest"] = None
        with patch.object(m, "download", return_value=json.dumps([good])), self.assertRaises(ValueError):
            m.latest("kanata-controller")

    def test_clash_rejects_noncanonical_asset_and_prerelease(self):
        good = release("clash-party-linux", "2.1.0", "v")
        good["assets"][0]["browser_download_url"] = "https://example.com/file"
        with patch.object(m, "download", return_value=json.dumps(good)), self.assertRaises(ValueError):
            m.latest("clash-party-linux")
        good["prerelease"] = True
        with patch.object(m, "download", return_value=json.dumps(good)), self.assertRaises(ValueError):
            m.latest("clash-party-linux")

    def test_racket_stable_and_digest_row(self):
        filename = "racket-9.5-x86_64-linux-buster-cs.sh"
        page = f'<tr><td><a href="installers/{filename}">installer</a></td><td><span class="checksum">{"b"*64}</span></td></tr>'
        with patch.object(m, "download", side_effect=[b'((recent "9.6") (stable "9.5"))', page.encode()]):
            version, artifacts = m.latest("racket-linux")
        self.assertEqual(version, "9.5")
        self.assertEqual(artifacts, [(m.urls("racket-linux", "9.5")[0], "sha256:" + "b"*64)])

    def test_updates_all_assets_only_after_all_checks_succeed(self):
        for name, version in (("clash-party-linux", "9.0.0"), ("racket-linux", "99.0"), ("kanata-controller", "9.0.0")):
            with self.subTest(name=name):
                path = self.copy(name)
                original = path.read_text()
                artifacts = [(url, "sha256:" + "a"*64) for url in m.urls(name, version)]
                with patch.object(m, "latest", return_value=(version, artifacts)), \
                     patch.object(m, "checksum", return_value="a"*64) as check:
                    m.update(path, True)
                    check.assert_not_called()
                    self.assertEqual(original, path.read_text())
                    m.update(path, False)
                    self.assertEqual(check.call_count, len(artifacts))
                for url, _ in artifacts:
                    self.assertIn(url, path.read_text())
                self.assertEqual(path.read_text().count("a"*64), len(artifacts))
                path.write_text(original)
                with patch.object(m, "latest", return_value=(version, artifacts)), \
                     patch.object(m, "checksum", side_effect=ValueError("mismatch")), self.assertRaises(ValueError):
                    m.update(path, False)
                self.assertEqual(path.read_text(), original)

    def test_rejects_unexpected_formula_and_digest_drift(self):
        path = self.copy("kanata-controller")
        original = path.read_text()
        path.write_text(original.replace("/LICENSE", "/OTHER"))
        with self.assertRaises(ValueError):
            m.update(path, True)
        path.write_text(original)
        artifacts = [(url, "sha256:" + "a"*64) for url in m.urls("kanata-controller", "0.1.0")]
        with patch.object(m, "latest", return_value=("0.1.0", artifacts)), self.assertRaises(ValueError):
            m.update(path, True)

    def test_main_checks_every_formula_on_failure(self):
        with patch.object(sys, "argv", ["update_formulae.py", "--check"]), \
             patch.object(m, "update", side_effect=[ValueError("bad"), None, ValueError("bad")]) as update, \
             patch("builtins.print"), self.assertRaisesRegex(SystemExit, "2 of 3"):
            m.main()
        self.assertEqual([call.args[0].stem for call in update.call_args_list], list(m.NAMES))


if __name__ == "__main__":
    unittest.main()
