# Reveal reel: filming the game by itself

Verified for Godot 4.6.2 + ffmpeg on Windows with a GPU (Vulkan), 2026-12-14 (#2077).

## One command
From the repo root:

```
node game/tools/reveal/film.mjs
```

It films every shot of `game/tools/reveal/reveal.json` in Godot's Movie Maker mode (1920x1080, 60 fps, with sound) and writes into `build/reveal/` (git-ignored):

- `reveal.mp4`: all shots joined, in list order
- `contact-sheet.png`: one row per shot, six frames
- `<shot>.mp4` and `<shot>.still.png` per shot

| Option | Effect |
|---|---|
| `--shot name,name` | film only these |
| `--no-hud` | no HUD in any shot (a shot can also say `"hud": false`) |
| `--no-music` | sounds only, so one music track can run under an edit |
| `--out <dir>` | another output folder |
| `--keep-raw` | keep Godot's large `.avi` files |
| `--upload <release>` | upload `reveal.mp4` and the sheet as release assets |

The run uses a fresh user folder, so nobody's saves or settings are read or changed. It writes `game/override.cfg` while filming (movie quality and size) and removes it afterwards: a killed run leaves it behind and the next run replaces it (delete it by hand before playing from this checkout). Rendering is offline: a slow or busy machine changes how long filming takes, not the footage.

## A shot
```json
{"name": "three_kills", "scene": "res://levels/level1/l1_a2_windmill_basin.tscn", "arena": "l1_a2_windmill_basin",
 "seed": 12, "start_s": 0.3, "length_s": 6.0,
 "start": {"pos": [0, 0.1, 9], "look": [0, 1.5, 0], "mode": "pistol", "health": 100, "rage": 0, "satchels": 3, "skills": []},
 "enemies": [{"id": "a", "type": "jackal_claw", "pos": [-4, 0, -6]}],
 "player": [{"t": 0.4, "do": "engage", "for": 5, "who": ["a"], "part": "weak"}]}
```

- The arena's own waves are switched off: a shot spawns exactly its `enemies`. `at` delays a spawn, `health` pre-damages it, `flying` skips the floor snap, `ai: false` freezes it.
- Times are seconds on the shot clock, which starts once the level has settled. The video shows `start_s` to `start_s + length_s` (4 to 8 s).
- `tune` overrides numbers for one shot only (the Rage shot shortens Rage so it starts and ends on screen).
- `camera`: `{"type": "path", "fov": 75, "keys": [{"t": 0, "pos": [..], "look": [..]}, ...]}` is a free camera on a curve for flybys; without it the view is first person.

## Beats (`player`)
| `do` | Fields | What the player does |
|---|---|---|
| `move` | `for`, and `dir: [right, forward]` or `to: [x, y, z]` | walks |
| `strafe` | `for`, `amp`, `period` | weaves |
| `jump`, `dash`, `rage`, `satchel` | | presses the button once |
| `mode` | `mode: pistol, rifle, volley` | switches weapon |
| `engage` | `for`, `who: [ids]`, `part: body or weak`, `tap_s`, `node` (a named hitbox, e.g. the Brute's `DrumHitbox`) | flicks to the first living enemy of `who`, clicks only while on target |
| `aim` | `for`, `at: [x, y, z]` or `who` | looks there without firing |
| `grapple` | `hook: <node name>` | flicks to the hook from 0.4 s before `t`, then grapples |
| `parry` | `who`, `for` | faces the claw and parries as its cyan tell ends |
| `boss_begin`, `boss_slam` | `arm`, `joint_health` | starts the boss fight, orders a slam. After `boss_begin` the arms can be named like enemies: `"who": ["arm0"], "node": "JointHurtbox"`; `joint_health` weakens their joints so one tears off on camera |

The aim is `reveal_aim.gd`: flicks on a smooth curve with a small overshoot, then tracking with a lead. With nothing to look at it watches where it is going.

## Writing a new shot
List a scene's hooks, spawn markers and player start:

```
godot --headless --path game res://tools/reveal/reveal_director.tscn -- --probe=res://levels/level2/l2_a2_hanging_derrick.tscn
```

Before filming, run the shot headless with `--trace` (seconds, not minutes, and no GPU):

```
godot --headless --path game --fixed-fps 60 res://tools/reveal/reveal_director.tscn -- --shot=parry --trace
```

It prints, four times a second, where the player is, the pitch, what the aim follows, and each enemy's health and position (`(hidden)`: no line of sight), plus kills and parries with their times. A falling `pos.y` means the start is over a drop; a steep pitch with `aim=gaze` means the gaze point is too close or too high.

Then film only it (`--shot`) and look at its row on the contact sheet. `game/tests/test_reveal_shots.gd` checks that every scene, arena, hook and enemy named exists.
