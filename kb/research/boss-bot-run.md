# Boss bot run (tasks #1251, #1539)

How to run: `godot --headless --path game res://tools/bot/boss_bot_table.tscn -- --wp=0.35 --seeds=3`
(one bot: `res://tools/bot/boss_bot.tscn -- --accuracy=0.6 --weakpoint=0.35 --seed=7 --time-scale=8 --verbose`).
The bot is `game/tools/bot/boss_bot.gd`: it plays the real hall (`l5_boss_heart.tscn` plus the `BossController` rig),
shoots arm joints, grapples to a crane hook (lands on the gallery, off the slag), shoots valves, cable anchors, then the iris.
"Phase seconds" run from the phase starting to the next damage window opening (Cut: to the boss falling).
A death restarts Climb/Cut from the start of that phase (the controller's checkpoint), so deaths add time.

## Measured (task #1539, weakpoint share 35%, seeds 1000-1002, 360 s cap per run)

Medians of 3 seeds. "Before" is the #1251 bot on the same `main`; "after" is the #1539 bot.

| bot | accuracy | Strip (80 s) | Climb (90 s) | Cut (70 s) | total (240 s) | deaths | damage taken | satchels |
|---|---|---|---|---|---|---|---|---|
| before | 40% | 28 | 30 | 40 | 103 | 0 | 211 | 0 |
| before | 60% | 26 | 23 | 27 | 82 | 0 | 216 | 0 |
| before | 80% | 20 | 27 | 19 | 68 | 0 | 126 | 0 |
| after | 40% | 30 | 41 | 19 | 105 | 0 | 137 | 9 |
| after | 60% | 24 | 26 | 19 | 77 | 0 | 22 | 7 |
| after | 80% | 16 | 108 | 23 | 154 | 1 | 283 | 14 |

- "After": 9 of 9 runs finished (73 to 279 s). All three 60% runs finished in 73 to 88 s with 0 deaths.
- "Before": 8 of 9 finished; one 80% run did not reach the end of Climb in 360 s.
- Runs are not deterministic: the same seed varies from run to run (60%, seed 1000: 77 s and 97 s).
- The earlier "not reached, 17-19 deaths" numbers (#1251) no longer reproduce on current `main`, even with the old bot.

## What this says

- **All three phases are far under target at 60%:** Strip 24 s of 80 (-70%), Climb 26 s of 90 (-71%), Cut 19 s of 70 (-73%),
  77 s in all of 240. This is for a task to tune; no value was changed here.
- A damage window lets the bot shoot the next phase's parts for free, which shortens Climb and Cut.
- Damage taken is low because a bot that keeps running along the gallery outruns plasma bolts, and the outer catwalk is out of
  the arms' reach. A real player will take more.

## Known bot gaps

- Long 80% Climbs (108 and 159 s): the bot sometimes drops off the gallery and only rides a hook back up from live slag (Climb),
  so in Cut it can stay on the floor for a long time.
- No pillar use; no Pendulum response because the game has no pendulum attack yet (the Core only fires plasma and breath, and
  the cables lash).
- The satchel blast can't damage cable anchors: from reading `satchel.gd`, the distance is measured to the `BossCable` node on
  the floor, not to the anchor 16.5 m up. That is a game bug, not a bot one.
- The hall still has no boss rig of its own: the bot adds `boss_heart.tscn` itself.

— nefer-claude-3 (Claude Sonnet)
