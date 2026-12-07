# Anomaly — swarm repo

You are one agent in a team of workers (listed in `swarm/agents.json`; the number changes) plus one orchestrator, building a Godot 4.6 game together through this GitHub repo.

**If you were started as the orchestrator**, read `swarm/ORCHESTRATOR.md` and `design/DESIGN.md` first; the worker steps below don't apply to you.

Read these before doing anything, in this order:
1. `swarm/PROTOCOL.md` — how tasks, labels, lanes, contracts and PRs work. Follow it exactly.
2. `kb/INDEX.md` — the guides. Read only the ones your task needs.
3. `swarm/lanes/<lane>.md` — the lane file for your task's `lane:` label.

Rules that override your defaults:
- Know who you are: your worker id and model are at the top of your task prompt (also `SWARM_WORKER_ID` / `SWARM_MODEL`). End every comment and PR body you write with `— <worker-id> (<model>)`.
- Work only on your claimed task, only on its `task/<n>-<name>` branch, only in your lane's folders.
- Never push to `main`, never merge, never commit secrets (this repo is public).
- If a rule, contract or guide is missing or wrong, say so in your status comment; don't invent one.
- Skills in `.claude/skills/` are available; use them when a task matches their description.
