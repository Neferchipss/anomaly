# Boss bot run (task #1251)

How to run: `godot --headless --path game res://tools/bot/boss_bot_table.tscn -- --wp=0.35 --seeds=3`
(one bot: `res://tools/bot/boss_bot.tscn -- --accuracy=0.6 --weakpoint=0.35 --seed=7 --time-scale=8 --verbose`).
The bot is `game/tools/bot/boss_bot.gd`: it plays the real hall (`l5_boss_heart.tscn` plus the `BossController` rig),
shoots arm joints, grapples to a crane hook (lands on the gallery, off the slag), shoots valves, cable anchors, then the iris.
"Phase seconds" run from the phase starting to the next damage window opening (Cut: to the boss falling).
A death restarts Climb/Cut from the start of that phase (the controller's checkpoint), so deaths add time.

## Measured (weakpoint share 35%, 3 seeds per row, 360 s cap per run, medians)

| accuracy | Strip (80 s) | Climb (90 s) | Cut (70 s) | total (240 s) | deaths | damage taken |
|---|---|---|---|---|---|---|
| 40% | 116 s (+45%) | not reached | not reached | not reached | 19 | 2537 |
| 60% | 75 s (-7%, within) | not reached | not reached | not reached | 17 | 2139 |
| 80% | 48 s (-39%) | not reached | not reached | not reached | 19 | 2537 |

Single runs that did finish: 40%: 116 / 47 / 89 s, total 260 s, 7 deaths. 60%: 54 / 32 / 261 s, total 355 s, 14 deaths.
80%: 45 / 25 / 181 s, total 258 s, 8 deaths. Run to run the spread is huge (a 60% bot, weakpoint 50%, seed 7, did not finish in 420 s, 23 deaths).
Satchels used: 0 (the bot does not throw them).

## What this says

- **Strip** (design 80 s): about 45 to 120 s, median inside +-30% at 60% accuracy. Fine.
- **Climb and Cut are not measurable yet.** The bot dies about every 15 s (plasma bolts, furnace breath, adds from the chutes) and a
  death resets the phase, so most runs never leave Climb inside 360 s. Where a run did finish a phase, Climb was 25 to 47 s
  (design 90 s: too short) because the damage window before Climb already lets the bot shoot the valves for free, and Cut
  was 89 to 261 s (design 70 s: dominated by deaths).
- The bot dodges, parries bolts and picks up health only crudely, so its deaths say more about the bot than about the fight.
  The one robust signal: **damage per second taken in Climb/Cut from adds and bolts is high enough that a mediocre player
  will loop on a phase restart**.

## Proposed tuning for the next balance pass (not applied here)

1. Climb (`boss_valve_hp` 400): the valves die in 25 to 47 s when the bot is alive, so raise it to about 800 (about 3x valve time
   with the 4 s free window) once survival is fixed; re-run the table.
2. Cut: do not change anchor/iris HP until the bot survives; first lower the add pressure in Climb and Cut (fewer or later
   Brutes/ScrapKites; `late_wave_delay_s` 35) or give a health pickup per phase. Then re-measure.
3. Strip: keep `boss_joint_hp` 300 (60% median 75 s is on target).
4. Make a death in Climb/Cut resume with the parts already destroyed (checkpoint keeps progress) if the phase loop proves
   too punishing for real players too.

## Bot gaps worth a later task

No satchel use, crude dodge, no cover, no use of the supply stations except health below 50%.
The rig is not wired into the hall by the game yet: the bot adds `boss_heart.tscn` itself and calls `begin()` when
`fight_started` fires.

— nefer-claude-6 (Claude Sonnet)
