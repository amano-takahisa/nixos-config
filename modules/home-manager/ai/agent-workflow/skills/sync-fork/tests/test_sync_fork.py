"""End-to-end checks using only disposable repositories and local remotes."""

import json
import os
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "scripts/sync_fork.py"


class SyncTest(unittest.TestCase):
    def command(self, *args, fail=False):
        r = subprocess.run(
            args,
            check=False,
            cwd=self.repo,
            env=self.env,
            text=True,
            capture_output=True,
        )
        self.assertEqual(r.returncode != 0, fail, r.stdout + r.stderr)
        return r.stdout + r.stderr

    def git(self, *args):
        return self.command("git", *args).strip()

    def sync(self, *args, fail=False):
        return self.command(sys.executable, SCRIPT, *args, fail=fail)

    def commit(self, name, value):
        (self.repo / name).write_text(value + "\n")
        self.git("add", name)
        self.git("commit", "-m", name)

    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.repo = Path(temp.name) / "repo"
        self.repo.mkdir()
        self.env = dict(
            os.environ,
            TMPDIR=temp.name,
            GIT_CONFIG_GLOBAL=os.devnull,
            GIT_CONFIG_NOSYSTEM="1",
            GIT_AUTHOR_NAME="Test",
            GIT_AUTHOR_EMAIL="test@example.com",
            GIT_COMMITTER_NAME="Test",
            GIT_COMMITTER_EMAIL="test@example.com",
        )
        self.git("init", "-b", "main")
        self.commit("base", "original")
        for remote in ("origin", "upstream"):
            path = Path(temp.name) / remote
            self.git("init", "--bare", path)
            self.git("remote", "add", remote, path)
            self.git("push", remote, "main")
        for name in ("one", "two"):
            self.git("switch", "-c", "feat/" + name, "main")
            self.commit(name, name)
            self.git("push", "origin", "HEAD")
        self.git("switch", "main")
        self.sync(
            "init",
            "--feature",
            "feat/two",
            "--feature",
            "feat/one",
            "--verify",
            "test -f one",
            "--trailer",
            "Example-Feature",
        )

    def prepare(self, *args):
        output = self.sync("prepare", *args)
        self.plan = Path(output.split("Plan: ")[1].splitlines()[0])
        return json.loads(self.plan.read_text())

    def verify(self):
        return self.sync("verify", self.plan).split("Review ID: ")[1].splitlines()[0]

    def publish(self):
        self.sync("push", self.plan, "--approved", self.verify())

    def advance(self):
        self.git("switch", "--detach", "main")
        self.commit("change", "new")
        self.git("push", "upstream", "HEAD:main")
        self.git("switch", "main")

    def test_sync(self):
        self.prepare()
        self.publish()
        self.assertIn("Already synchronized", self.sync("prepare"))
        self.advance()
        plan = self.prepare()
        for name in ("feat/one", "feat/two"):
            self.assertEqual(plan["new"][name], plan["old"][name])
        self.publish()
        self.assertEqual(
            self.git("rev-parse", "origin/main"), self.git("rev-parse", "upstream/main")
        )
        self.assertEqual(
            self.git("show", "origin/personal:.github/personal-features.txt"),
            "feat/two\nfeat/one",
        )
        self.assertEqual(
            self.git(
                "log", "--first-parent", "--format=%s", "origin/main..origin/personal"
            ).splitlines(),
            ["Record fork feature order", "Merge feat/one", "Merge feat/two"],
        )
        self.assertIn("Already synchronized", self.sync("prepare"))
        plan = self.prepare("--rebase", "feat/one")
        self.assertNotEqual(plan["new"]["feat/one"], plan["old"]["feat/one"])
        self.assertEqual(plan["new"]["feat/two"], plan["old"]["feat/two"])
        self.publish()
        self.assertEqual(self.git("rev-parse", "feat/one"), plan["old"]["feat/one"])

    def test_approval_and_race(self):
        self.prepare()
        self.sync("push", self.plan, "--approved", "invalid", fail=True)
        token = self.verify()
        self.sync("push", self.plan, "--approved", "invalid", fail=True)
        self.git("push", "origin", "main:personal")
        self.sync("push", self.plan, "--approved", token, fail=True)
        self.assertEqual(
            self.git("rev-parse", "origin/personal"), self.git("rev-parse", "main")
        )

    def test_failed_verification(self):
        config = self.repo / ".git/sync-fork.json"
        config.write_text(
            json.dumps(dict(json.loads(config.read_text()), verify=["false"]))
        )
        self.prepare()
        self.sync("verify", self.plan, fail=True)
        self.assertFalse(self.plan.with_suffix(".verified").exists())

    def test_dirty_worktree(self):
        other = self.repo.parent / "other"
        self.git("worktree", "add", other, "feat/one")
        (other / "file").touch()
        self.assertIn("Dirty worktree", self.sync("prepare", fail=True))

    def test_conflict(self):
        self.git("switch", "--detach", "main")
        self.commit("one", "upstream")
        self.git("push", "upstream", "HEAD:main")
        self.git("switch", "main")
        self.assertIn("Merging feat/one", self.sync("prepare", fail=True))
        output = self.sync("prepare", "--rebase", "feat/one", fail=True)
        work = Path(output.split("Worktree: ")[1].splitlines()[0])
        (work / "one").write_text("both\n")
        self.git("-C", work, "add", "one")
        self.git("-C", work, "-c", "core.editor=true", "rebase", "--continue")
        tip = self.git("-C", work, "rev-parse", "HEAD")
        self.prepare("--tip", "feat/one=" + tip)
        self.publish()
        self.assertEqual(self.git("show", "origin/personal:one"), "both")

    def test_local_feature_bootstrap(self):
        self.git("push", "origin", ":feat/one")
        plan = self.prepare()
        self.assertIsNone(plan["old"]["feat/one"])
        self.publish()
        self.assertEqual(
            self.git("rev-parse", "origin/feat/one"), self.git("rev-parse", "feat/one")
        )

    def test_tampered_plan(self):
        plan = self.prepare()
        token = self.verify()
        plan["new"]["feat/one"] = plan["new"]["feat/two"]
        self.plan.write_text(json.dumps(plan))
        self.sync("push", self.plan, "--approved", token, fail=True)
        self.assertEqual(self.git("ls-remote", "origin", "refs/heads/personal"), "")

    def test_upstream_removal_requires_review(self):
        self.prepare()
        self.publish()
        self.git("push", "upstream", "feat/one:main")
        self.assertIn("Already upstream", self.sync("prepare", fail=True))
