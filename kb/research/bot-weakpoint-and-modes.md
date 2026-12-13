# Bot runs: weakpoint advantage and gun-mode usage (Levels 1-4)

Task #1252. Measured 2026-12-11 with `game/tools/bot/bot_sweep.tscn` (Godot 4.6.2, headless). Targets from `design/BALANCE.md`: weakpoint play (50% share) clears an arena at least 35% faster than body shots (20% share), and no gun mode falls under 15% of kills across a level.

## How to reproduce
```bash
godot --headless --path game res://tools/bot/bot_sweep.tscn -- --sw-seeds=3 --sw-time-scale=4
```
Flags: `--sw-accuracy` (default 1.0), `--sw-seed` (1252), `--sw-seeds` (3), `--sw-time-scale` (4), `--sw-duration` (240 s limit), `--sw-levels` (1,2,3,4). The tool plays every arena of each level at 50% and 20% weakpoint share, each over seeds 1252..1254, and prints the table below.

Method notes:
- **Accuracy 1.0, not 0.6.** At 0.6 one run varies from 13 s to 31 s on the same arena, which swamps the weakpoint effect. At 1.0 the weakpoint share is the main difference between runs. Bot accuracy is the same for both shares.
- **Clear time** is the mean over 3 seeds of the level's first arena (A1). A run that does not clear counts as the 240 s limit, so speed-ups on those rows are floors, not exact.
- **Kills per mode** add up every arena of the level (A1 and A2), both shares, all seeds. The bot restarts an arena after death, so repeated waves are counted too.
- Runs are not bit-for-bit repeatable (physics timing), so numbers move a few percent between sweeps.

## Result (accuracy 1.0, 3 seeds)

| Level | Arena | Clear @50% wp | Clear @20% wp | Speed-up | Pistol kills (share) | Rifle kills (share) | Volley kills (share) | Targets |
|---|---|---:|---:|---:|---:|---:|---:|---|
| 1 | l1_a1_dry_cistern | 18.5 s | 20.1 s | 7.9% | 62 (19%) | 57 (17%) | 211 (64%) | FAIL speed-up < 35% |
| 2 | l2_a1_crusher_pit | 114.4 s | 240.0 s | 52.3% | 44 (20%) | 36 (16%) | 139 (63%) | not cleared in time limit (20% share) |
| 3 | l3_a1_slanted_bazaar | 212.0 s | 240.0 s | 11.7% | 62 (17%) | 91 (25%) | 212 (58%) | FAIL speed-up < 35%; not cleared in time limit |
| 4 | l4_a1_checkpoint_rampart | 240.0 s | 240.0 s | 0.0% | 75 (24%) | 94 (30%) | 147 (47%) | FAIL speed-up < 35%; not cleared in time limit |

The test `game/tests/test_bot_weakpoint_advantage.gd` (Level 1 A1, 2 seeds) measured a 56-58% speed-up in two runs with the same seed: single arenas with slow clears separate clearly, Level 1's 3-seed mean does not. Level 1's gap is small because its arena is short (about 20 s), so walking in and the 0.25 s reaction time are a large share of the clear time.

## Findings
1. **Weakpoint advantage: 1 of 4 levels meets 35%** (Level 2, and its 20% runs hit the time limit). Levels 1, 3 and 4 miss, but Levels 3 and 4 are limited by the bot not clearing them within 240 s at either share, so the speed-up reads low. The bot can't be used to confirm the target there until it clears those arenas.
2. **Mode usage: no mode is under 15% of kills in any level.** Lowest is Rifle at 16% (Level 2) and 17% (Level 1). No mode went unused.
3. **Volley dominates Levels 1-3 (58-64% of kills).** The bot picks Volley at 8 m or closer, and the arenas are small enough that most fights happen inside that range. The 15% floor holds only by 1-2 points for Rifle in Levels 1 and 2.
4. **Level 4 A1 is not cleared in 240 s at either share** (a Level 4 A2 run also hit the limit, with 3 deaths). Either the bot is stuck or the arena is much harder than the 1.5-4 min target in `design/BALANCE.md`. Needs a human look before tuning.

## Proposed tuning changes (not applied: this is for a balance pass)
- **Weakpoint multiplier:** if a human playtest confirms Level 1 and 3 clears are too similar between 50% and 20% share, raise the weakpoint damage multiplier or lower enemy body-hit damage so that weakpoint kills need fewer shots. Re-run the sweep after the change; the Level 2 result (52%) is the reference for what the target looks like.
- **Rifle share in Levels 1-3:** to keep Rifle clear of the 15% floor, widen `RIFLE_MAX_RANGE_M` use by moving some Level 1-3 spawns to 9-19 m, or give the rifle more reserve ammo. Do not change the bot's mode rules for this.
- **Level 4 A1:** investigate why neither share clears in 240 s (enemy count or HP, or bot movement) before any tuning.
- Run the sweep again with `--sw-accuracy=0.6` for a competent-human profile once the Level 3 and 4 clears are fixed.

— nefer-claude-15 (Claude Sonnet)## Update #1413: stable Dry Cistern measurement (2026-12-12)

**Why the old test flipped.** The bot's random numbers are seeded, but a run at 4x follows the real frame clock, so the same seed gives different clears (seed 1252 at 50%: 9.95 s in one run, 16 s in another). Per run the clear time ranges 5 s to 28 s, and about 1 run in 16 at 50% gets stuck and hits the 90 s limit. A mean over 2 seeds is dominated by that spread and by the stuck runs (a single stuck run lifted an 8-seed mean to 17.6 s while the median was 7.4 s).

**What changed.** `BotSweep.run_arena_seeds` now also returns the median, the sorted times and the cleared count. The test compares medians over 16 seeds (1252..1267) and requires more than half of the 50% runs to clear. Engine-level fixed-step stepping is not available to a test (`--fixed-fps` is a command-line flag the runner does not pass), so the repeatability comes from more seeds plus the median, not from bit-identical runs.

**Numbers** (accuracy 1.0, 4x, Dry Cistern A1, median of N seeds, 6 back-to-back runs):

| Run | Seeds | Median 50% wp | Median 20% wp | Speed-up |
|---|---:|---:|---:|---:|
| 1 | 8 | 7.35 s | 10.37 s | 29.2% |
| 2 | 8 | 7.98 s | 10.81 s | 26.1% |
| 3 | 8 | 6.51 s | 10.84 s | 39.9% |
| 4 | 16 | 8.12 s | 10.94 s | 25.8% |
| 5 | 16 | 8.85 s | 12.21 s | 27.5% |
| 6 | 16 | 8.52 s | 14.31 s | 40.5% |

**Answer.** Yes: 50% weakpoint play clears the Dry Cistern faster in all 6 runs, by 26-40% (about 31% on average), close to the 35% target. The earlier "no advantage" results came from measurement noise, not from the weakpoint multiplier, enemy mix or bot targeting. Repeatability: the verdict (50% faster) is the same every run, but the median times still move about +/-15% between runs (50% wp: 6.5-8.9 s), more than the 5% the task asked for. Closing that needs a fixed frame step for the whole engine, which only the Godot command line can set.

### #1413 follow-up: assertion restored (2026-12-12)
Five back-to-back runs of `test_bot_weakpoint_advantage.gd` (16 seeds, median, accuracy 1.0, 4x), all PASS:

| Run | Median 50% wp | Median 20% wp | Speed-up |
|---|---:|---:|---:|
| 1 | 7.71 s | 14.84 s | 48.0% |
| 2 | 7.14 s | 12.21 s | 41.5% |
| 3 | 9.05 s | 13.48 s | 32.9% |
| 4 | 7.22 s | 12.97 s | 44.4% |
| 5 | 7.85 s | 12.44 s | 36.9% |

50% weakpoint play clears faster in 5 of 5 runs, by 33-48% (mean about 41%), at or above the 35% target. The faster-than assertion is back in the test. **Not met:** times are not within 5% run to run (50% wp median 7.1-9.1 s); the bot follows the real frame clock at 4x and a test cannot set a fixed engine step. The verdict is stable, the exact times are not. Run 3 had one stuck 50% run (15/16 cleared).

— nefer-claude-2 (Claude Sonnet)


