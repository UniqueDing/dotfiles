import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import mcp_bottles as bottles
import update_mcp


class FcitxPluginTests(unittest.TestCase):
    def test_linux_plugin_bottles_publish_together_and_rebuild_independently(self):
        root = "https://github.com/UniqueDing/dotfiles/releases/download/mcp-bottles-123-1"
        plugins = ("fcitx5-gtk", "fcitx5-qt")
        with tempfile.TemporaryDirectory() as tmp:
            directory = Path(tmp)
            for _, names in bottles.TARGETS.values():
                for name in names:
                    path = directory / f"{name}.rb"
                    source = bottles.strip_bottle((bottles.FORMULAE / path.name).read_text())
                    if name not in plugins:
                        path.write_text(f"  bottle do\n{bottles.marker(source)}\n  end\n\n" + source)
                        continue
                    path.write_text(source)
                    version = bottles.package_version(source)
                    filename = f"{name}-{version}.x86_64_linux.bottle.tar.gz"
                    payload = name.encode()
                    (directory / filename).write_bytes(payload)
                    item = {"filename": filename, "sha256": hashlib.sha256(payload).hexdigest()}
                    record = {"formula": {"name": name, "pkg_version": version},
                              "bottle": {"cellar": "any", "rebuild": 0, "root_url": root,
                                         "tags": {"x86_64_linux": item}}}
                    (directory / f"{name}.bottle.json").write_text(
                        json.dumps({f"uniqueding/dotfiles/{name}": record}))
            with patch.object(bottles, "FORMULAE", directory):
                jobs = bottles.plan()
                self.assertEqual(jobs, [{"runner": "ubuntu-24.04", "tag": "x86_64_linux",
                                         "names": " ".join(plugins)}])
                bottles.publish(directory, root, jobs)
                self.assertEqual(bottles.plan(), [])
                path = directory / "fcitx5-qt.rb"
                path.write_text(path.read_text() + "\n")
                self.assertEqual(bottles.plan(), [dict(jobs[0], names="fcitx5-qt")])


class BottleTests(unittest.TestCase):
    root = "https://github.com/UniqueDing/dotfiles/releases/download/mcp-bottles-123-1"

    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.directory = Path(tmp.name)
        self.formula = self.directory / "firefox-mcp.rb"
        self.source = 'class FirefoxMcp < Formula\n  version "1.2.3"\n  revision 2\n\n  def install\n  end\nend\n'
        self.formula.write_text(self.source)
        self.enterContext(patch.object(bottles, "FORMULAE", self.directory))
        self.enterContext(patch.object(bottles, "TARGETS", {
            runner: (tag, ("firefox-mcp",)) for runner, (tag, _) in bottles.TARGETS.items()
        }))
        self.jobs = bottles.plan()

    def fixture(self, job, cellar="any", version="1.2.3_2"):
        tag = job["tag"]
        filename = f"firefox-mcp-{version}.{tag}.bottle.tar.gz"
        file = self.directory / filename
        file.write_bytes(tag.encode())
        item = {"filename": filename, "sha256": hashlib.sha256(file.read_bytes()).hexdigest()}
        data = {"uniqueding/dotfiles/firefox-mcp": {
            "formula": {"name": "firefox-mcp", "pkg_version": version},
            "bottle": {"cellar": cellar, "rebuild": 0, "root_url": self.root, "tags": {tag: item}},
        }}
        (self.directory / f"{tag}.bottle.json").write_text(json.dumps(data))
        return file

    def test_version_and_both_bottles_are_ready_in_one_change(self):
        old = self.source.replace('  version', '  url "old"\n  sha256 "' + '0'*64 + '"\n  version')
        self.formula.write_text(old)
        for job in self.jobs:
            self.fixture(job)
        bottles.publish(self.directory, self.root, self.jobs)
        self.assertEqual(bottles.plan(), [])
        with patch.object(update_mcp, "latest", return_value=("1.2.4", "new", "digest")), \
             patch.object(update_mcp, "checksum", return_value="1"*64):
            update_mcp.update(self.formula, False)
        self.assertEqual(bottles.plan(), self.jobs)
        for artifact in self.directory.glob("*.tar.gz"):
            artifact.unlink()
        self.root = self.root.replace("123-1", "124-1")
        for job in self.jobs:
            self.fixture(job, version="1.2.4")
        bottles.publish(self.directory, self.root, self.jobs)
        combined = self.formula.read_text()
        self.assertIn('version "1.2.4"', combined)
        self.assertIn(self.root, combined)
        self.assertNotIn("revision 2", combined)
        self.assertEqual(combined.count("  bottle do"), 1)
        self.assertEqual(bottles.plan(), [])

    def test_source_change_requires_new_bottles_but_metadata_merge_does_not(self):
        self.fixture(self.jobs[0], "/home/linuxbrew/.linuxbrew/Cellar")
        self.fixture(self.jobs[1], "any_skip_relocation")
        bottles.publish(self.directory, self.root, self.jobs)
        text = self.formula.read_text()
        self.assertIn("sha256 x86_64_linux:", text)
        self.assertIn("sha256 cellar: :any_skip_relocation, arm64_tahoe:", text)
        self.assertEqual(bottles.strip_bottle(text), self.source)
        self.assertEqual(bottles.plan(), [])
        self.assertEqual(bottles.plan(True), self.jobs)
        self.formula.write_text(text.replace("revision 2", "revision 3"))
        self.assertEqual(bottles.plan(), self.jobs)

    def test_incomplete_or_corrupt_artifacts_are_not_published(self):
        file = self.fixture(self.jobs[0])
        with self.assertRaisesRegex(ValueError, "incomplete"):
            bottles.publish(self.directory, self.root, self.jobs)
        self.fixture(self.jobs[1])
        file.write_bytes(b"changed")
        with self.assertRaisesRegex(ValueError, "checksum"):
            bottles.publish(self.directory, self.root, self.jobs)
        self.assertEqual(self.formula.read_text(), self.source)

    def test_reject_wrong_release_and_cellar(self):
        self.fixture(self.jobs[0], "/tmp/other")
        with self.assertRaisesRegex(ValueError, "wrong version"):
            bottles.publish(self.directory, self.root + "2", self.jobs)
        with self.assertRaisesRegex(ValueError, "cellar"):
            bottles.publish(self.directory, self.root, self.jobs)
