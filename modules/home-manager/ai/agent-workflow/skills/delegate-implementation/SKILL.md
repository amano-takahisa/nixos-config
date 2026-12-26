---
name: delegate-implementation
description: Supervise implementation by an oh-my-pi (OMP) worker in Orca and independently verify its changes. Use when explicitly invoked or asked to delegate coding to OMP or DeepSeek via Orca and report back. Skip ordinary coding requests and one-way handoffs.
---

# Delegate implementation

Stay responsible for scope, review, verification, and the final report. Use
Orca's `orchestration` skill and its installed version's guide for supervised
workers. If you received a worker dispatch, perform that assignment directly
and report through orchestration. Never recursively delegate it.

## Prepare

1. Read the repository guidance, status, staged and unstaged changes, and any
   named plan. Resolve a bare task ID against the unambiguous active plan.
   Ask only if the scope is ambiguous or a missing dependency needs a decision.
   For a range or full plan, respect dependencies and resume from verified
   progress. A single ID authorizes only that task.
2. Confirm Orca can reach the target workspace and lists `omp` as installed.
   Use the user's explicit model when supplied. Otherwise verify that the
   configured OMP default resolves to the intended OpenCode Go DeepSeek Flash
   model before dispatch. Keep the concrete model ID in OMP settings. Read
   only the relevant model selection, never credentials. If the requested
   model is unavailable or cannot be resolved, report the blocker without
   silently changing providers, workers, or implementing it yourself.
3. Work serially in the current checkout by default. Keep one writer at a time
   and record the initial diff and untracked files. Isolate concurrent edits
   in separate branches and worktrees. Keep unrelated changes intact.

## Dispatch and supervise

Use the guide's supervised `worker-start` with `--agent omp` and normally
`--worktree current`. Pass `--model` for a user-named model. Follow Orca's
configured worker surface. If the user requires a terminal, check support in
the installed guide before launching. Do not promise a visible tab on a host
that chooses the surface automatically.

Give the worker one bounded brief with the task ID, context files, allowed
changes, exclusions, acceptance examples, and verification commands. Require
a report of changed paths, actual checks, failures, and remaining uncertainty.
Keep shared plan updates and commits with the parent. Exclude secrets, raw
personal data, and production writes. Use synthetic fixtures. Never send
private records as examples or grant access beyond the request.

Track the run, task, and dispatch IDs. Follow Orca's wait, question, and
completion protocol. Check existing state before retrying an uncertain
launch. Never type into a worker terminal. On interruption, reconcile worker
state and checkout changes before resuming. A launch receipt alone proves
neither completion nor the model actually used.

## Verify and finish

- Inspect the worker's complete change against the baseline, including new
  files. Independently run the relevant tests, build, and user-visible checks
  in the repository environment. Distinguish your observations from worker
  claims. Check the effective model when Orca exposes it.
- Return concrete findings and a reproducer to OMP for a focused correction.
  Recheck the result. If the same failure persists after two correction
  attempts, diagnose it, save progress and report the blocker. Continue any
  independent work within the requested scope.
- Record verified progress in an existing plan when applicable. Commit only
  when authorized, staging only the intended changes. Never infer permission
  to push, publish, merge, or deploy from delegation.
- Close out the run per the installed guide. Report completed IDs, worker
  and model evidence, changes, verification, and unresolved risks. Stop at
  the requested boundary.
