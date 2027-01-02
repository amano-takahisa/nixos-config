---
name: sync-fork
description: Set up or update a fork that integrates ordered feat/* branches into personal on top of upstream. Verify locally and ask before publishing.
disable-model-invocation: true
---

Run only on explicit request. Work from the fork root. Set `script` to the
absolute path of [scripts/sync_fork.py](scripts/sync_fork.py) beside this file.
Use Python 3.9+ and Git 2.45+. Read the repository instructions, README, CI and
any existing rebuild script. Check status, remotes, worktrees and branch
tracking. Use the project's development environment for checks.

## Initial setup

1. Confirm `origin` is the user's fork and `upstream` is the parent. Add a
   missing remote only with a known URL. Use credential-free remote URLs.
   Both remotes need the same base branch. The fork base must fast-forward to
   upstream. Stop for a migration decision if it carries private changes.
2. For a new fork, identify independent `feat/*` branches and their integration
   order. Include fork settings in a dedicated feature when appropriate.
   Existing local features can be published in the first approved push.
   For an existing fork, inspect `origin/personal:.github/personal-features.txt`
   and the actual merge trailers. The file has one branch per line in merge
   order. Its contents take precedence over initial settings. Expect a run of
   reproducible two-parent feature merges followed by optional linear personal
   commits. Stop on unknown history.
3. Choose the local verification command from the project's documented checks.
   It runs in a fresh detached worktree with no inherited build artifacts.
   Use a trusted project entry point for multiple checks. Arguments are split
   with shlex and run directly. Review scripts before executing them.
   Example for a new fork using Make:

   ```sh
   python3 "$script" init --base main --feature feat/example --feature feat/fork-description --verify 'make check'
   ```

   For existing forks omit the feature flags and set `--trailer` to the existing
   key if different from `Fork-Feature`. Settings are local to the clone in
   `$(git rev-parse --git-common-dir)/sync-fork.json`. Review this file before
   reuse. Never overwrite settings silently. Setup alone ends here unless
   the user requested the first integration too. Leave scheduled CI unchanged.

## Routine sync

Run `python3 "$script" prepare`. Pass repeated `--rebase feat/name` only for
explicitly requested or conflicting features. The helper fetches both remotes,
checks managed worktrees, reconstructs the previous first-parent history,
builds detached from upstream, then replays personal commits in order.
It creates the feature list on first integration if missing. A no-op ends here.

- Check warnings and upstream PRs for equivalent patches and squash merges.
  Ancestry alone cannot identify squashes. Review suspected removals with the
  user. Never delete a feature branch or silently drop a change. If an
  integrated feature needs removal, reconcile the list and its owning commits
  as a separate reviewed change before retrying.
- On a merge conflict inspect `git status` and `git diff` in the printed
  worktree. Compare the feature's changes since its merge base with both
  upstream and earlier features. Keep merge commits reproducible. For an
  upstream conflict retry prepare with that feature selected for rebase.
  For a feature interaction, fix the responsible feature on a detached tip
  based on upstream. Keep the original worktrees intact.
- Resolve rebase conflicts only when both intended behaviors are clear.
  Stage specific files and use `GIT_EDITOR=true git -c rebase.updateRefs=false rebase --continue`
  in the candidate. Never skip a commit to make progress. Inspect the result
  with `git range-diff`. Check that the original remote feature and upstream
  OIDs still match the ones used for this repair before retrying with
  `python3 "$script" prepare --tip "feat/name=$resolved_oid"`. Include all
  previous selections or repaired tips in the retry. If a personal commit
  conflicts, history is ambiguous or refs moved, preserve the worktree and
  report the path, commit and decision needed. Never force a reset.

## Verification and publication

1. Use the absolute Plan path printed by prepare as `plan`. Inspect the
   candidate diff against the previous personal tip (upstream for creation).
   Prepare dependencies in its sibling `candidate` directory. Run
   `python3 "$script" verify "$plan"` from the original clone. Run any extra
   checks required by affected files. Fix failures at their source and prepare
   again. Never edit a plan or publish after a failed check.
2. Present the destination, old and new OIDs, creations, fast-forwards,
   rewrites, conflict decisions, checks and any deployment triggered by push.
   **Wait for explicit approval of these exact updates.** The Review ID binds
   verification to the plan. Its presence does not grant user approval.
3. Only after approval, use the printed Review ID as `review_id` and run
   `python3 "$script" push "$plan" --approved "$review_id"`. This rechecks
   the snapshot and uses atomic push with explicit leases. Stop on rejection.
   A changed plan requires fresh verification and approval.
4. Check existing CI or deployment runs for the exact published SHA through
   completion. Report links, outcomes, and anything unverified.
   The helper updates remote branches and leaves local heads untouched.
   Fast-forward clean local mirrors in their owning worktrees. For rewritten
   heads, first confirm the local OID still matches the reviewed old OID and
   preserve a backup ref. Align only if the user approved local replacement.
   Otherwise report the divergence before the next sync.
5. Remove finished temporary worktrees with `git worktree remove` after checking
   they contain no needed work. Preserve unresolved candidates and plans that
   are awaiting approval. Report remaining paths.
