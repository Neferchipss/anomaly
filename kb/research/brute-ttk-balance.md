# Brute weakpoint TTK balance (task #1687)

`design/BALANCE.md`: Brute TTK, weakpoints (pistol) about 6 s. The balance test measured 3.00 s (target 4.5-8 s) and carried it as a known gap since #614.

## Change (`game/core/tuning.gd` defaults; `tuning.tres` has no override)

| Value | Old | New |
|---|---|---|
| `brute_drum_break_damage` | 400 | 500 |
| `brute_tank_break_damage` | 300 | 390 |

Both stay at or below 500, so a Rage shot (500 on a weakpoint) still breaks either one outright.

## Measured (`test_balance_targets.gd`: pistol 75 per weakpoint hit, 3 shots/s, 12-round mag, 1 s reload)

| | Shots | Time |
|---|---|---|
| Old: drum 6 + tank 4 | 10 | 3.00 s |
| New: drum 7 + tank 6 | 13 | 5.00 s (12 shots at 3/s, plus the reload) |

The Claw gap stays in `KNOWN_GAPS`; the Brute entry is removed, so a miss is now a hard failure.

## Health accounting (checked in `brute.gd` / `enemy_weakpoint.gd`)

Weakpoint damage is dealt to health in full, and the tank blast is 25% of max health (300 of 1200).
- 7 pistol hits (525) break the drum and leave the Brute at 675 HP.
- 6 more on the tank (450) leave 225 HP and detonate it; the 300 blast then kills the Brute.
- So the pistol weakpoint path is a kill: 975 + 300 = 1275 over 1200 HP, on the 13th shot, in about 5 s. That is the intended result (orchestrator decision on PR #1692): the "weakpoints about 6 s" target in `design/BALANCE.md` is a time to kill, and it replaces the task's "breaking both doesn't kill" requirement. `test_brute_part2.gd` pins this sequence with real pistol damage.

## Rage per Brute

`rage_gain_per_weakpoint_damage` = 0.1 per damage (full bar about 1000). Breaking both parts with the pistol: old 10 hits = 750 weakpoint damage = 75 Rage; new 13 hits = 975 = 97.5 Rage. A Brute's weakpoints now nearly fill the bar on their own.
