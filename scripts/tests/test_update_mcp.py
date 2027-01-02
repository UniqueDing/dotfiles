import base64
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import update_mcp as m


class McpUpdates(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name) / "firefox-mcp.rb"
        self.original = '  url "old"\n  version "1.0.0"\n  sha256 "' + "0"*64 + '"\n'
        self.path.write_text(self.original)

    def test_npm_release_integrity_and_origin(self):
        url = "https://registry.npmjs.org/@mozilla/firefox-mcp/-/firefox-mcp-1.1.0.tgz"
        data = {"name": "@mozilla/firefox-mcp", "version": "1.1.0",
                "dist": {"tarball": url, "integrity": "sha512-" + base64.b64encode(b"a"*64).decode()}}
        with patch.object(m, "download", return_value=json.dumps(data)), \
             patch.object(m, "checksum", return_value="b"*64) as checksum:
            m.update(self.path, True)
            checksum.assert_not_called()
            self.assertEqual(self.path.read_text(), self.original)
            m.update(self.path, False)
            checksum.assert_called_once_with(url, "sha512:" + "61"*64)
            self.assertIn('version "1.1.0"', self.path.read_text())
            self.assertIn(url, self.path.read_text())
            self.assertIn("b"*64, self.path.read_text())
        data["dist"]["tarball"] = "https://example.org/other.tgz"
        with patch.object(m, "download", return_value=json.dumps(data)), self.assertRaises(ValueError):
            m.update(self.path, False)

    def test_upgrade_drops_old_bottles_and_revision(self):
        self.path.write_text(self.original + '  revision 1\n\n  bottle do\n    root_url "old"\n  end\n\n  def install\n')
        with patch.object(m, "latest", return_value=("1.1.0", "url", "sha256:valid")), \
             patch.object(m, "checksum", return_value="b"*64):
            m.update(self.path, False)
        updated = self.path.read_text()
        self.assertNotIn("bottle do", updated)
        self.assertNotIn("revision ", updated)
        self.assertIn("def install", updated)

    def test_pypi_keeps_existing_artifact_type(self):
        files = [{"filename": "basic_memory-1.2.3" + suffix, "yanked": False,
                  "url": "https://files.pythonhosted.org/packages/aa/bb/basic_memory-1.2.3" + suffix,
                  "digests": {"sha256": "b"*64}} for suffix in [".tar.gz", "-py3-none-any.whl"]]
        data = {"info": {"version": "1.2.3"}, "urls": files}
        with patch.object(m, "download", return_value=json.dumps(data)):
            for item in files:
                self.assertEqual(m.latest("basic-memory", item["url"])[1], item["url"])

    def test_computer_use_updates_every_native_asset_from_the_same_release(self):
        assets = []
        text = self.original
        for arch in ("x86_64", "aarch64"):
            for suffix in ("", "-cosmic", "-indicator"):
                name = f"computer-use-linux{suffix}-{arch}-unknown-linux-gnu"
                text += f'    "{name}" => "' + "a"*64 + '",\n'
                assets.append({"name": name, "digest": "sha256:" + "b"*64,
                               "browser_download_url": "https://github.com/agent-sh/computer-use-linux/releases/download/v1.2.3/" + name})
        release = {"tag_name": "v1.2.3", "draft": False, "prerelease": False, "assets": assets}
        with patch.object(m, "download", return_value=json.dumps(release)):
            self.assertEqual(m.computer_assets(text, "1.2.3").count("b"*64), 6)
        assets[-1]["browser_download_url"] = "https://example.org/other"
        with patch.object(m, "download", return_value=json.dumps(release)), self.assertRaises(ValueError):
            m.computer_assets(text, "1.2.3")
        assets.pop()
        with patch.object(m, "download", return_value=json.dumps(release)), self.assertRaises(ValueError):
            m.computer_assets(text, "1.2.3")

    def test_unscoped_npm_release_and_failed_checks_leave_pins_intact(self):
        boxes = self.path.with_name("boxes-mcp.rb")
        boxes.write_text(self.original)
        url = "https://registry.npmjs.org/boxes-mcp/-/boxes-mcp-2.1.0.tgz"
        data = {"name": "boxes-mcp", "version": "2.1.0",
                "dist": {"tarball": url, "integrity": "sha512-" + base64.b64encode(b"a"*64).decode()}}
        with patch.object(m, "download", return_value=json.dumps(data)) as download, \
             patch.object(m, "checksum", return_value="b"*64) as checksum:
            m.update(boxes, False)
            download.assert_called_once_with("https://registry.npmjs.org/boxes-mcp/latest")
            checksum.assert_called_once_with(url, "sha512:" + "61"*64)
        self.assertIn(url, boxes.read_text())
        self.assertIn('version "2.1.0"', boxes.read_text())
        self.assertIn("b"*64, boxes.read_text())
        with patch.object(m, "latest", return_value=("2.0.0", "url", "sha256:invalid")), \
             patch.object(m, "checksum", side_effect=ValueError), self.assertRaises(ValueError):
            m.update(self.path, False)
        self.assertEqual(self.path.read_text(), self.original)

    def test_failure_count_includes_each_package_once(self):
        with patch.object(sys, "argv", ["update_mcp.py", "--check"]), \
             patch.object(m, "update", side_effect=ValueError) as update, \
             patch("builtins.print"), self.assertRaisesRegex(SystemExit, "6 of 6 MCP source checks failed"):
            m.main()
        self.assertEqual(update.call_count, len(m.NPM) + 1)
        self.assertEqual(sum(call.args[0].stem == "boxes-mcp" for call in update.call_args_list), 1)

        failures = [ValueError()] * len(m.NPM) + [None]
        with patch.object(sys, "argv", ["update_mcp.py", "--check"]), \
             patch.object(m, "update", side_effect=failures) as update, \
             patch("builtins.print"), self.assertRaisesRegex(SystemExit, "5 of 6 MCP source checks failed"):
            m.main()
        self.assertEqual(update.call_count, len(m.NPM) + 1)
