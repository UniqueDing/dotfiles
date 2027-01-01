import json
import os
from pathlib import Path
import subprocess
import tempfile
import unittest


SCRIPT = Path(__file__).resolve().parents[1] / "merge_brew_pr.sh"


class MergeGuard(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        gh = self.root / "gh"
        gh.write_text("""#!/bin/bash
case "$2" in
  */pulls/2) echo "$PR_JSON" ;;
  */git/commits/*) echo "$TREE" ;;
  */git/ref/heads/master) echo "$MASTER" ;;
  --method)
    [[ "$*" == "api --method PUT repos/example/dots/pulls/2/merge -f sha=$PR_HEAD -f merge_method=squash" ]] || exit 2
    touch merged
    echo '{"merged":true}' ;;
  *) exit 2 ;;
esac
""")
        gh.chmod(0o755)
        self.pr = dict(state="open", draft=False, user={"login": "github-actions[bot]"},
                       head=dict(repo={"full_name": "example/dots"}, ref="automation/linux-casks", sha="a"*40),
                       base=dict(ref="master", sha="b"*40))

    def check_merge(self, allowed, **overrides):
        env = dict(os.environ, PATH=f"{self.root}:{os.environ['PATH']}", PR_NUMBER="2",
                   GITHUB_REPOSITORY="example/dots", PR_HEAD="a"*40, GITHUB_SHA="b"*40,
                   EXPECTED_TREE="c"*40, PR_JSON=json.dumps(self.pr), MASTER="b"*40, TREE="c"*40)
        env.update(overrides)
        result = subprocess.run(["bash", SCRIPT, self.pr["head"]["ref"]], cwd=self.root,
                                env=env, capture_output=True)
        self.assertEqual(result.returncode == 0, allowed, result.stderr)
        self.assertEqual((self.root / "merged").exists(), allowed)

    def test_generated_update(self):
        self.check_merge(True)

    def test_rejects_legacy_bottles_branch(self):
        self.pr["head"]["ref"] = "automation/mcp-bottles"
        self.check_merge(False)

    def test_stale_or_unrelated_pr(self):
        self.check_merge(False, MASTER="d"*40)
        self.check_merge(False, TREE="d"*40)
        self.check_merge(False, PR_HEAD="d"*40)
        self.check_merge(False, GITHUB_REPOSITORY="someone/fork")
        self.pr["user"]["login"] = "someone"
        self.check_merge(False)
