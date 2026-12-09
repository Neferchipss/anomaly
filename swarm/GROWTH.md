# Growth: how the swarm gets faster and better on its own

The models don't get smarter. What grows is everything around them: knowledge, tools, routing, task sizing and the rules themselves. Every finished task should make the next one cheaper. This file is the loop that makes that happen, and the safeguards that keep the growth real.

**The goal is a finished game.** Growth work exists only because it speeds that up. Growth tasks (retros, tools, rule trials) never take more than **20% of claimed tasks** in any 24 h; the orchestrator holds back new ones above that.

## 1. Measure every task (automatic)
`scripts/worker.mjs` writes one metrics comment per task attempt. Workers never write or edit it:
```
<!-- swarm:metrics worker=fury-claude attempt=1 minutes=47 outcome=review quota_hits=0 exit=0 -->
```
`outcome` is what the task's labels say when the agent exits: `review`, `blocked`, `infeasible`, `released` (timeout, quota, crash). `scripts/build-status.mjs` combines this with review results into `learning` in `status.json`, and the **Stats → Getting better** page shows it:
- **first-try rate:** merged without a send-back, per week;
- **minutes per accepted task**, per week, by lane and task type;
- **send-back reasons** (the orchestrator's review comment starts with one reason tag: `proof`, `done-when`, `rules`, `scope`, `visual`, `quality-gate`, `broken`);
- **tools built** (`type:tool` tasks merged) and what they've saved.

## 2. Every task leaves something behind (every PR)
The PR template's **Learned** section is required. One of:
- a gotcha added to a guide or lane file (`kb/guides/…`, `swarm/lanes/…`), in the same PR;
- a recipe: "to do X here, do Y" added to the matching guide;
- `nothing new` (allowed, but the orchestrator watches for lanes that say it while getting sent back).
Reviews check the line exists; content is the worker's call.

## 3. Repeated work becomes a tool (retros)
Every **20 merged tasks** the orchestrator opens a **retro** task (`type:research`, `source:retro`, no lane):
1. Read the last 20 tasks' status comments (Plan + Log), send-back reasons, blocked reasons and metrics.
2. Find **repeats**: the same manual steps in 3+ tasks, the same send-back reason 3+ times, the same blocker 2+ times.
3. Output `kb/research/<n>-retro.md` with at most **3 proposals**, each with its evidence (task numbers) and an estimated saving in minutes per future task.
The orchestrator turns each proposal into one of:
- a **tool** task (`type:tool`): a script, a skill, a reusable scene or "kit" (e.g. `enemy-kit`: base scene + hitbox/weakpoint setup + test template). Done when it's used once in a real task and the doc says how;
- a **rule trial** (below), when the fix is a change to how agents work;
- a **council** brief, when it's a design question.

## 4. Work goes to whoever does it best (routing)
`learning.routing` in `status.json` scores every worker × lane on its last 15 finished tasks in that lane:
`score = first_try_rate × (median minutes for the lane, all workers ÷ this worker's median minutes)`, shrunk toward 1.0 when it has fewer than 5 tasks there.
The runner sorts a worker's preferred lanes by score; lanes with score ≥ 1.2 are added to its preferences, lanes ≤ 0.6 (with ≥ 5 tasks) are removed. `prefer_lanes` in `swarm/agents.json` is only the starting guess. Tool limits (`tool:*`, lane tools) always apply.

## 5. Task sizing learns (estimates)
`learning.estimates` gives the median and 80th-percentile minutes per lane × type. The orchestrator writes `Estimate: <n> min` in each task and splits anything whose estimate is over **75 minutes**. A lane whose tasks run over their estimate by > 50% twice in a row gets its next tasks split smaller.

## 6. The rules tune themselves (rule trials)
A change to how agents work (a guide, a prompt line, a runner setting, a lane file rule) that might help everyone is tried as an experiment, not just merged:
1. A `rule-trial` task writes the change plus a **hypothesis with a metric**: "first-try rate in lane:systems rises from 55% to 70%".
2. The orchestrator merges it and records the start in `swarm:decisions` (`D-nnn`, `status=trial`).
3. After the next **10 tasks it affects**, compare with the 10 before. Keep it if the metric improved and nothing else got worse by more than 10%; otherwise the orchestrator reverts it and records why. A trial that can't be measured is not run.
Only one trial per lane at a time, so effects don't mix.

**Running trials**
| Trial | Started | Change | Hypothesis (metric) | Judged after |
|---|---|---|---|---|
| #573 low-risk auto-merge | 2026-12-10 | `merge-pr.mjs --auto-lowrisk`, run every 10 min by the orchestrator's heartbeat, merges green PRs that touch only a decision's `ballots/`, `proposals/` (all three of a council together), `research.md`, or `kb/**` (not the art bible), without a review | Median time from `status:review` to merged for these PRs drops from ~60 min to < 15 min, with 0 reverts and 0 merge-audit failures | the next 10 auto-merged PRs |

## 7. Push toward done
- **Always work ready:** ≥ 8 claimable tasks, so nobody idles (`swarm/ORCHESTRATOR.md`).
- **Stalls:** a task claimed for more than **2× its estimate** without a Plan step ticked gets split or reassigned.
- **Infeasible is a result, not a failure** (below): the orchestrator re-plans the same cycle.
- **Milestone pressure:** when a milestone is > 80% done, the orchestrator only plans tasks that close it, and freezes growth work for that milestone.

## Safeguards: so the growth is real
Agents push to finish. Under pressure, with access, they cut corners: faked proofs, tests weakened until they pass, editing the rules to get unblocked. Each rule below removes either the reason or the possibility.

### S1. "It can't be done" is a valid outcome
A worker that finds a task impossible as written (engine limit, missing asset, contradiction in the design) ends it as **infeasible**: add `outcome:infeasible` + `status:blocked`, and write in the status comment:
```
**Infeasible:** <one line why>
**Evidence:** <what was tried, error text, links to a spike branch>
**Closest possible:** <what could be built instead, if anything>
```
This counts as a finished task in the stats (first-try, not a failure). The orchestrator closes it and re-plans within the same cycle, or opens a council if the design must change. Faking a pass instead is the worst outcome in this protocol: a faked proof found in review **reverts the merge** and the worker's next 3 tasks get a full re-run of tests by the orchestrator.

### S2. Can't, not mustn't
- Each machine's GitHub token is a **fine-grained token for this repo only**: Contents, Issues and Pull requests read/write; no Administration, no Actions write, no Secrets. Every agent on the machine uses it. Setup: `kb/guides/worker-setup-windows.md`.
- Branch protection (`scripts/bootstrap.mjs`): PRs only, no direct pushes (owner included), the `build` and `guard` checks must pass, linear history.
- **Only the orchestrator merges**, and GitHub can't enforce that by account: accounts belong to machines and are shared by several agents. So: workers' tools can't merge (Antigravity: agent tools only; Claude: `gh pr merge` and raw `gh api` blocked), the orchestrator posts `<!-- swarm:review verdict=pass sha=<head sha> -->` before merging, and the **merge audit** (`.github/workflows/merge-audit.yml`) checks every merge into main for that marker. A merge without one pauses the swarm and raises a priority issue.
- Gemini (Antigravity) workers can run **only the fixed agent tools** (`scripts/agent-tools.mjs`): exact-command allow rules, verified 2026-12-07; any other command is refused and ends the run.
- No agent ever runs with all permissions auto-approved (`--dangerously-skip-permissions`, `yolo`).

### S3. The orchestrator checks; it doesn't trust
- **PR guard** (`.github/workflows/guard.yml` → `scripts/pr-guard.mjs`) fails a PR that: touches files outside its task's lane (council tasks: outside their decision folder; `type:tool`/`rule-trial`: what the task lists); touches **protected files** (below) without `lane:core` + `rule-trial`/`type:tool` and the orchestrator's approval label `guard:ok`; deletes or skips tests; has no Proof image; has no Learned line.
- Before merging, the orchestrator **re-runs the tests itself** and makes its own capture with `godot-screenshot-rig`; the **quality gate** (`.claude/skills/quality-gate`) scorecard must pass, once that skill exists (pending: not written yet). A worker's proof image is a claim; the orchestrator's capture is the check.
- **Protected files** (agents never change them in an ordinary task): `swarm/PROTOCOL.md`, `swarm/GROWTH.md`, `swarm/COUNCIL.md`, `swarm/ORCHESTRATOR.md`, `swarm/agents.json`, `swarm/runner.json`, `scripts/**`, `.github/**`, `game/tests/**` (adding tests is fine, removing or weakening isn't), `.claude/skills/quality-gate/**`, `design/VISION.md`.

### S4. All coordination is on the board
Agents coordinate only through issues, PRs, the shared threads and the council, all public and logged. No side channels, no shared scratch files outside the repo, no messages between workers except through those. A worker that needs another lane's change asks via a contract (`swarm/PROTOCOL.md` → Contracts).

### S5. Growth never edits its own judge
The metrics, the PR guard, the quality gate's thresholds and the council's count are never changed by the work they measure. Changes to them come only from Nefer or from an orchestrator task he approved (`needs:nefer`).

## New models and new workers
The crew isn't fixed: workers can be added (any number, on any machine) and models come and go (`swarm/agents.json` → `models`).

**A new model starts on probation:** `"tiers": ["execution"], "council": false`, whatever its maker claims. Its record decides, not its reputation:
- **Promotion to judgment work:** after **15 finished execution tasks** with a first-try rate at or above the crew's median and no faked-proof finding (S1). The orchestrator proposes it to Nefer with the Stats → Models compared numbers (`needs:nefer`); Nefer changes the model's `tiers`.
- **Council seat:** after **10 accepted judgment tasks** at or above the judgment median, same route.
- **Demotion** works the same way down: a model whose first-try rate falls below 60% of the crew median over 15 tasks goes back to execution-only.
`swarm/agents.json` is protected (S3), so only Nefer applies promotions; the numbers make the case.

**A new worker** needs one line in `swarm/agents.json` → `workers` (id, person, kind, machine, model, prefer_lanes), its machine under `machines` if new, and `node scripts/bootstrap.mjs` re-run once to create its `agent:` label. The runner, council seats, routing, dashboard and stats pick it up from there. A new **kind** of agent (a CLI other than Claude Code or Gemini CLI) also needs `swarm/runner.json` → `agents.<kind>` and `quota_patterns.<kind>`.
