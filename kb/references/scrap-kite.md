# Scrap Kite (flying harpoon thrower with a slung lift core)
Used by: #177, the Kite build tasks (`lane:art`, `lane:enemies`, `lane:feel`). Design: `design/DESIGN.md` → Enemies; D-001 proposal A (§4) with amendment A-1.

**How far to trust this.** Written from wiki pages, guides and search excerpts, not from watching footage: **no video timestamps and no frame timings measured from any reference**. Every duration under Build notes is our own starting value. *(excerpt)* = only a search-result excerpt was seen.

## References
| Game | Where | Why it's useful |
|---|---|---|
| ULTRAKILL, Drone | [wiki](https://ultrakill.wiki.gg/wiki/Drone) | Small flyer with a one-light tell and a falling death that is itself an event |
| ULTRAKILL, Virtue | [wiki](https://ultrakill.wiki.gg/wiki/Virtue) | Winged flyer: glow + sound wind-up, corpse falls and can be parried |
| ULTRAKILL, parry cues | [wiki](https://ultrakill.wiki.gg/wiki/Parrying) | Colour code for "parry this", spark shape differs for melee and ranged |
| DOOM Eternal, Cacodemon | [bestiary guide](https://gameranx.com/features/id/194847/article/doom-eternal-the-best-way-to-beat-every-monster-bestiary-weaknesses-guide/) | Flyer with one marked "do this" opening (a grenade in the mouth) |
| DOOM Eternal, Pain Elemental | [wiki](https://doomwiki.org/wiki/Pain_elemental_(Doom_Eternal)) *(excerpt)* | Flyer that throws a physical thing (Lost Souls) instead of a hitscan shot |

Gaps: the task also names Titanfall drones and Sekiro birds. The [Titanfall wiki](https://titanfall.wiki.gg/wiki/Plasma_Drone) only says plasma drones are light air support for infantry (nothing on tells or deaths), and no readable page was found for a Sekiro bird-type enemy. Nothing below rests on either.

## Model
Used by: #382 (the Kite model). References for the look of the build, chosen from what each page describes; no third-party image is stored here. The enemy script (#374) and the swap-in are separate tasks.

| Reference | Where | What we take |
|---|---|---|
| Vultures (Old World vultures, e.g. lappet-faced) | https://en.wikipedia.org/wiki/Vulture | Carrion-bird silhouette: very broad wings with splayed "finger" feathers at the tips, a small bald head on a long neck with a hooked beak, a ruff of ragged feathers at the neck base. We turn the finger feathers into bone spars poking past ragged sail edges and the ruff into scrap-cloth spikes |
| Junk rig (battened sails of Chinese junks) | https://en.wikipedia.org/wiki/Junk_rig | A sail stiffened by full-length battens reads as a hinged, foldable panel with ribs, not cloth: each wing panel is a solid thin shell with bone battens over it and a ragged trailing edge, so it stays a readable shape at 20 m |
| Winch (drum, flanges, pawl and crank) | https://en.wikipedia.org/wiki/Winch | Harpoon hardware that reads as machinery: a wide drum between two flange discs, a side crank handle and wound cable. The `harpoon_winch` is that, in rust and dark metal, mounted under the chin |
| Our own Scrap Kite sizes (this file, Build notes) | Size and silhouette above | 2.5 m wingspan, 0.6 m core hanging below on two short struts, 1.2 m harpoon with a 0.3 m head |

### The shipped model: NEFER's Higgsfield Kite (#522, 2026-12-09)
The model above was first built by hand (#382/#407). It is now **NEFER's approved Higgsfield model** (concept version A, Hunyuan3D v3 mesh): a vulture skull on a pipe neck, bone ribs, torn charcoal-and-rust sailcloth wings on rusty struts, a cable winch with a forward harpoon and a glowing canister cluster slung underneath. Design, proportions and palette are the source's; we only cut, decimated and baked it. Source files are not in git (release `art-sources`: `higgsfield-scrap-kite.glb`, `concept-scrap-kite.png`, `turnaround-scrap-kite.png`); rebuild with `art-src/enemies/scrap_kite/build_scrap_kite.py` (+ `kite_segments.py`, which holds the cut rules and pivots).
- **Pose of the source:** a "front view" bird. The wings lie in the vertical plane behind the torso (wings spread along X, bone ribs and winch face +Y), harpoon along +Y (Godot -Z). `ScrapKiteVisual` rotates the wings about the forward axis, so the dihedral swings the wing tips up and down inside that plane: same code, no changes.
- **Parts (tris):** body 1,440 · head 1,294 · wing_l_inner 1,200 · wing_l_outer 1,736 · wing_r_inner 1,128 · wing_r_outer 1,695 · tail 504 · harpoon_winch 735 · harpoon 864 · lift_core 2,136 = **12,732**. Wingspan 2.50 m, 1.08 m deep (harpoon tip to tail), 1.07 m tall including the core.
- **Cuts and pivots:** shoulder hinge plates at x = ±0.30 (inner wing pivot), elbow hinge at x = ±0.53 (outer wing pivot; the cut is at |x| = 0.60 so the whole elbow plate rotates with the inner part). Head pivots at the neck base; the harpoon's origin sits on its own axis 0.86 m behind the tip (`HARPOON_TIP_Z`), off-centre to the left of the winch as in the concept; the core pivots at the centre of the canister cluster.
- **Wings** are two sheets 1.8 cm apart in the source, so they already have thickness and don't vanish edge-on.
- **Materials:** `scrap_kite` (everything) and `kite_core` (only the amber glass faces of `lift_core`, found from the baked colour). The other core parts (caps, cables, hooks) use `scrap_kite` so they don't glow. The orange sail lining is the source's rust orange, not `#ffb21f`.
- **Textures:** one 2K set baked from the 4K source (albedo, tangent normal, ORM with R = 1: the source colour already carries its shading). The atlas is fragmented (hundreds of small islands from the decimated clutter); fine at game distance. The game copies in `game/art/enemies/scrap_kite/` are 1024 px, VRAM-compressed (#1531); the 2K sources stay in `art-src/`. In player-distance before/after shots the difference does not show.
- **Broken core:** `game/art/enemies/scrap_kite/scrap_kite_core_broken.glb` (node `lift_core_broken`, 960 tris, dark material `kite_core_broken`, one canister gone, shards). Not used by code yet: today `burst_core()` only darkens the material. Swapping it in is an enemies/feel task.
- **Known mismatch for the enemies lane:** `ScrapKiteVisual` wing hurtboxes are thin horizontal slabs (0.2 m tall); the wings are now vertical panels, so shots from the front only hit the middle band. Reshape them in a follow-up.

### What we take into the model (original hand-built version)
- **Silhouette first:** two broad swept wings with a ragged edge, a long head and beak, a ball hanging under the body. The core is the only round, amber thing; every other shape is a plate, rod or spike.
- **Hinged rigid parts, pivots at the joints** (`body`, `head`, `wing_l_inner`, `wing_l_outer`, `wing_r_inner`, `wing_r_outer`, `tail`, `harpoon_winch`, `harpoon`, `lift_core`): rust hinge barrels sit at the shoulder and the elbow, so rotating a part about its node origin looks like a joint, not a bend.
- **Colour blocks:** near-black sails with a slightly lighter patch panel, bone ribs, beak and leading edges, rust joints and scraps, dark metal harpoon. Amber `#ffb21f` only on the core; the harpoon's cyan is added in code.

## What makes them good
- **One bright spot carries the state.** The Drone's front light turns red just before it fires its three orbs. The Virtue gives a wind-up sound plus a pink glow. The player watches one point, not the whole body.
- **Colour means a rule.** ULTRAKILL: yellow flash = parryable, blue = not; ranged parries get a bigger 8-point spark than melee (4-point). Ours is cyan only; no cyan = move.
- **Findable unseen.** The Drone's idle chirp locates it before it's on screen.
- **Death is staged in steps.** Drone: at zero health it **spins** and dives, then explodes on contact, when shot, or after 5 s. Virtue: the corpse **falls** and bursts on touching a surface, and can be parried on the way. In both, the body stays readable for the whole fall, so the kill is seen, not just counted.
- **A kill that hurts the other side is a reward.** Parrying a Drone's dive redirects it into enemies.
- **One memorable opening** (Cacodemon's mouth) beats several subtle ones.

## What to avoid
- **Evasive jinking.** Drones dash when shot at and the wiki notes this makes consistent damage harder. Our core is the lesson of Level 2 pistol aim and must be hittable on a controller: drift smoothly, stop dead to attack.
- **Attacks without line of sight.** The Virtue attacks whether or not it can see you. We forbid off-screen attack starts.
- **Escalating pressure.** Virtues enrage after repeated attacks; our flyer doesn't need that, a steady harpoon rhythm is enough.
- **Death damage to the player** (Drone dive: 35). Our crash is the player's reward.
- **Thin dark shapes against a busy background.** Rod frames and rags disappear at distance; the wing **panels** must be solid shapes.

## In our style
| Reference element | Kite version |
|---|---|
| Drone's red light before firing | Harpoon head turns solid **cyan `#36f0ff`** with a thick outline; wings snap flat and wide |
| Virtue wind-up sound + glow | Winch ratchet that speeds up, ends in a hard clank on release |
| ULTRAKILL ranged parry spark | 8-point flat cyan comic burst with an ink edge where the harpoon turns |
| Drone's spinning death dive | Core bursts → one wing folds → corkscrew fall → junk burst on the ground |
| Drone chirp | Looping creak of rusty hinges + slow wing flap |
| Cacodemon's mouth | The **lift core**: the only round, glowing amber `#ffb21f` thing on a shape made of triangles |

## Build notes
All numbers are starting values for `tuning.tres` (`kite_*`), unless DESIGN already fixes them (marked D).

### Size and silhouette
| Part | Start value |
|---|---|
| Wingspan (D) | 2.5 m |
| Body length | 1.4 m |
| Lift core | sphere 0.6 m across, hanging 0.5 m below the body on 2 short struts; hurtbox radius 0.35 m |
| Harpoon | 1.2 m, head 0.3 m wide, under the chin |
| Wing dihedral | raised V while drifting, **flat** during the throw (the silhouette change is the tell) |

On screen at 1080p with our 68° vertical FOV (about `800 × size ÷ distance` px):

| Distance | Wingspan | Core |
|---|---|---|
| 6 m | 334 px | 80 px |
| 12 m | 167 px | 40 px |
| 20 m | 100 px | 24 px |

Read order must be: wide flat wings (it's a Kite) → amber ball underneath (shoot that) → head/harpoon.

### Height and orbit
DESIGN: orbits 6–12 m high. The camera sees only 34° above a level aim, so a high Kite close by is off-screen and may not attack. Keep **horizontal distance ≥ 1.8 × (altitude − 1.7 m)** while it wants to throw:

| Altitude | Minimum horizontal distance |
|---|---|
| 6 m | 8 m |
| 9 m | 13 m |
| 12 m | 19 m |

- Drift speed 4 m/s, gentle bob ±0.2 m over 2 s, no dodging.
- Arena ceiling (L5): altitude = min(wanted, ceiling − 1.5 m).

### Colours
| Part | Colour |
|---|---|
| Sails | near-black `#312b2d` (zone 2 shadow), 2–3 ragged notches per wing |
| Ribs | bone white, about `#d8cfc0` (proposed, not in the art bible) |
| Joints, winch, struts | rust `#956544` |
| Outline | ink `#141012` |
| Core | amber `#ffb21f` (reserved: weakpoint) |
| Harpoon in tell and flight | cyan `#36f0ff` (reserved: parryable) |

Check against both sky colours (`#d96743` orange, `#397d8a` teal): the dark sails carry it, amber on orange sky needs an ink ring around the core.

### Harpoon timings (frames at 60 fps)
| Phase | Duration | What happens |
|---|---|---|
| Stop | 0.2 s (12 f) | drift ends, wings snap flat, hinge clank |
| Wind-up (D ~0.9 s total with the stop) | 0.7 s (42 f) | ratchet speeds up, harpoon draws back 0.3 m, cyan fills in over the first 0.2 s |
| Release | 1 f | winch clank, aimed at the player's position **at release** (no homing) |
| Flight | ~0.9 s at 18 m/s over ~17 m | cyan outline + short flat streak; cable trails behind (ink, not cyan) |
| Recovery | 1.2 s | winch reels in, wings droop: the free-shot window |

- Cooldown 3–4 s per Kite; one ranged attack token across the arena, so 3 Kites never throw together.
- Damage to the player: 15. Dodge: any sideways step at 10.5 m/s.
- Parry window 0.15 s (D) = 9 frames = 2.7 m of harpoon travel. A faster harpoon makes parrying much harder: tune speed before touching the window.
- **Reflected harpoon:** flies to the core at 45 m/s (about 0.4 s), deals 60 as a weakpoint hit (×2.5 = 150 = full health), so one parry = one Kite.

### Health and the crash
- ~150 HP (D): 2 pistol core hits (75 each) or 5 body hits. One Rage shot kills (D).
- Two deaths, so the weakpoint feels different:

| Killed by | Fall | Landing |
|---|---|---|
| Core hit or reflected harpoon | core flashes and bursts (hit-stop), one wing folds, corkscrews at 1.5 turns/s | junk burst, 3.5 m radius, 60 damage to enemies (one-shots a Claw or Pouncer) |
| Body damage | both wings fold, limp tumble | small dust puff, no damage |

- Fall with its own gravity, about 14 m/s² (half the player's): 0.9 s from 6 m, 1.3 s from 12 m. Long enough to watch.
- Fall straight down, keeping a little drift, so the player can predict what it will hit. A flat ink shadow disc under it during the fall shows where.
- Wreck pieces stay 5 s, then sink into the floor.

### Implementation traps
- The `damage` contract needs a `Hurtbox` for **every** shootable part (body, both wings, core): a missing one lets shots pass through.
- No navmesh (D-001): steer in 3D and ray-check for walls.
- Rigid parts only (D): wings hinge at the root, animate by rotating nodes, no skeleton.
- There is no contract yet for parryable projectiles; it is needed before the harpoon is built (systems owns parry).

## Open questions for NEFER
1. Should the crash also hurt the player standing under it? Assumed **no**.
2. Does a body-damage kill really skip the crash damage? Assumed yes, to make the core worth aiming at; DESIGN only says destroying the core crashes it.
3. One reflected harpoon kills outright: too generous, or the right reward? Assumed right.
4. Is a harpoon that only sticks and hurts enough, or should a hit pull the player a little toward the Kite? Assumed no pull.

## Checklist (a build PR passes when all are true)
- [ ] Black silhouette at 20 m reads as a wide winged shape with a ball underneath
- [ ] Core is visible from below and from the side, on both sky colours
- [ ] Throw tell is ≥ 54 frames, with pose change, cyan and sound
- [ ] No throw starts while the Kite is off-screen
- [ ] Parry turns the harpoon back and downs the Kite
- [ ] Crash fall is visible for ≥ 0.8 s and kills a Claw under it
