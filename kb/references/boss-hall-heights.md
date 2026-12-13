# Boss hall heights: where the parts sit against the floor and the movement tools (#1604)

Goal: every part of the final boss you must hit sits at a height the hall's movement reaches, and the floor attacks read against the floor you stand on (D-004, DESIGN.md "Final boss").

## What the reference does
- **DOOM Eternal**, Icon of Sin fight. https://en.wikipedia.org/wiki/Doom_Eternal says the Slayer kills the Icon of Sin, and that he double-jumps, climbs walls, dashes and uses swing bars, portals and jump pads "to reach distant areas". What we take: the boss's weak parts are placed for the movement kit the player already has, so the climb to them is part of the fight, not a guess. (The page was read for this note; no footage was watched, so the exact layout of that arena is not claimed here.)

## Our numbers (the boss mounted at `BossAnchor`, the plinth top 1.5 m above the hall floor)
| Part | Height | How |
|---|---|---|
| Cable floor (`floor_y`) | 0 m, the hall floor | `boss_heart.tscn` puts each cable at local y -1.5 |
| Cable anchors | 16.5 m | `boss_anchor_height_m` above the cable's floor base, inside the 16-17 m hook + satchel band |
| Core base | 1.5 m, on the plinth | `Core` at local y 0 in `boss_heart.tscn` |
| Core valves | about 10.7 m | `BossCore.MODEL_SCALE` 1.16 (9.2 m above the base), inside the 9-11 m band |
| Core iris | about 6.8 m | follows the model scale; the breath and the plasma bolt aim from it at the target |

Pinned by `game/tests/test_boss_design_numbers.gd::test_mounted_at_the_anchor_parts_meet_the_hall`, which mounts the heart 1.5 m up like the stage does. Tests that mount the boss at y 0 would not see a wrong height, so new height checks belong in a mounted test.
