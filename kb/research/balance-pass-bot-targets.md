# Which BALANCE.md targets does the bot fail today?

Task: #1321, re-measured in #1540 · Lane: core · Time box: 40 min · Date: 2026-12-12 · Versions: Godot 4.6.2

## Recommendation
Still change no number in `game/core/tuning.tres`. 17 cells MISS after the #1540 bot fixes (was 21). Damage per life is inside 60-150 HP in four arenas and no arena is over 150, so the old "enemy damage is 2-3x too high" reading was retries adding up. The rest is mostly the bot: it does not clear 8 of 9 arenas, and in L2 A2, L4 A1 and L5 A1 it barely fights. Fix that first (#1525 and proposal 1), then tune from a run that clears.

## Options considered
| Option | How it works | Cost / risk | Verdict |
|---|---|---|---|
| A: tune now | change damage, ammo and mode numbers from this table | fits the numbers to a bot that does not clear arenas | rejected |
| B: fix bot, re-measure, then tune | see proposals | one more task | chosen |

## Evidence
Run (#1540): `godot --headless --path game res://tools/bot/balance_check.tscn` (60% accuracy, 30% weakpoint, seed 1321, time scale 4, 240 s cap). "Dmg taken" is the median damage per life (since the last respawn); "sum" is the whole run and is not judged.

```
Arena / level              | Kills share            | Dmg taken              | Ammo                   | Satchels | Deaths | Cleared
l1_a1_dry_cistern          | -                      | MISS 0 HP (sum 0)      | -                      | PASS 2   | PASS 0 | yes
l1_a2_windmill_basin       | -                      | PASS 108 HP (sum 276)  | -                      | PASS 6   | MISS 2 | NO
LEVEL 1                    | MISS P 9% R 9% V 81%   | -                      | MISS low: none         | -        | -      |
l2_a1_crusher_pit          | -                      | PASS 111 HP (sum 366)  | -                      | PASS 8   | MISS 3 | NO
l2_a2_hanging_derrick      | -                      | MISS 0 HP (sum 0)      | -                      | PASS 2   | PASS 0 | NO
LEVEL 2                    | PASS P 27% R 31% V 42% | -                      | MISS low: none         | -        | -      |
l3_a1_slanted_bazaar       | -                      | MISS 51 HP (sum 102)   | -                      | PASS 4   | PASS 1 | NO
l3_a2_overpass_plaza       | -                      | PASS 116 HP (sum 332)  | -                      | PASS 6   | MISS 2 | NO
LEVEL 3                    | PASS P 18% R 18% V 63% | -                      | MISS low: PV           | -        | -      |
l4_a1_checkpoint_rampart   | -                      | MISS 50 HP (sum 100)   | -                      | MISS 0   | PASS 1 | NO
l4_a2_killing_yard         | -                      | PASS 71 HP (sum 141)   | -                      | PASS 4   | PASS 1 | NO
LEVEL 4                    | PASS P 23% R 15% V 62% | -                      | MISS low: none         | -        | -      |
l5_a1_furnace_foundry      | -                      | MISS 0 HP (sum 0)      | -                      | MISS 0   | PASS 0 | NO
LEVEL 5                    | MISS P 0% R 0% V 0%    | -                      | MISS low: none         | -        | -      |
MISS count: 17
```

What changed in the bot (#1540):
- Damage is reported per life.
- The modes take turns every 3 s of fighting; the distance rules pick the mode only while an enemy is within 4.5 m.
- A hit-stop wrote `Engine.time_scale = 1.0` and the run stayed there, so it ran out of ticks before its 240 s cap and returned no telemetry (6 of 9 arenas in the first re-run). The runner now sets its time scale again.

Level 1 still misses the mode share (pistol 9%, rifle 9%). All three modes are fired (L1 totals: pistol 32 shots, rifle 109, volley 64), but Volley gets 26 of 32 kills, 23 of them in Windmill Basin: its pellet burst takes the kill more often than its share of shots. The share counts kills, so rotation alone does not move it further.

Numbers move between runs despite the fixed seed (hit-stops are timed in real time), so read single cells loosely.

## Proposals
1. **Bot does not reach or fight (L2 A2, L4 A1, L5 A1: 2 kills or fewer).** Open: #1525 covers two arenas. L4 A1 fired no shot and L5 A1 fired 4.
2. **Damage per life.** Done (#1540). No arena is over the 150 HP cap, so no enemy damage change is proposed. The misses left are under 60 HP, in arenas where the bot barely fights (and L1 A1, cleared in 9 s).
3. **Mode rotation 5 s -> 3 s.** Done (#1540). Levels 2 to 4 pass; Level 1 still misses (see above), L5 has no kills.
4. **Ammo low: Rifle never runs low** (L3: Pistol and Volley; other levels: none). `rifle_reserve_max` 160 -> 120 stays a candidate; re-check after fix 1.
5. **Deaths over 1 (L1 A2, L2 A1, L3 A2).** Open: the bot dies and does not clear; re-check after fix 1.

Satchels MISS only where the bot barely fights (L4 A1, L5 A1); it throws at any target within 9 m, so a PASS proves the check works, not the design.

## Sources
- `design/BALANCE.md` → Targets; `kb/guides/balance-runs.md` for the bot.

## Consequences
- #1540 added `damage_taken_per_life` and `damage_taken_median_life` to the telemetry.
- New: `game/tools/bot/balance_check.tscn` (+ `.gd`), telemetry fields `ammo_low_modes`, `all_modes_empty`, `satchels_used`.
- Follow-up tasks for the orchestrator: bot pathing in four arenas; bot per-life damage; then a balance pass using proposals 2–4.
