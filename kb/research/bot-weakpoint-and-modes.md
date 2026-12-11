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

— nefer-claude-15 (Claude Sonnet)
