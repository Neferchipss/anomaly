# Worker setup (Windows)

For NEFER, FURY and LEGION: everything one machine needs to run its two workers (one Claude, one Gemini).
Verified: _not yet. The rehearsal (`swarm/REHEARSAL.md`) is the first real run; fix this guide with what it finds._

## 1. Install the tools (once)
Every tool, its version and a check command is in `swarm/tools.json`. In PowerShell:
```powershell
winget install Git.Git GitHub.cli OpenJS.NodeJS.LTS Gyan.FFmpeg astral-sh.uv BlenderFoundation.Blender
git lfs install
pip install numpy scipy opencv-python shapely pyyaml
```
- **Godot 4.6.2**: download the Windows build, put it in e.g. `C:\Tools\Godot\`, rename the exe to `godot.exe`, add that folder to PATH. Install the 4.6.2 export templates from the editor (Editor → Manage Export Templates).
- **Blender MCP**: the `uv tool install` line in `swarm/tools.json` → `blender-mcp`, then enable its add-on in Blender.
- **Claude Code** and **Antigravity** (its CLI `agy` runs the Gemini workers): the install lines in `swarm/tools.json`. Log in to each once interactively (`claude`, then `agy`) with **your own subscription** (no API keys). Check with `agy models` that your account lists the model your Gemini worker uses (`swarm/agents.json`) and `agy usage` for its limits. Each person uses their own accounts; the limits are per account, so two agents on one account share it (`account` in `swarm/agents.json`).
- Check everything: run each `check` command from `swarm/tools.json`.

## 2. A GitHub token per machine (the safety part, GROWTH S2)
The workers never use your personal login. Each machine gets its own **fine-grained token** that can only do worker things:
1. GitHub → Settings → Developer settings → Fine-grained tokens → Generate.
2. **Repository access:** only this repo.
3. **Permissions:** Contents *read and write*, Issues *read and write*, Pull requests *read and write*, Metadata *read*. **Nothing else**: no Administration, no Actions write, no Secrets, no Workflows.
4. Expiry: the end of the project.
5. Log `gh` in with it: `gh auth login --with-token` and paste the token. Check with `gh auth status`.

With this token the agents can push branches, comment and open PRs, but can't change settings or touch any other repo. Workers' tools can't merge; only the orchestrator merges, and the merge audit checks every merge.

## 2b. Accounts and the orchestrator
- **GitHub accounts belong to machines.** Every agent on a machine (its workers, and the orchestrator on its machine) uses that machine's `gh` login. Several machines can share one account. Write each machine's account in `swarm/agents.json` → `machines.<id>.github`; the account needs write access to the repo (Settings → Collaborators).
- **Use a limited token, not your full login**, even on your own machine (step 2): the agents use it.
- **The orchestrator** runs on the machine in `swarm/agents.json` → `orchestrator.machine`: `node scripts/orchestrator.mjs --dry` (what would wake it), then `node scripts/orchestrator.mjs`. It's the only agent that merges; the merge audit checks every merge (swarm/GROWTH.md S3).

## 3. Get the repo
```powershell
cd C:\Work
gh repo clone <owner>/<repo> anomaly
cd anomaly
git lfs pull
```
The runner makes one extra checkout per worker in `..\anomaly-swarm\<worker-id>\` (git worktrees), so the two workers on a machine never step on each other. Logs go to `..\anomaly-swarm\logs\<worker-id>\`.

## 4. Keep the machine awake
Workers stop when the machine sleeps. For a session, on AC power:
```powershell
powercfg /change standby-timeout-ac 0
powercfg /change hibernate-timeout-ac 0
```
(Set them back afterwards, e.g. `30`.) Lid closed: Control Panel → Power Options → "Choose what closing the lid does" → Do nothing.

## 5. Run the two workers
Two PowerShell windows in the repo folder, one per worker. Ids are in `swarm/agents.json` (`fury-claude`, `fury-gemini`, …).
```powershell
git pull
node scripts/worker.mjs --worker fury-claude --dry     # first: what would it take? changes nothing
node scripts/worker.mjs --worker fury-claude           # the session (8 h by default; --hours 4 for shorter)
```
Second window: the same with `fury-gemini`. Stop a worker with **Ctrl+C**: the agent pushes as it goes, and a task it didn't finish is released for the next worker (or resumed by this one next time).

**Switching a worker's model** (models change): for one session, add `--model <name>` (names in `swarm/agents.json` → `models`); to make it stick, change that worker's `model` word in `swarm/agents.json`. A new model needs an entry there (tiers, council, label) and its CLI args in `swarm/runner.json` → `models`. The worker's heartbeat reports the model it runs, so the dashboard and council seats follow automatically.

What you'll see: one line per event (claimed, result, waiting). The dashboard shows the rest. If a worker hits its usage limit it reads the reset time from the message, waits by itself, checks which model it's on again (plans can fall back to a weaker one) and picks up after.

## 6. Adding workers or models
The crew size and models change freely; see `swarm/GROWTH.md` → New models and new workers.
- **More workers on a machine:** add a line per worker to `swarm/agents.json` → `workers` (unique id), re-run `node scripts/bootstrap.mjs`, open one more PowerShell window per worker. Each gets its own checkout automatically. Mind the machine: every worker running Godot or Blender at once needs RAM and GPU memory.
- **A new model** (e.g. Carbon): add it to `models` in `swarm/agents.json` from the `_new_model` template (it starts execution-only, off councils) and its CLI args to `swarm/runner.json` → `models`. It earns more from its numbers.

## 7. When something looks wrong
| Symptom | Do |
|---|---|
| `gh is missing or not logged in` | step 2 again |
| Worker says `nothing claimable` for a long time | normal if the queue is empty; the orchestrator refills it. Check the dashboard's "Ready to claim" tile |
| The agent CLI exits immediately | run it by hand once (`claude` / `agy`) to check it's logged in; read the newest file in `..\anomaly-swarm\logs\<id>\` |
| A task stays "claimed" by a stopped worker | the orchestrator releases it after 20 min; nothing to do |
| Anything weird on the board | add `swarm:paused` to the heartbeat issue: every worker stops claiming |
