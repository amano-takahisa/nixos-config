"""Prepare fork updates in detached worktrees. Publish only reviewed object IDs."""

import argparse
import hashlib
import json
import re
import shlex
import subprocess
import tempfile
from pathlib import Path

LIST = ".github/personal-features.txt"
PERSONAL = "personal"


def require(ok, message):
    if not ok:
        raise SystemExit(message)


def git(*args, cwd=None):
    try:
        return subprocess.check_output(["git", *args], cwd=cwd, text=True).rstrip("\n")
    except subprocess.CalledProcessError as error:
        if error.output:
            print(error.output)
        raise


def ancestor(a, b):
    result = subprocess.run(["git", "merge-base", "--is-ancestor", a, b], check=False)
    if result.returncode != 1:
        result.check_returncode()
    return result.returncode == 0


def features(lines):
    names = [line for line in lines if line]
    require(len(names) == len(set(names)), "Duplicate feature")
    for name in names:
        require(name.startswith("feat/"), f"Invalid feature: {name}")
        git("check-ref-format", "refs/heads/" + name)
    return names


def manifest(oid):
    return features(git("show", f"{oid}:{LIST}").splitlines())


def clean(path):
    require(not git("status", "--porcelain", cwd=path), f"Dirty worktree: {path}")
    for marker in (
        "MERGE_HEAD",
        "CHERRY_PICK_HEAD",
        "rebase-merge",
        "rebase-apply",
        "sequencer",
    ):
        require(
            not Path(
                git(
                    "rev-parse",
                    "--path-format=absolute",
                    "--git-path",
                    marker,
                    cwd=path,
                )
            ).exists(),
            f"Unfinished {marker} in {path}",
        )


def snapshot(config):
    clean(".")
    url = git("remote", "get-url", "--push", "--all", "origin")
    require(
        url == config["origin"] == git("remote", "get-url", "origin"),
        "Unexpected origin push destination",
    )
    require(
        config["upstream"] == git("remote", "get-url", "upstream"),
        "Unexpected upstream",
    )
    for remote in ("origin", "upstream"):
        git(
            "fetch",
            "--prune",
            "--no-tags",
            remote,
            f"+refs/heads/*:refs/remotes/{remote}/*",
        )
    base = config["base"]
    target = git("rev-parse", "--verify", f"refs/remotes/upstream/{base}^{{commit}}")
    refs = {}
    for line in git(
        "for-each-ref",
        "--format=%(refname:strip=3) %(objectname)",
        "refs/remotes/origin/",
    ).splitlines():
        name, oid = line.split()
        refs[name] = oid
    require(
        base in refs and ancestor(refs[base], target), "Fork base cannot fast-forward"
    )
    names = manifest(refs[PERSONAL]) if PERSONAL in refs else config["features"]
    old = {base: refs[base], PERSONAL: refs.get(PERSONAL)}
    for name in names:
        require(name in refs or PERSONAL not in refs, f"Missing origin/{name}")
        old[name] = refs.get(name)
    for item in git("worktree", "list", "--porcelain", "-z").split("\0"):
        if item.startswith("worktree "):
            path = item[9:]
        if (
            item.startswith("branch refs/heads/")
            and item.removeprefix("branch refs/heads/") in old
        ):
            clean(path)
    initial = {}
    for name, oid in old.items():
        local = git(
            "for-each-ref", "--format=%(refname) %(objectname)", f"refs/heads/{name}"
        )
        for entry in local.splitlines():
            ref, tip = entry.split()
            if ref == f"refs/heads/{name}":
                if not oid and name in names:
                    initial[name] = tip
                    continue
                require(
                    oid and ancestor(tip, oid),
                    f"Reconcile local {name} with origin before syncing",
                )
    for name in names:
        require(old[name] or name in initial, f"Missing feature: {name}")
    return old, target, initial


def history(previous, target, trailer):
    # Stop at the shared first-parent base even if upstream absorbed a feature.
    merges, tail = {}, []
    if not previous:
        return None, merges, tail
    commit = previous
    while not ancestor(commit, target):
        parents = git("show", "-s", "--format=%P", commit).split()
        require(len(parents) in (1, 2), f"Unexpected history at {commit}")
        if len(parents) == 1:
            require(not merges, f"Unexpected commit before feature merges: {commit}")
            tail.append(commit)
        else:
            name = git(
                "show",
                "-s",
                f"--format=%(trailers:key={trailer},valueonly,unfold)",
                commit,
            )
            require(
                name.startswith("feat/") and name not in merges,
                f"Unknown merge: {commit}",
            )
            tree = git("merge-tree", "--write-tree", *parents)
            require(
                tree == git("rev-parse", commit + "^{tree}"),
                f"Manual merge edits: {commit}",
            )
            merges[name] = parents[1]
        commit = parents[0]
    return commit, dict(reversed(merges.items())), tail[::-1]


def prepare(config, args):
    old, target, initial = snapshot(config)
    base, merged, tail = history(old[PERSONAL], target, config["trailer"])
    names = [name for name in old if name.startswith("feat/")]
    tips = {n: old[n] or initial[n] for n in names}
    overrides = dict(pair.split("=", 1) for pair in args.tip)
    require(
        len(overrides) == len(args.tip)
        and len(set(args.rebase)) == len(args.rebase)
        and set(args.rebase).isdisjoint(overrides)
        and (set(args.rebase) | set(overrides)) <= tips.keys(),
        "Select listed features only, once",
    )
    require(
        merged.keys() <= tips.keys(), "Review unlisted feature merges before rebuilding"
    )
    rebase = set()
    for name, tip in tips.items():
        git("merge-base", target, tip)
        if name in merged:
            require(
                ancestor(merged[name], tip), f"Unexpected rewritten history: {name}"
            )
        require(
            not ancestor(tip, target),
            f"Already upstream: review removal of {name} from {LIST}",
        )
        if ancestor(target, tip):
            continue
        if name in args.rebase:
            rebase.add(name)
        if any(
            line.startswith("- ") for line in git("cherry", target, tip).splitlines()
        ):
            print(f"Review patch equivalents upstream: {name}", flush=True)
    overrides = {name: oid for name, oid in overrides.items() if oid != tips[name]}
    if (
        base == target
        and list(merged.items()) == list(tips.items())
        and not overrides
        and not rebase
    ):
        candidate = old[PERSONAL]
        work = None
    else:
        work = Path(tempfile.mkdtemp(prefix="sync-fork-")) / "candidate"
        print(f"Worktree: {work}", flush=True)
        git("worktree", "add", "--detach", work, target)

        def run(*argv):
            return git(
                "-c",
                "rerere.enabled=false",
                "-c",
                "rebase.updateRefs=false",
                *argv,
                cwd=work,
            )

        for name in names:
            tip = tips[name]
            if name in overrides:
                require(
                    re.fullmatch("[0-9a-f]{40}|[0-9a-f]{64}", overrides[name]),
                    "Use a full replacement OID",
                )
                tip = git(
                    "rev-parse",
                    "--verify",
                    "--end-of-options",
                    overrides[name] + "^{commit}",
                )
            elif name in rebase:
                print("Rebasing", name, flush=True)
                run("switch", "--detach", tip)
                run("rebase", "--no-autostash", target)
                tip = run("rev-parse", "HEAD")
            if tip != tips[name]:
                require(
                    ancestor(target, tip),
                    f"Replacement must descend from upstream: {name}",
                )
                tips[name] = tip
        run("switch", "--detach", target)
        for name, tip in tips.items():
            print("Merging", name, flush=True)
            require(
                not ancestor(tip, run("rev-parse", "HEAD")),
                f"Redundant feature: {name}",
            )
            run(
                "merge",
                "--no-ff",
                "--no-edit",
                "-m",
                f"Merge {name}",
                "-m",
                f"{config['trailer']}: {name}",
                tip,
            )
        if tail:
            run("cherry-pick", "--empty=keep", *tail)
        if not old[PERSONAL] and not (work / LIST).exists():
            require(
                not (work / ".github").is_symlink() and not (work / LIST).is_symlink(),
                "Unsafe manifest path",
            )
            (work / LIST).parent.mkdir(exist_ok=True)
            (work / LIST).write_text("".join(n + "\n" for n in names))
            run("add", "--", LIST)
            run("commit", "-m", "Record fork feature order")
        candidate = run("rev-parse", "HEAD")
        require(manifest(candidate) == names, "Rebuilt manifest differs")
        clean(work)
    new = {config["base"]: target, PERSONAL: candidate, **tips}
    if old == new:
        print("Already synchronized")
        return
    if not work:
        work = Path(tempfile.mkdtemp(prefix="sync-fork-")) / "candidate"
        git("worktree", "add", "--detach", work, candidate)
    plan = {
        "initial": initial,
        "config": config,
        "old": old,
        "new": new,
        "work": str(work),
    }
    path = work.parent / "plan.json"
    path.write_text(json.dumps(plan, indent=2))
    print("Plan:", path)
    report(plan)


def report(plan):
    for name, oid in plan["new"].items():
        old = plan["old"][name]
        if oid != old:
            action = (
                "create"
                if not old
                else "fast-forward"
                if ancestor(old, oid)
                else "rewrite"
            )
            print(action, name, old, "->", oid)


def review(config, args):
    require(
        args.plan.is_absolute() and args.plan.name == "plan.json",
        "Use the absolute Plan path",
    )
    data = args.plan.read_bytes()
    plan = json.loads(data)
    old, new, work = plan["old"], plan["new"], plan["work"]
    require(
        plan["config"] == config
        and snapshot(config) == (old, new[config["base"]], plan["initial"]),
        "Snapshot changed. Prepare again.",
    )

    require(
        Path(work) == args.plan.parent / "candidate" and old.keys() == new.keys(),
        "Invalid plan",
    )
    for oid in new.values():
        require(re.fullmatch("[0-9a-f]{40}|[0-9a-f]{64}", oid), "Invalid object ID")

    def check():
        clean(work)
        require(
            git("rev-parse", "HEAD", cwd=work) == new[PERSONAL], "Candidate changed"
        )

    check()
    base, merged, _ = history(new[PERSONAL], new[config["base"]], config["trailer"])
    require(
        base == new[config["base"]]
        and list(merged)
        == manifest(new[PERSONAL])
        == [name for name in old if name.startswith("feat/")]
        and all(new[name] == tip for name, tip in merged.items()),
        "Candidate history differs from plan",
    )
    token = hashlib.sha256(data).hexdigest()
    receipt = args.plan.with_suffix(".verified")
    if args.command == "verify":
        receipt.unlink(missing_ok=True)
        subprocess.run(config["verify"], cwd=work, check=True)
        check()
        report(plan)
        receipt.write_text(token)
        print("Review ID:", token)
        return
    require(
        receipt.exists() and receipt.read_text() == token == args.approved,
        "Verify and approve the current plan first",
    )
    options, specs = [], []
    for name, oid in new.items():
        if oid != old[name]:
            ref = "refs/heads/" + name
            options.append(f"--force-with-lease={ref}:{old[name] or ''}")
            specs.append(f"{oid}:{ref}")
    git("-c", "push.followTags=false", "push", "--atomic", *options, "origin", *specs)
    remote = git("ls-remote", "--heads", "origin").splitlines()
    for name, oid in new.items():
        require(
            f"{oid}\trefs/heads/{name}" in remote, f"Check remote after push: {name}"
        )
    report(plan)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest="command", required=True)
    init = commands.add_parser("init")
    init.add_argument("--base", default="main")
    init.add_argument("--trailer", default="Fork-Feature")
    init.add_argument("--feature", action="append", default=[])
    init.add_argument("--verify", required=True)
    build = commands.add_parser("prepare")
    build.add_argument("--rebase", action="append", default=[])
    build.add_argument("--tip", action="append", default=[], metavar="feat/name=OID")
    for command in ("verify", "push"):
        sub = commands.add_parser(command)
        sub.add_argument("plan", type=Path)
        if command == "push":
            sub.add_argument("--approved", required=True)
    args = parser.parse_args()
    path = Path(git("rev-parse", "--git-common-dir")) / "sync-fork.json"
    if args.command == "init":
        git("check-ref-format", "--branch", args.base)
        require(
            args.base != PERSONAL and not args.base.startswith("feat/"), "Invalid base"
        )
        require(re.fullmatch("[A-Za-z0-9-]+", args.trailer), "Invalid trailer")
        config = {
            "base": args.base,
            "trailer": args.trailer,
            "features": features(args.feature),
            "verify": shlex.split(args.verify),
            "origin": git("remote", "get-url", "origin"),
            "upstream": git("remote", "get-url", "upstream"),
        }
        require(
            config["origin"] != config["upstream"] and config["verify"],
            "Check remotes and verification command",
        )
        with path.open("x") as file:
            json.dump(config, file, indent=2)
        print("Saved", path)
    elif args.command == "prepare":
        prepare(json.loads(path.read_text()), args)
    else:
        review(json.loads(path.read_text()), args)


if __name__ == "__main__":
    try:
        main()
    except (OSError, ValueError, subprocess.CalledProcessError) as error:
        raise SystemExit(str(error))
