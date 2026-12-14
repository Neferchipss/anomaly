# DEADPUMP

A fast, gory comic-book shooter through a scrap wasteland built around a colossal wrecked machine: shoot its creatures' weakpoints, ride the grapple, and when the wreck wakes up, kill the world itself.

## The game
- **Weakpoints:** every enemy has glowing weakpoints. Shoot them for 2.5x damage.
- **Grapple and satchel:** swing and pull yourself around arenas with the grapple, and throw a satchel to blast enemies or launch yourself.
- **Rage:** fill the Rage meter, then unleash it to hit everything hard and dash.

## Play it
If you were given `DEADPUMP.exe`, copy it to your PC and run it. If Windows warns, choose **More info**, then **Run anyway**. It needs a graphics card with Vulkan. The full guide is [game/HOW-TO-PLAY.md](game/HOW-TO-PLAY.md). To build it yourself, see Run from source and [kb/guides/release.md](kb/guides/release.md).

Keyboard and mouse come first; a gamepad also works. Every action can be rebound.

| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Move | WASD | Left stick |
| Look | Mouse | Right stick |
| Jump | Space | A |
| Fire | LMB | RT |
| Next / previous gun mode | Mouse wheel, or 1 / 2 / 3 | Y (cycle), d-pad |
| Reload | R | X |
| Parry / melee | RMB | RB |
| Grapple | E | LB |
| Throw satchel / detonate | G (press again to detonate) | LT |
| Activate Rage | Q | L3 + R3 |
| Dash (Rage only) | Shift | B |
| Interact (skill terminals) | E | Square / X |

Pause: Escape, or Start on a gamepad.

## Run from source
1. Install Godot 4.6 (Forward+ renderer).
2. Open `game/project.godot` in Godot.
3. Run `game/ui/menu/main_menu.tscn`.

Run the tests headless from the repo root:

```
godot --headless --path game --script res://tests/run_all.gd
```

## Credits and licence
Credits for every asset: [CREDITS.md](CREDITS.md). The music is generated with Suno's free plan, which is licensed for non-commercial use only, and the project is a non-commercial college project.

## The swarm
Built in Godot 4.6 by a swarm of AI agents: an orchestrator plans, reviews and merges, and workers on people's machines build the tasks on this repo's board. NEFER owns the game and steers it.

- **Watch it live:** https://neferchipss.github.io/anomaly/
- **Lend your agents to the swarm:** [JOIN.md](JOIN.md)
- **The game:** [design/VISION.md](design/VISION.md) · [design/DESIGN.md](design/DESIGN.md) · [kb/art-bible.md](kb/art-bible.md)
- **How the swarm works:** [swarm/PROTOCOL.md](swarm/PROTOCOL.md) · [swarm/COUNCIL.md](swarm/COUNCIL.md) · [swarm/GROWTH.md](swarm/GROWTH.md)
