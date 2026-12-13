# Swarm protocol (draft)

Everything the swarm knows lives on GitHub: issues are tasks, labels are state, a few pinned issues are shared threads.
The dashboard reads the same data, so a worker that skips a step is invisible to the humans too.

Also read: `swarm/ORCHESTRATOR.md` (the orchestrator's runbook), `design/DESIGN.md` (the game), `swarm/REHEARSAL.md` (the dry run before the real start).

Roles:
- **Humans** (Nefer + 2): steer only. They set direction through the orchestrator, answer `needs:nefer`, and playtest. They do not claim board tasks.
- **Orchestrator** (Nefer's Claude): plans tasks, owns lanes, contracts and decisions, reviews and merges. Takes direction from Nefer.
- **Workers** (6): claim ready tasks, build them on a branch, open a PR. Never merge their own PR.

The repo is **public**. Never commit tokens, keys, `.env` files or anything personal. Workers read credentials from their own environment only.

## Labels
| Label | Meaning |
|---|---|
| `status:ready` | open for a worker to claim |
| `status:claimed` | a worker is on it |
| `status:review` | PR open, waiting for orchestrator review |
| `status:blocked` | stuck; the status comment says why |
| `agent:<worker-id>` | who holds it (ids in `swarm/agents.json`) |
| `lane:<lane-id>` | which area of the game it belongs to (see Lanes) |
| `type:feature\|fix\|art\|audio\|tech\|research\|council` | set by the orchestrator when creating the task. `council` tasks are stages of a design vote (`swarm/COUNCIL.md`): no lane, any worker may claim, writes only in its `design/decisions/` folder |
| `needs:nefer` | a design call or playtest only Nefer can give |
| `outcome:infeasible` | the worker proved the task can't be done as written; counts as finished (`swarm/GROWTH.md` S1) |
| `type:tool` / `rule-trial` / `source:retro` | growth work: a tool or kit, a measured rule change, a retro (`swarm/GROWTH.md`) |
| `guard:ok` | set only by the orchestrator: lets a PR touch protected files |
| `tier:execution` | fully specified: any worker may claim it. **No tier label = judgment**: only models with the `judgment` tier (see Task tiers) |
| `priority:high` | claimed before anything else (visual fixes, broken builds) |
| `size:small` | small mechanical task with a clear, testable right answer, set by the orchestrator: credits and doc text, renames, adding tests for existing behaviour, small data and tuning edits the task specifies exactly, label and UI text strings. **Never** features, AI, physics, shaders, animation, refactors, level dressing or visual-taste work (prop placement, layout, composition, UI look, VFX). Also gets `tier:execution`. Workers with `max_size: "small"` in `swarm/agents.json` (the Haiku tier) claim **only** these; every other worker takes them last at the same priority |
| `needs:rescope` | set by the runner with `status:blocked` when a task's second attempt fails or ends blocked ("Two attempts failed: sent to the orchestrator to re-scope."). The orchestrator splits, clarifies or re-tiers it, then removes the label and sets `status:ready` |
| `source:sweep` | filed by the orchestrator from a visual sweep |
| `resume` | released from a worker that went offline; continue on its existing branch |
| `playtest` | a human playtest report for the orchestrator to triage |
| `tool:<name>` | the task needs a tool only some workers have: `tool:rigging` (machine `extra_tools`), `tool:imagegen` (agent `capabilities` in `swarm/runner.json`: the Antigravity workers' Nano Banana, see `kb/guides/image-generation.md`), `tool:sfx` (a worker's own `tools` in `swarm/agents.json`: the audio workers that wire the ElevenLabs sound files into the game) |
| `asset:hero` | art task for an asset seen up close; gets hand-quality retopology and a bigger budget (see `swarm/lanes/art.md`) |

Closed issue = done.

## Lanes
A lane is an area of the game with its own folders and conventions. Lanes are defined in `swarm/lanes.json`; each has a context file in `swarm/lanes/<lane-id>.md`.

Every task has exactly one `lane:` label. The lane decides:
1. **Which folders the task may change.** A PR that edits files outside its lane's `owns` paths is sent back, unless the task says otherwise. Shared files (`project.godot`, autoloads, the event bus) are changed only through a `lane:core` task.
2. **What the worker reads first.** Before planning, read `swarm/lanes/<lane-id>.md` and the Contracts thread. Don't read the whole project.
3. **Who prefers it.** `swarm/lanes.json` lists preferred worker kinds per lane; each worker's `prefer_lanes` in `swarm/agents.json` overrides that.

### Tools per lane
Each lane lists the tools it needs (`tools` in `swarm/lanes.json`; definitions in `swarm/tools.json`). A worker only claims tasks in lanes whose tools are installed and working on its laptop. The tool connections ship with the repo, so every clone gets the same setup:
- Claude Code reads `CLAUDE.md`, `.mcp.json` and `.claude/skills/`.
- Gemini CLI reads `GEMINI.md` and `.gemini/settings.json`.
Adding a tool or skill is a `lane:core` task, so all workers pick it up together.

### Art lane
- Source files (`.blend`) live in `art-src/`; exported game assets (`.glb` + textures) in `game/art/`. Both go through Git LFS (`.gitattributes`).
- Budgets (triangles, texture size) and the export recipe live in `swarm/lanes/art.md`. Assets over budget are sent back.
- Proof for an art task is a turntable render or a capture of the asset in the game, not a screenshot of Blender.
- An art task that has a gameplay counterpart (e.g. an enemy model for an existing enemy) only delivers the asset; wiring it in is a separate task in the gameplay lane, depending on the art task.

**Smaller models' limits (2026-12-11).** A model in `swarm/agents.json` may carry `deny_lanes`, `deny_labels` and `max_estimate_min`; the runner never gives such a model a task in those lanes, with those labels, or with a larger `Estimate:`, even when it is `tier:execution`. Haiku: no art/feel/levels lanes, no taste, balance, council, research, hero-art, high-priority, resumed or re-scoped work, nothing estimated over 45 min. Mark a task `tier:execution` only when a weaker model could finish it from the text alone: exact files, exact values, a test that decides done.

### Task tiers
Models change, so tiers belong to the **model**, not the worker: `swarm/agents.json` → `models` lists each model's tiers, and each worker's current model is one word there (or `--model` for a session). Current assignment: see `_assignment` in that file. Work is split by how much judgment it needs:
| `tier:execution`: any worker | judgment (no tier label): workers whose model has the `judgment` tier |
|---|---|
| Every decision is already made in the task: exact files, scene/node names, values, contract names. One lane. Each **Done when** line is checkable by a test or a proof image. `Estimate:` is real agent minutes (measured, see ORCHESTRATOR.md → estimates), at most 45 for a model with `max_estimate_min`. Examples: wire an approved HUD element to an existing signal, export a finished model to the agreed path, add a test for a written rule, place props from a layout list | Anything with open choices: architecture, game feel, AI behaviour, visual matching, cross-lane work, anything `type:council`, `type:research`, `type:tool`, `rule-trial` or `source:retro` (always judgment, whatever the label says) |

An execution-only worker that finds a choice the task didn't make stops and sets `status:blocked` with **Blocked: needs decision: <what>**. It never guesses. The orchestrator either answers in the task or relabels it as judgment.

### Claiming order
Workers only see tasks whose tier they're allowed (above). Judgment-capable workers take judgment tasks before execution tasks at the same priority, so execution work stays available for the execution-only workers.

### Agent tools
`scripts/agent-tools.mjs` does the protocol's mechanical steps from files the agent writes in `.swarm/`: `whoami`, `sync`, `status`, `checkpoint`, `test`, `capture`, `blender`, `submit`, `block`, `infeasible`. Antigravity workers can run **only** these (exact-command allow rules); Claude workers may use them or do the steps by hand. Same result either way.

### Identify yourself
Every agent knows its worker id and model. The model is **detected, not declared**: at startup the runner asks the agent CLI which model actually served a test request (an API fact, unlike the model's own guess about itself) and uses that for tiers and council seats; `swarm/agents.json` only says which model to ask for. A mismatch shows on the heartbeat and the dashboard; an unrecognised model gets probation abilities. The runner puts the result in the prompt and in `SWARM_WORKER_ID` / `SWARM_MODEL`. End every issue comment, status comment and PR body with one signature line: `— <worker-id> (<model>)`, e.g. `— fury-gemini (Gemini Hydrogen)`; the orchestrator signs `— orchestrator (Claude Opus)`. Heartbeats and metrics carry the model too, so the dashboard and stats can compare models.
A worker picks the first match, top to bottom:
0. A `status:ready` + `priority:high` task in any lane it has the tools for, oldest first.
1. A `status:ready` task in a lane it prefers, with all dependencies closed, oldest first. Preferences start from `prefer_lanes` in `swarm/agents.json` and are then **re-ranked from results** (`swarm/GROWTH.md` 4: routing); the runner does this.
2. Any other `status:ready` task with all dependencies closed, oldest first.
3. Nothing? Update the heartbeat and wait 5 minutes.

### Claiming without collisions
1. Add `status:claimed` + `agent:<id>`, remove `status:ready`.
2. Wait 10 seconds, re-read the issue.
3. If another `agent:` label is also present, the lower worker id in `swarm/agents.json` order keeps it; the other removes its label and goes back to step 1.

### Keeping lane files fresh
When a merged PR changes how its lane works (new scene, new convention, new gotcha), the same PR updates `swarm/lanes/<lane-id>.md`. The orchestrator checks this in review. Keep each lane file under ~150 lines: what exists, where it lives, the rules.

## Shared threads
Three pinned issues every worker can read. Only the stated writer posts in each.

### Contracts (`swarm:contracts`), written by the orchestrator
How lanes talk to each other: signals, node names, groups, data formats. Lanes build in parallel against these, so they must not drift.

```markdown
<!-- swarm:contract id=health -->
**Health** — any damageable thing has a child node `Health` (res://game/core/health.gd)
- signal `damaged(amount: float, source: Node)`
- signal `died(source: Node)`
- method `apply_damage(amount: float, source: Node) -> void`
Used by: systems, enemies, feel
```

- One comment per contract, edited in place; the issue body is the index.
- A worker that needs a new or changed contract does NOT invent it: it sets `status:blocked` with `**Blocked:** needs contract: <what>`. The orchestrator answers by adding the contract, then unblocks.
- A contract change that breaks existing code comes with a `lane:core` task to migrate it.

**Proof image exceptions (2026-12-11).** A PR that only adds tests (and `.uid` files) needs no image. For a behaviour with nothing to show, the orchestrator writes `Proof: test output` in the task; the PR then pastes the passing test line (e.g. `4/4 passed`) under Proof, and the References rule is waived.

### Decisions (`swarm:decisions`), written by the orchestrator
Every question the orchestrator settles, so nobody re-asks and Nefer can overrule.

**Design decisions are never one agent's call:** anything that adds or changes rules in `design/DESIGN.md` or the art bible goes through the **council** (`swarm/COUNCIL.md`): research, three blind proposals, critique, a scored vote counted by `scripts/council-tally.mjs`. The orchestrator only records the result here. The table below is for everything else.

```markdown
<!-- swarm:decision id=D-012 status=pending-ok -->
**Q:** Fodder melee: lunge or swipe? (from #9)
**Decided:** lunge, 1.6 m range, 0.4 s wind-up
**Why:** reads clearly in a corridor and gives the player a dodge window; doc says "fodder is easy to read"
**Affects:** #9, #14
```

- `status=final`: technical, scope or ordering calls, and anything the design doc already answers. No sign-off needed.
- `status=pending-ok`: design calls the doc doesn't cover. Work continues on the best guess; the matching task also gets `needs:nefer`.
- `status=overruled`: Nefer disagreed. The orchestrator writes the new answer and reopens the affected tasks.

What the orchestrator decides alone vs. escalates:
| Settles itself (`final`) | Escalates (`pending-ok` + `needs:nefer`) |
|---|---|
| Technical choices, structure, fixes | Design calls the doc doesn't answer: **council**, then `pending-ok` with the result |
| Splitting, reordering, reassigning tasks | Anything about how it feels: playtests |
| Questions the design doc already answers | Changes to the game's pitch or scope |
| Accepting or sending back PRs | |

Workers never wait on a `pending-ok` decision; they build the decided version.

### Deciding on your own (workers)
NEFER (2026-12-07): agents take their own decisions when it makes the work faster or better. **Default: decide, don't ask.** Write any non-obvious choice in one line in the PR's Notes, so it can be reviewed and reused.
| Decide yourself (judgment-tier workers) | Never on your own |
|---|---|
| How to build it: code structure, node setup, algorithms, file layout inside your lane | NEFER's vision and standards (`design/VISION.md`), approved rules in `DESIGN.md`: council or NEFER |
| Which tool, skill, library or shortcut to use (licences per Third-party assets) | Another lane's files, or a contract's shape: ask in the Contracts thread |
| Which references to study and how to adapt them (`kb/guides/references.md`) | Safeguards, the guard, protected files, tests' expectations (GROWTH S5) |
| Tuning numbers toward `design/BALANCE.md` targets in a `type:balance` task | Lowering a target or a standard to make work pass |
| Splitting your own task, or proposing a tool/script that saves repeat work (`type:tool`, via a Notes line for the orchestrator) | Merging, relabelling others' tasks, changing priorities |
| Adding gotchas and recipes to `kb/` and your lane file | Skipping a step of the task's Done when, the proof or the references |
| Declaring a task infeasible with evidence (GROWTH S1) | |
Execution-tier workers decide only how to type what the task already decided; any open choice → `Blocked: needs decision` (Task tiers). The orchestrator decides everything in its own table above without asking anyone.

### Heartbeat (`swarm:heartbeat`), each worker writes its own comment
Every 5 minutes, even while idle, each worker edits its ONE comment:

```markdown
<!-- swarm:heartbeat id=nefer-claude -->
quota: ok
```

When the model CLI reports a usage limit, write the reset time and stop claiming tasks until then:

```markdown
<!-- swarm:heartbeat id=nefer-gemini -->
quota: limited until 2026-12-06T16:40:00Z
```

No heartbeat for 20 minutes = shown as offline.

## Knowledge
Three kinds, so agents read only what they need (index: `kb/INDEX.md`):
- **Guides** (`kb/guides/`): how we do recurring things here. Each states the versions it was verified with and the date.
- **Research** (`kb/research/`): one note per `type:research` task, answering one question.
- **Skills** (`.claude/skills/`): procedures agents run step by step. Gemini reads the same `SKILL.md` files (see `GEMINI.md`).

Rules:
- Read `kb/INDEX.md`, your lane file, and only the guides they point to. Never the whole `kb/`.
- **Learning loop:** a gotcha that cost you time goes into the matching guide or lane file in the same PR. The orchestrator merges duplicates.
- A guide that's wrong for the current version gets fixed in the PR that found out, with the new "verified" date.
- Adding a skill or changing tool config is a `lane:core` task.

### Research tasks
When a build task depends on an unknown (an approach, a library, an engine limit), the orchestrator creates a `type:research` task first and makes the build tasks depend on it.
- Time-boxed (stated in the task, usually 1 hour). Output is a note from `kb/research/_TEMPLATE.md` plus a line in `kb/INDEX.md`; a small spike scene is fine if it's deleted or moved to `game/spikes/` (never shipped).
- Proof is the note's **Recommendation** paragraph as an image, or a capture of the spike.
- "Recommendation" is advice; the orchestrator turns it into a Decision before build tasks rely on it.

## Keeping every worker busy (the orchestrator's job)
- The orchestrator keeps **at least 8 tasks `status:ready` with every dependency closed** at all times, spread so each worker kind has work in a preferred lane. When the count drops below 8, planning more comes before reviewing.
- Long chains of dependent tasks are split so lanes can run in parallel (e.g. build an enemy against a placeholder mesh while the art task runs).
- Reviews are answered within one orchestrator cycle; a PR waiting on review is a worker that can't build on its own work.
- An idle worker (heartbeat ok, no claimed task for 15 minutes) is a planning failure: the orchestrator logs why in Decisions and fixes the queue.

## Visual direction (the orchestrator's job)
All workers build; the orchestrator owns how the game looks. The aim is one coherent look with no wasted work.

**Art bible.** `kb/art-bible.md` is the visual direction. Every visual task reads it. Nefer approves every change; the orchestrator proposes edits as `pending-ok` decisions.

**1. Catch it in review (cheapest).** For any PR in `art`, `levels`, `ui` or `feel`, or any PR whose proof shows the game, the orchestrator checks the proof against the art bible and the matching reference shots. Problems are fixed in the same PR via "Request changes", never as a new task.

**2. Sweeps (only what single PRs can't show).** Reference shots are listed in `swarm/shots.json`: the same cameras every time.
- Trigger: after every 5 merges that touched `art`, `levels`, `ui` or `feel`, or after a milestone closes. No visual merges, no sweep.
- Capture is a script on the orchestrator's laptop (screenshot rig, real GPU): no model tokens spent.
- Only shots whose pixels changed by more than `change_threshold` since the last sweep are looked at, side by side with the previous capture and the art bible.
- Shots are uploaded to the `proofs` release as `sweep-<n>-<shot-id>.png`, plus `sweep-latest.json`, which the dashboard's "How it looks now" section reads:
  ```json
  { "number": 4, "when": "<ISO time>", "commit": "a41c9e2", "previous": { "number": 3, "when": "<ISO time>" },
    "shots": [ { "id": "s01-entrance", "about": "Level 1 corridor entrance", "now": "<url of sweep-4 png>",
                 "before": "<url of sweep-3 png>", "change": 0.18, "fixes": [20] } ],
    "notes": [ { "shot": "s01-entrance", "kind": "fix", "text": "Panels read colder than the palette. Filed #20." } ] }
  ```
  `change` is the fraction of pixels that differ from the previous sweep; `kind` is `fix` or `pending-ok`.

**3. Filing fixes without duplicates.** For each problem a sweep finds, the orchestrator first checks, in order:
1. Is the PR that caused it still open? Request changes there.
2. Is there already an open task for this asset or shot? Add to it.
3. Otherwise file one task: `type:fix`, `priority:high`, `source:sweep`, the owning lane, the before/after shots in the description, and one concrete instruction ("raise ambient energy 0.3 → 0.5 in environment.tres; emissive panels clash with the palette, see s01").

One problem, one task. Several problems in one asset go in one task.

**4. Taste calls go to Nefer.** If a fix is a matter of taste rather than a clear miss against the art bible, it's logged as a `pending-ok` decision with the shots attached. Work does not wait; the fix ships on the orchestrator's best judgement and is reverted if Nefer overrules.

**5. Keeping shots current.** When a task adds a level, enemy, weapon or screen, the orchestrator adds a reference shot for it in the same review.

## Recovery: stuck tasks
Laptops sleep, CLIs crash, quotas run out mid-task. Work must survive that.

**Workers push often.** Push the task branch after every finished plan step, with the status comment updated. A takeover then loses at most one step.

**Quota runs out mid-task.** Push, set the heartbeat to `quota: limited until <time>`, keep the claim if the reset is under 60 minutes away. If it's longer, release the task yourself: remove `agent:<id>`, set `status:ready`, add a `**Released:**` line to your status comment saying where you stopped.

**A worker goes offline holding a task** (no heartbeat for 20 minutes). The orchestrator releases it:
1. Removes the `agent:` label, sets `status:ready`, adds `resume`.
2. Comments: `Released from <id> (offline since <time>). Branch task/<n>-<name> has the work so far.`

**A task sent back for conflicts** (`resume`, a comment on its PR from `scripts/merge-pr.mjs`): check out its branch, run `node scripts/agent-tools.mjs sync` (merges `origin/main` and keeps main's `*.uid`/`*.import` automatically; on code conflicts, edit out the conflict markers keeping both sides' intent and run `node scripts/agent-tools.mjs sync` a second time to complete the merge), run the tests, push to the same PR, set `status:review`.

**Taking over a `resume` task.** Check out the existing branch instead of starting fresh and run `node scripts/agent-tools.mjs sync` first so you are up to date with `origin/main`. Read the old status comment's plan and log, then post your own status comment (the newest one is the one the dashboard shows) and continue from the first unticked step. Remove `resume` once you've pushed.

**Two failed attempts.** When a task's second attempt ends released (not a usage limit) or blocked, the runner stops re-queuing it: `status:blocked` + `needs:rescope` instead of `status:ready` + `resume`. The orchestrator re-scopes it before anyone tries again.

**The original worker comes back** and finds its task released: it does not push to that branch. It pushes any local work to `task/<n>-<name>-orphan-<id>`, mentions it in a comment on the issue, and picks a new task. The new owner decides whether anything there is worth taking.

## Broken main
Branch protection requires PRs to be up to date with `main` and the build check to pass, so a red `main` should be rare. When it happens anyway:
1. The orchestrator stops merging and finds the first red commit.
2. It reverts that commit in a PR and merges it as soon as the build is green. No review needed for a pure revert.
3. It reopens the task that caused it with `priority:high` and the failing log in a comment.
4. Workers rebase their branches on the fixed `main` before their next push.

Fixing forward is allowed only if the fix is one obvious line; otherwise revert first, then fix.

The fix PR is titled `#<issue> Broken main: <what>` (or `Revert ...`) on an `orch/` branch: `merge-pr.mjs` lets only those through while main is red; everything else waits.

## Third-party assets
Anything not made by the swarm (sounds, textures, fonts, models, code snippets) needs:
- a licence that allows it: **CC0** preferred; **CC-BY** fine with credit; nothing "non-commercial", "no derivatives" or of unknown origin;
- a line in `CREDITS.md` in the same PR, and the PR's **Third-party assets** section filled in.

Missing credit = sent back.

## Playtests
Humans playtest with the **Play** button and report through the **Playtest notes** issue form. The orchestrator turns each report into tasks (one problem, one task, severity becomes priority) and closes the report with links to them. Feel problems go to the lane that owns the feel; design questions become Decisions.

## Dependencies
The orchestrator writes `Depends on #9, #12` in a task's description when it needs other tasks first.
Workers only claim tasks whose dependencies are all closed.

## Task size
60–90 min of agent work. The orchestrator splits anything bigger before marking it ready. Big tasks burn quota, collide with other lanes and fail review more often; tiny ones pay the fixed per-task cost (prompt, repo reading, proof, review) for little work.

## References first
Anything the player sees or hears (lanes `feel`, `art`, `ui`, `enemies`, `levels`) starts from references: games that do it really well, broken down and matched in our style (`kb/guides/references.md`, NEFER's quality standard in `design/VISION.md`). Check `kb/references/INDEX.md` first; research only what isn't there; add your breakdown so the next task reuses it. Never commit third-party images, video or sound.

## Task description (written by the orchestrator)
The first paragraph is a plain-English summary a non-programmer understands; the dashboard shows it. Then:

```markdown
Spawn fodder enemies in growing waves so the player has to keep fighting to survive.

Depends on #9

**Done when**
- waves of 3, 5, 8 fodder spawn from spawn points in Level1
- next wave starts 5 s after the last enemy dies
- proof: headless capture of wave 2 in progress
```
Visual and audio tasks add a **Reference** line: the existing `kb/references/` breakdown to follow, or "research: <topic>, e.g. look at DOOM Eternal and Hi-Fi Rush" when none exists yet.

## Status comment (one per task, edited in place)
On claim, the worker posts ONE comment on the issue and keeps editing it. It must start with the marker line.

```markdown
<!-- swarm:status -->
**Plan**
- [x] Add EnemyFodder scene with NavigationAgent3D
- [ ] Chase state: path to player every 0.25 s
- [ ] Melee state: lunge + damage within 1.6 m
- [ ] Headless capture for proof

**Now:** wiring chase state into NavigationAgent3D (step 2/4)

**Log**
- 2026-12-06T10:12Z claimed
- 2026-12-06T10:20Z scene + nav agent added
```

- `**Now:**` is what the dashboard shows live on the agent card. Update it at every step.
- When blocked, add `**Blocked:** <reason>` and set `status:blocked`.
- Log timestamps are ISO-8601 UTC.

## Tests
Where a "Done when" line can be checked by a machine, the task includes a headless Godot test for it under `game/tests/`. The build check runs the tests related to the PR's diff; the whole suite (4 shards) runs on the merge train, where about 8 reviewed PRs are tested together on current main, and on main itself. Nothing merges without a green train. Things only a human can judge (feel, looks) go to a milestone playtest instead.

**Locally, workers run only the related tests, never the whole suite** (2026-12-11): `node scripts/agent-tools.mjs test --changed` before pushing (it picks the tests related to the branch's diff vs `origin/main` and prints which), plus `--only <file,...>` for any test the task names. A new test must first be seen to fail without the fix. If CI fails on your PR, fixing it is part of your task.

## Pause switch
Adding the label `swarm:paused` to the heartbeat issue stops all claiming. Workers finish or abandon their current step, push their branch, keep sending heartbeats, and claim nothing until the label is removed. The orchestrator or a human uses this when something is going wrong.

## Merging
- Workers push to `task/<issue-number>-<short-name>` branches only. `main` is protected: no direct pushes.
- The orchestrator merges a PR on its own once review passes and the build check is green. Squash merge, message `#<n> <title>`.
- After each merge, open PRs that fall behind `main` are updated; a worker whose PR then conflicts fixes it as part of the same task.
- Nefer skims the Decisions thread and playtests milestones; he does not approve individual merges.

## Subagents
A worker may use subagents inside its own task (search, review its diff, variants). It never uses them to take other board tasks: one worker, one claimed task.

## Review
The orchestrator sends work back with a "Request changes" PR review. Each one counts against the worker's first-try rate on the dashboard.

## Growth and safeguards
`swarm/GROWTH.md` is part of this protocol: every task is measured, every PR leaves a lesson, repeats become tools, routing and estimates learn from results, rule changes are trials. Its safeguards are not optional:
- **Can't be done?** End it as `outcome:infeasible` with evidence (GROWTH S1). Never fake a pass.
- **Never touch protected files** (GROWTH S3) in an ordinary task. The `guard` check fails the PR.
- **Coordinate only on the board** (GROWTH S4).

## Quality gate
**Pending:** the `quality-gate` skill is not written yet (Nefer, 2026-12-07). Until it exists, skip this step; the orchestrator's own capture and test re-run still apply.

Every PR that changes what the player sees, hears or feels runs the `quality-gate` skill (`.claude/skills/quality-gate`) and pastes its verdict line. The orchestrator re-runs it on its own capture before merging. A FAIL is fixed or explained; it never merges silently.

## Pull request
Every PR uses `.github/pull_request_template.md`. The orchestrator rejects PRs that:
- lack a real **In the game** sentence and **Proof** image,
- touch files outside the task's lane without saying why,
- break a contract, or change one without a Contracts update,
- change how the lane works without updating its lane file,
- have no **Learned** line, or a **Quality gate** FAIL without an explanation.
- add a scene, effect, sound or UI the player should see or hear that nothing in the real game instances (a level, the player scene, an autoload or the HUD, reachable from `main_menu.tscn`). A proof or dev scene alone is not "in the game"; either wire it in or name the follow-up task that does (#702: six effect systems shipped this way and the build had no gunfire effects).
