# Bot balance runs

Headless arena playthroughs driven by a scripted bot player (`res://tools/bot/bot_runner.tscn`) that records combat telemetry to `user://telemetry/<run>.json` and aggregates median / p90 metrics across N runs.

Verified for Godot 4.6.2, 2026-12-08 (`game/tools/bot/bot_runner.gd`, `scripts/agent-tools.mjs botrun`).

## 1. How to run

### CLI (humans, orchestrator, Claude workers)
```bash
node scripts/agent-tools.mjs botrun res://levels/test/arena_demo.tscn --runs 5
```
Optional flags (all accept `--flag value` or `--flag=value`):
- `--runs N` — number of runs to execute and aggregate (default `1`)
- `--duration S` — max simulated seconds per run before stopping (default `120`)
- `--accuracy A` — bot hit probability in `[0, 1]` (default `0.60`; test `0.40` / `0.60` / `0.80` per `design/BALANCE.md`)
- `--weakpoint W` — share of on-target shots aimed at weakpoints in `[0, 1]` (default `0.35`; test `0.20`–`0.50`)
- `--reaction R` — seconds after acquiring a new target before firing (default `0.25`)
- `--time-scale T` — simulation speed multiplier in `[0.5, 8.0]` (default `1.0`)
- `--seed N` — starting RNG seed (incremented by 1 per run for reproducible multi-run batches)

### Antigravity / Gemini workers (exact-command allow rule)
Write `.swarm/botrun.json` (git-ignored):
```json
{
  "scene": "res://levels/test/arena_demo.tscn",
  "runs": 5,
  "duration": 120,
  "accuracy": 0.6,
  "weakpoint": 0.35,
  "reaction": 0.25
}
```
Then run the exact allowed command:
```bash
node scripts/agent-tools.mjs botrun
```

### Direct single run in Godot
```bash
godot --headless --path game res://tools/bot/bot_runner.tscn -- --scene=res://levels/test/arena_demo.tscn --duration=60 --accuracy=0.6 --weakpoint=0.35 --reaction=0.25
```

## 2. How the bot plays an arena
- **Arena entry:** if the scene contains an idle `Arena`, the bot walks through the entrance into `TriggerVolume` to trigger lock-in naturally (with a fallback to `CheckpointSpawn` if blocked).
- **Cover movement:** moves between explicit `cover_marker` / `cover_point` group nodes or `CoverMarkers` / `CoverPoints` children; falls back to standable offsets beside `Cover/*` geometry (such as `arena_demo.tscn`) so any arena works without special setup.
- **Aim & firing:** selects the nearest living target with line of sight, waits `reaction_time_s` on target switches, rolls hit/miss against `aim_accuracy` (intentionally offsetting misses past the target silhouette so physics raycasts record genuine misses), and targets weakpoint `Hurtbox`es (or visor/head fallback) at `weakpoint_chance`.
- **Weapon management:** reloads empty magazines (and opportunistically reloads when low out of LOS), switches modes by distance (`<= 8 m` Volley, `8–19 m` Rifle, `> 19 m` Pistol) or when a mode runs dry, rotates modes periodically to exercise all three modes, and activates Rage when full.

## 3. What the numbers mean

Each run writes one JSON report to `user://telemetry/<run>.json`, collected solely from the `Events` autoload:

| Field | Meaning |
|---|---|
| `duration_s` / `arena_duration_s` | Total run time and time from `arena_started` to `arena_cleared` (or timeout). |
| `wave_clear_times_s` | Seconds elapsed per wave (1-based wave key -> time until next wave or `arena_cleared`). |
| `damage_dealt` / `damage_taken` | Sum of positive `hit_landed.damage` and `player_damaged.amount`. |
| `accuracy` | `damage_hits_landed / pellets_fired` (counts Volley's 8 pellets per shot; ignores 0-damage wall hits). |
| `weakpoint_hit_rate` | `weakpoint_hits / damage_hits_landed`. |
| `enemies_killed` / `kills_per_mode` | Total kills and kills attributed to each weapon mode (`pistol`, `rifle`, `volley`). |
| `deaths` | Count of `Events.player_died` emissions. |
| `ammo_used_per_mode` | Shots fired per mode (`pistol`, `rifle`, `volley`), plus `reloads` and `mode_switches`. |
| `rage_gained` / `rage_activations` | Cumulative positive `Events.rage_changed` gains (drain ignored), peak Rage, and activations. |

The `botrun` summary table reports **Median (p50)** and **p90** across all N runs:
- **Median** shows the typical run for that skill profile.
- **p90** exposes tail risk (stuck waves, bad spawn RNG, sudden death spikes, or ammo starvation in 1 out of 10 runs).

## 4. Which `design/BALANCE.md` targets they check

Run at least 5–10 runs per profile (e.g. `accuracy=0.60, weakpoint=0.35` for default competent play; compare `weakpoint=0.0` vs `weakpoint=0.50` for weakpoint advantage):

| `design/BALANCE.md` target | Bot-run metric & check |
|---|---|
| **Arena length** (`1.5–3 min`, big arenas `≤ 4 min`) | `arena_duration_s` median and p90; check `wave_clear_times_s` for stalled waves. |
| **Weakpoint advantage** (`≥ 35%` faster clear) | Compare `arena_duration_s` median at `--weakpoint 0.50` vs `--weakpoint 0.0` (same `--accuracy`). |
| **Damage taken per arena** (`60–150 HP`) | `damage_taken` median in `[60, 150]`; p90 should show pressure without constant wipes. |
| **Deaths per arena** (`0–1` on first attempt) | `deaths` median `0`, p90 `≤ 1`, and `Cleared` rate near 100% at default profile. |
| **Rage** (`1–2` activations/arena; none in Wave 1) | `rage_activations` median `1–2`; `rage_gained` pacing across waves. |
| **Ammo** (never dry in all 3 modes; each runs low) | `ammo_used_per_mode` vs `Tune.data.<mode>_reserve_max`; pistol stays infinite fallback. |
| **Mode usage** (no mode `< 15%` of kills) | `kills_per_mode` share across all arenas in a level. |

**Reminder (`design/BALANCE.md`):** bots measure relative tuning shifts and catch broken encounters, unwinnable waves, and ammo starvation. Human playtests stay the final word on game feel.

## 5. Math targets: `game/tests/balance/test_balance_targets.gd`

Pure computation from `Tune.data` (100% hits, no travel time, no scenes); runs inside `run_all.gd` in well under 2 s. To add a target:
1. Write a `static func check_<name>(t: Tuning) -> String` that returns `""` when the target holds, otherwise a message naming the target and the computed number (`"... is %.2f s, target <= 0.6 s"`). Reuse `fire_time`, `rifle_ttk`, `shots_to_deal`; add a helper next to them if you need a new calculation.
2. Add `func test_<name>() -> void: _verdict("<name>", check_<name>(Tune.data))`, and a line to `test_known_gaps_are_printed_table` so the number appears in the output.
3. If the target is already broken, add `"<name>": {computed, target, note}` to `KNOWN_GAPS`: the check then prints `WARN KNOWN GAP` and passes. Do not change tuning in the same PR; the orchestrator opens a balance pass. When a pass fixes it, delete the entry (the test prints a `NOTE` when a gap closes).
4. Prove it can fail: change one number in a scratch copy of `tuning.tres`, run the tests, paste the failing line in the PR, then revert.
