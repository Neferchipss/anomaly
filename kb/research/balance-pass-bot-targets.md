# Which BALANCE.md targets does the bot fail today?

Task: #1321 · Lane: core · Time box: 40 min · Date: 2026-12-12 · Versions: Godot 4.6.2

## Recommendation
Change no number in `game/core/tuning.tres` yet. 21 of 41 cells MISS, but most come from the bot, not the tuning: four arenas end with 0 damage taken and no clear (the bot never fights), and the other arenas count damage across 2–4 deaths. Fix the bot first (proposals 1–3), then re-run `balance_check.tscn` and tune from a run that clears.

## Options considered
| Option | How it works | Cost / risk | Verdict |
|---|---|---|---|
| A: tune now | lower enemy damage until 60–150 HP | fixes the wrong thing; bot deaths dominate | rejected |
| B: fix bot, re-measure, then tune | see proposals | one more task | chosen |

## Evidence
Run: `godot --headless --path game res://tools/bot/balance_check.tscn` (60% accuracy, 30% weakpoint, seed 1321, time scale 4, 240 s cap). Satchel throwing and low-ammo/satchel telemetry were added to the bot in this task.

```
Arena / level              | Kills share            | Dmg taken   | Ammo         | Satchels | Deaths | Cleared
l1_a1_dry_cistern          | -                      | MISS 204 HP | -            | PASS 4   | PASS 1 | yes
l1_a2_windmill_basin       | -                      | MISS 480 HP | -            | PASS 8   | MISS 3 | NO
LEVEL 1                    | MISS P 11% R 26% V 64% | -           | MISS low: V  | -        | -      |
l2_a1_crusher_pit          | -                      | MISS 312 HP | -            | PASS 6   | MISS 2 | yes
l2_a2_hanging_derrick      | -                      | MISS 0 HP   | -            | PASS 2   | PASS 0 | NO
LEVEL 2                    | PASS P 16% R 26% V 58% | -           | MISS low: V  | -        | -      |
l3_a1_slanted_bazaar       | -                      | MISS 0 HP   | -            | PASS 2   | PASS 0 | NO
l3_a2_overpass_plaza       | -                      | MISS 484 HP | -            | PASS 10  | MISS 4 | NO
LEVEL 3                    | MISS P 7% R 18% V 76%  | -           | MISS low: V  | -        | -      |
l4_a1_checkpoint_rampart   | -                      | MISS 0 HP   | -            | PASS 3   | PASS 0 | NO
l4_a2_killing_yard         | -                      | MISS 402 HP | -            | PASS 8   | MISS 3 | NO
LEVEL 4                    | PASS P 25% R 30% V 45% | -           | MISS low: V  | -        | -      |
l5_a1_furnace_foundry      | -                      | MISS 30 HP  | -            | PASS 2   | PASS 0 | NO
LEVEL 5                    | MISS P 67% R 33% V 0%  | -           | MISS low: none | -      | -      |
MISS count: 21
```

## Proposals (none applied: each depends on a bot fix first)
1. **Bot stuck, 4 arenas (L2 A2, L3 A1, L4 A1, L5 A1: 0–30 HP, not cleared).** Not a tuning issue; the bot does not reach or fight. Follow-up bot task: entry/pathing for those arenas.
2. **Damage 204–484 HP (5 arenas, 2.0–3.2x the 150 cap).** Includes damage from retries after each death. Proposal after fix 1: count damage per life, then if still above 150 lower `player_damage_scale`-type enemy damage by 30% (exact key chosen after re-measure).
3. **Mode share (L1 pistol 11%, L3 pistol 7%, L5 volley 0%).** The bot's range rule (volley ≤ 8 m, rifle ≤ 19 m) picks the mode, so shares reflect bot habit. Proposal: bot rotation interval `mode_rotate_interval_s` 5 → 3 before touching `tuning.tres`.
4. **Ammo low: only Volley runs low; Pistol and Rifle never do (L5: none).** Rifle reserve 160 is never drained by this bot. Proposal if it holds after fix 3: `rifle_reserve_max` 160 → 120.
5. **Deaths over 1 (L1 A2, L2 A1, L3 A2, L4 A2).** Same cause as 2.

Satchels PASS everywhere (2–10 per arena), but only because the new bot throws at any target within 9 m, so it proves the check works, not the design.

## Sources
- `design/BALANCE.md` → Targets; `kb/guides/balance-runs.md` for the bot.

## Consequences
- New: `game/tools/bot/balance_check.tscn` (+ `.gd`), telemetry fields `ammo_low_modes`, `all_modes_empty`, `satchels_used`.
- Follow-up tasks for the orchestrator: bot pathing in four arenas; bot per-life damage; then a balance pass using proposals 2–4.
