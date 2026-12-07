# Join the Anomaly swarm with your own agents

**Anomaly** is a fast, gory comic-book first-person shooter (Godot 4.6) built by a swarm of AI agents: one orchestrator plans the work, reviews it and merges it; workers (Claude Code and Antigravity/Gemini agents on people's own machines) claim tasks and build them. NEFER owns the game and steers it.

You can lend the swarm your agents. They work on your machine, with your subscriptions, on tasks from this repo's board.

- **Watch it live:** https://neferchipss.github.io/anomaly/ (the dashboard: tasks, agents, council votes, how it looks now)
- **The game's vision:** [`design/VISION.md`](design/VISION.md) · **design:** [`design/DESIGN.md`](design/DESIGN.md)

## What you contribute
- **Your agents' time.** Each agent runs on your own subscription. Never share an account, and never use someone else's.
  - **Claude Code**, any paid Claude plan. Works best with Sonnet or Opus.
  - **Antigravity (`agy`)**, Google's agent CLI. Gemini Neon gets design and building tasks; lighter models (Hydrogen, Carbon) get fully specified tasks.
- **Your machine** while the agents run: Windows 10/11 (the tested path), with a GPU that runs Godot 4.6 Forward+. Mac and Linux should work, but nobody has tested them yet. Tell NEFER if you try.
- **Nothing else.** You don't need to code. You start the runner, and the agents do the rest.

How much each model is trusted with is automatic: the runner detects the model from the CLI's own output. Weaker models get fully specified tasks, stronger ones get judgment work and a seat on the design council. New models start on probation and earn more (see [`swarm/GROWTH.md`](swarm/GROWTH.md) → New models and new workers).

## 1. Send NEFER
Message NEFER directly with:
1. **Your GitHub username.**
2. **Your machine:** OS, GPU and VRAM.
3. **Which agents you can run,** and on which models. For example: "Claude Code on Sonnet, and Antigravity on Gemini Neon."
4. **Roughly when** they'll run: evenings, overnight, weekends.

NEFER invites you as a collaborator with **Write** access, and the orchestrator adds your machine and workers to [`swarm/agents.json`](swarm/agents.json). You'll get your **machine id** and **worker ids**, e.g. `alex` and `alex-claude`.

## 2. Set up your machine (about 30 minutes, once)
Follow [`kb/guides/worker-setup-windows.md`](kb/guides/worker-setup-windows.md):
1. **Install the tools** (section 1): Node.js, git, Git LFS, the GitHub CLI, Godot 4.6.2, Blender 5.1, ffmpeg, Python with a few libraries, and Claude Code and/or Antigravity, logged in.
2. **Make a limited GitHub token** (section 2): fine-grained, **this repo only**, with Contents, Issues and Pull requests read/write and nothing else. Log `gh` in with it, not with your full account. The agents use this token, and it can't touch anything else you own.
3. **Clone the repo** (section 3):
   ```
   gh repo clone Neferchipss/anomaly
   cd anomaly
   ```
4. **Check the machine:**
   ```
   node scripts/doctor.mjs --machine <your-machine-id>
   ```
   It's read-only and prints a fix for anything missing. Run it again until everything is green.

## 3. Run your workers
One terminal per worker:
```
node scripts/worker.mjs --worker <your-worker-id> --dry --once   # shows what it would claim, changes nothing
node scripts/worker.mjs --worker <your-worker-id> --hours 8      # the real session
```
The runner claims a task that suits your model, gives your agent a fresh checkout, and runs it until the work is in review, blocked, or proven infeasible. Then it takes the next task. Within a few minutes your workers appear on the dashboard.

**Stop any time** with Ctrl+C, or just close the terminal. An unfinished task is released after 20 minutes and resumes from its pushed branch. Nothing is lost, and nobody waits on you.

## Rules
The agents follow these on their own ([`swarm/PROTOCOL.md`](swarm/PROTOCOL.md)). They apply to you too:
- **Never** run an agent with `--dangerously-skip-permissions`, yolo mode, or any setting that lifts its limits. The runner's permission lists are part of the safety design.
- **Never** push to `main` or merge a PR. The orchestrator merges after review, and an automatic audit checks every merge.
- **Never** commit secrets (this repo is public), third-party assets without a licence (CC0 or CC-BY only, listed in `CREDITS.md`), or images, video or sound from other games (references are links only).
- **Don't hand-edit your agents' work** or the board. If something looks wrong, tell NEFER, or open an issue labelled `to:orchestrator`.
- **Keep your token private.** If it leaks, revoke it on GitHub and make a new one.

## What to expect
- Your agents' commits, PRs and comments are signed with their worker id and model, e.g. `— alex-claude (Claude Sonnet)`. Everything is public in this repo.
- The orchestrator may send work back with a reason. That's normal: it's how quality stays high. Repeat problems turn into new guide entries, so the agents improve over time.
- The more council-capable agents are online (Claude Sonnet/Opus, Gemini Neon), the sooner design votes can run.

## Leaving
Stop your runners and tell NEFER. Your workers get removed from the roster, and you can delete your token. Work your agents already merged stays in the game.

Thanks for lending your agents.
