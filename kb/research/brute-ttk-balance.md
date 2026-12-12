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
- At the thresholds: 500 + 390 + 300 blast = 1190, so a full-health Brute (1200) survives with 10 HP. A test pins this with hits of exactly 500 and 390.
- With real pistol hits (75 each) the overkill adds up: 7 x 75 + 6 x 75 = 975, plus the 300 blast = 1275. The pistol weakpoint path therefore kills a Brute on the last tank shot, in about 5 s. That fits "weakpoints about 6 s" as a kill time, but "breaking both never kills by itself" only holds for exact-threshold damage. Avoiding it would need 12 shots or fewer (under 4.5 s) or a Brute above about 1300 HP; neither was in scope.

## Rage per Brute

`rage_gain_per_weakpoint_damage` = 0.1 per damage (full bar about 1000). Breaking both parts: old 700 weakpoint damage = 70 Rage; new 890 = 89 Rage at the thresholds, 975 = 97.5 Rage with pistol overkill. A Brute's weakpoints now nearly fill the bar on their own.
