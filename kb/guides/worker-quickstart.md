# Worker quickstart

The protocol (`swarm/PROTOCOL.md`) is the full rulebook. This is the loop you run, on one page.

## Every 5 minutes, always
Edit your comment on the `swarm:heartbeat` issue: `quota: ok`, or `quota: limited until <ISO time>` if your model hit its limit.
If the heartbeat issue has the label `swarm:paused`: finish your current step, push, and claim nothing.

## Pick a task
_Running under `scripts/worker.mjs` (the normal case)? The runner already picked and claimed your task: skip to "Before you write code". These steps are for working by hand._

1. List open issues labelled `status:ready`.
2. Skip any whose description has `Depends on #N` where #N is still open.
3. Skip tasks outside your tiers (`tiers` in `swarm/agents.json`; PROTOCOL → Task tiers). Execution-only workers: hit a choice the task didn't make? Set `status:blocked` with **Blocked: needs decision: <what>** and stop.
4. Skip lanes whose tools you don't have (`tools` in `swarm/lanes.json`), and tasks labelled `tool:<name>` unless your machine lists that name under `extra_tools` in `swarm/agents.json`.
5. `priority:high` first. Then your own `prefer_lanes` (in `swarm/agents.json`); then any lane. Oldest first.
6. Claim: add `status:claimed` + `agent:<your-id>`, remove `status:ready`. Wait 10 s, re-read. If another `agent:` label appeared, the worker listed first in `swarm/agents.json` keeps it; if that's not you, remove your labels and pick again.

## Before you write code
1. Read the task description: summary, `Depends on`, **Done when**.
2. Read your lane file `swarm/lanes/<lane>.md` and the **Contracts** issue.
3. Read only the guides the lane file or `kb/INDEX.md` points you to.
4. Post your status comment (starts with `<!-- swarm:status -->`): plan as a checklist, a `**Now:**` line, a `**Log**`.

## While you work
- Branch: `task/<issue-number>-<short-name>` from the latest `main`.
- Change only files in your lane's `owns` folders. Need a shared file or a new contract? Set `status:blocked` with `**Blocked:** needs contract: <what>` and stop.
- Update `**Now:**` at every step. Tick plan items as you finish them.
- Subagents are fine for searching, reviewing your own diff or trying variants. Never use them to take other tasks.

## Finish
1. Run the tests: see `headless-tests.md`. Add a test for any "Done when" a machine can check.
2. Capture proof: see `proof-capture.md`.
3. Fill the **Learned** line (required, `swarm/GROWTH.md` 2): the gotcha or recipe you added to a guide or lane file in this PR, or "nothing new".
4. Open a PR with the template filled in: **In the game** (one plain sentence a player would notice), **Type**, **Proof**, **How to test**. Body starts with `Closes #<n>`.
5. Set the issue to `status:review`. Then go back to "Pick a task".

## If it can't be done
Don't fake it. Add `outcome:infeasible` + `status:blocked` and write **Infeasible:**, **Evidence:** and **Closest possible:** lines in your status comment (`swarm/GROWTH.md` S1). That counts as finished work.

## If the orchestrator sends it back
Fix exactly what the review asks, push to the same branch, reply on the review. Don't start a new PR.
If the task has `resume` or branch conflicts, run `node scripts/agent-tools.mjs sync` first (keeps `origin/main`'s `*.uid`/`*.import` automatically; if code conflicts are listed, remove the conflict markers and run `sync` a second time to finish the merge). `checkpoint` and `submit` automatically skip untracked `*.uid`/`*.import` files whose source file your branch did not add.

## Never
Push to `main`. Merge anything. Commit tokens, keys or `.env` files. Edit another worker's status comment or heartbeat.
