# Brute: a slow heavy gunner with a breakable weapon part
Used by: #375 (Brute part 1: gatling sweep + feed drum); part 2 adds Charge, stomp, backhand, rear tank; #1602 (tracer height); #749 (death collapse).

The Brute (D-001): ~1200 HP centaur, walks toward you, sweeps a gatling after a ~1 s white-hot spin-up (not parryable), and the shoulder feed drum (amber, ×2.5) breaks after ~400 weakpoint damage, which ends the gatling for good.

## References
| Reference | Where | Why it's good |
|---|---|---|
| DOOM Eternal: Arachnotron | [DOOM Wiki, Arachnotron (Eternal)](https://doom.fandom.com/wiki/Arachnotron_(Doom_Eternal)) · [Gameranx weakpoints guide](https://gameranx.com/features/id/194847/article/doom-eternal-the-best-way-to-beat-every-monster-bestiary-weaknesses-guide/) | A heavy with a **destructible weapon part**: shoot off the plasma turret and it stops shooting and has to change behaviour. The part is visibly marked, so the player knows what to shoot and sees the result. |
| DOOM Eternal: Mancubus | [DOOM Wiki, Mancubus (Eternal)](https://doom.fandom.com/wiki/Mancubus_(Doom_Eternal)) | Slow heavy with a **long, readable wind-up** (arm cannons glow and rise before the volley) and sweeping fire you strafe out of. Slow body, so the threat is the line of fire, not the chase. |
| ULTRAKILL: Virtue / Sentry style charge tells | [ULTRAKILL Wiki, Enemies](https://ultrakill.wiki.gg/wiki/Enemies) · [Parrying](https://ultrakill.wiki.gg/wiki/Parrying) | A colour code per attack: unblockable attacks use a different warning colour from parryable ones. We copy the principle: white-hot = cannot be parried, cyan = parry. |
| Gears of War: Boomer / Mauler (heavy gunners) | [Gears Wiki, Mauler](https://gearsofwar.fandom.com/wiki/Mauler) | A heavy that walks at you and fires a sustained spray while the player circles; the **spin-up/ramp** makes the burst announce itself and gives a cover window. |
| Forgive Me Father 2 | [`comic-shading.md`](comic-shading.md) | Our look: chunky silhouette, ink `#141012` edges, one glowing weak colour that cuts through the scene. |

**How far this was checked (#375):** search-result summaries and wiki titles only; none of these pages were read in full or timed frame by frame. Every number below is our own target, taken from D-001 and the task, **not measured from a reference**. Nobody has compared ours side by side yet.

## What we take (our targets)
| Piece | From | Our value |
|---|---|---|
| Wind-up tell | Mancubus, ULTRAKILL | ~1.0 s spin-up: barrels glow **white-hot** (`#fff4e0`, never cyan) and a **rising** whine; the player can read "unparryable, get out of the line" before bullets leave |
| Fire | Gears heavies | horizontal sweep through an arc (~70°) over ~1.6 s, tracer ticks every ~0.07 s; ends by releasing the ranged token |
| Distance | Mancubus | slow walk (~2.2 m/s), holds 8–20 m: it walks in when far, backs off when close, so the gun is the threat |
| Breakable part | Arachnotron | drum is amber `#ffb21f` (×2.5), breaks at ~400 weakpoint damage, then sparks and a dark stump that **stays ×2.5**; no more gatling |
| Fairness | Melee/Telegraph articles (see [enemy-tells-and-weakpoints](enemy-tells-and-weakpoints.md)) | ranged attack token, never starts off-screen |

## Gatling tracer height (#1602)
The line of fire is the tell (Mancubus row above), so the drawn line has to pass where the hits land. Damage ignores height (a ledge is no safe spot), so a flat tracer showed bullets passing under a player on a ledge while they still took damage.
- Rule (`brute.gd` `_tracer_pitch`): above the muzzle, the tracer points at the target's chest; below the Brute's own floor it drops with the floor; on the Brute's level it stays flat, as before. Clamped to 60 degrees up or down. Only the drawing tilts: yaw, timing, range and damage are unchanged.
- Measured (`test_brute_gatling.gd`): target 6 m above the muzzle at 15 m, the beam passes 0.9 m from the target's feet height (its chest); flat ground, pitch 0.00 degrees; 28 damage per sweep either way.
- The task asked for a DOOM (2016) chaingun-enemy clip showing tracers aimed in 3D. I didn't find a source that shows it, so none is cited here.

## Death collapse (#749)
A heavy kill is a reward beat, so the 1200 HP Brute gets a death you can watch instead of the base 0.25 s squash (task's source: GameSpot on Doom Eternal's kill feedback, https://www.gamespot.com/articles/doom-eternal-will-be-a-more-immersive-and-gruesome/1100-6461145/).
- 0 to 0.7 s: topples 18 degrees and sinks 0.45 m. At 0.7 s the rear tank bursts if it is still whole (the existing tank blast). Then the body fades out, and the Brute is freed at `brute_death_collapse_s` (1.4 s).
- Collision is off from the moment of death, so the body never blocks movement. No gibs here (they wait for #702).

## Checklist (a PR passes when all are true)
- [ ] The spin-up glow reads white-hot, not cyan, at 10 m, and the drum reads amber.
- [ ] A spin-up always precedes a sweep.
- [ ] The broken drum looks broken (stump, no amber glow on the destroyed drum body) yet still amber at the stump.

## Clips in the game (#1798)
The game's timing drives the rig: a blow is at its impact pose when the AI's progress reaches 1 (stomp hooves down, backhand arm across), and the follow-through is squeezed into the 0.7 s recovery. The gatling keeps the white-hot spin-up and the gun bone is turned onto the tracer, so the line of fire stays the tell (Mancubus row). Proof strips: `game/enemies/brute/proof/brute_strips_proof.tscn`. Not compared side by side with a reference.

## Entrance (#2023)
| Reference | Where | What it says, what we take, how ours compares |
|---|---|---|
| Left 4 Dead: the Tank arrives | [ludo.guide, tunnel tactics](https://www.ludo.guide/guide/left-4-dead/side-the-tunnel-provides-a-relatively-safe-way-to-) (community guide) | "You'll hear some rumbling and the ground will shake right before he shows up." Take: feel a heavy before you see it. Ours: two shakes with falling dust and hopping rubble (0.25 s and 0.7 s), burst at 1.15 s. |
| Left 4 Dead: the Tank's sound cue | [AudioGang, interview with Valve's Mike Morasky](https://www.audiogang.org/interview-with-valves-mike-morasky/) | The interview ties the Tank cue to the spawn, "an event as potentially devastating as a Tank spawning". Take: the arrival has its own sound identity. Ours: only the Brute's own takes (footstep, wall hit, stomp landing, spin-up whine) on the method track, no music cue, as the task asks. |

Both are written sources, not timed video, and ours was not compared side by side. They cover the warning and the sound; they show nothing about wall bursts, poses or camera that the shot could be measured against, so those come from the task's shot list and the shot is unchanged. What the shot does:
- Warn before showing: two ground thuds (shake, falling dust, hopping rubble, a shuddering wall) before the burst at 1.15 s.
- Weight: feet stay planted while the body moves over them, the front legs rear and slam at 3.0 s, the body overshoots and settles.
- Look, then threat: the head turns to the lens (3.6 s) before the gun comes up and reaches white-hot (4.45 s); the name slams at 4.4 s.
- One camera arc, low, from beside the wall to in front of the muzzle. The last pose holds.

## Model (#396)
The concept art decides **what** it is (`design/refs/concept/slide-11-character-concept*`, the Brute sheet by Spandan Dash: silhouettes, line art, sculpt render); the references below only raise the bar for how the hardware reads. No third-party image is stored. Chosen from page text, not compared side by side beyond our own renders.

| Reference | Where | What we take |
|---|---|---|
| Our Brute sheet (silhouettes, line art, sculpt render) | `design/refs/concept/slide-11-character-concept.png` and `-img3.png` | Centaur proportions: a deep barrel body on four columns, the human torso rising from its front, gatling arm held forward, a drum on the shoulder, a tall tank on the rump, a mohawk. Hind legs bend backwards at the hock |
| M134 Minigun / rotary cannon | https://en.wikipedia.org/wiki/M134_Minigun | Six barrels on a rotating cluster inside one housing, with clamp rings along the barrels and a flexible ammo feed from a separate box. We split `gatling_barrel` (spins) from `gatling_arm` (housing + feed hose) and put the feed hose between the drum and the breech so the drum reads as the ammo source |
| Draft horse (Shire) | https://en.wikipedia.org/wiki/Draft_horse | Heavy bone: a very deep barrel, thick short cannon bones, large round hooves. Our legs are fat armoured columns with a wide cannon and a big flat foot, not a thin deer leg, so the Brute reads slow and heavy |
| Gas cylinder | https://en.wikipedia.org/wiki/Gas_cylinder | A pressure tank reads from a long cylinder, domed ends, strap bands and a small valve on top. The rear tank is exactly that, upright on the rump |
| Welded plate armour (our team plate, `art-src/enemies/brute/team_sculpt/`) | the Brute.fbx chest plate | One big shield-shaped plate with raised pads and embossed panels, kept as the chest armour; relief comes from the bake, the cage only has the silhouette and big forms |

### What we built (our values)
- ~3.1 m at the shoulder (crest to 4.4 m), 4.6 m long, feet on z = 0, faces +Y in Blender (Godot -Z). Rigid parts with pivots at the joints: `body`, `torso`, `head`, `leg_fl/fr/rl/rr`, `gatling_arm`, `gatling_barrel`, `feed_drum`, `feed_drum_stump`, `rear_tank`, `rear_tank_burst`.
- Only `feed_drum` and `rear_tank` use the amber material `brute_amber` (`#ffb21f`). `feed_drum_stump` and `rear_tank_burst` are the dark broken versions, hidden by default: they carry the glb extra `hidden_by_default = true` and the wiring task must set `visible = false` on them (glTF has no visibility flag in this export). `game/art/enemies/brute/brute_viewer.gd` shows how.
- The team plate was retopologized to a 40 x 14 quad shell (`plate_cage` in `build_brute.py`: raycast-conformed to the sculpt, rim stitched shut) and its normal + AO baked from the 327k sculpt onto its own UV island. The 327k mesh is not stored in the `.blend`.
- Checklist: [ ] amber only on drum and tank, no cyan / rage red / acid green; [ ] drum and gatling read from the front at 20 m, the tank from behind; [ ] 15k–25k tris, 1 x 2K set; [ ] loads headless through `glb_loader.gd`.
