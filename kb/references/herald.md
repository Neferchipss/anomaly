# Herald (support enemy: cables allies, horn-crown weakpoint)
Used by: #177, the Herald build tasks (`lane:art`, `lane:enemies`, `lane:feel`). Design: `design/DESIGN.md` → Enemies; D-001 proposal A (§5) with amendment A-1.

**How far to trust this.** Written from wiki pages, guides and search excerpts, not from watching footage: **no video timestamps and no frame timings measured from any reference**. Every duration under Build notes is our own starting value. *(excerpt)* = only a search-result excerpt was seen.

## References
| Game | Where | Why it's useful |
|---|---|---|
| ULTRAKILL, Idol | [wiki](https://ultrakill.wiki.gg/wiki/Idol) | The clearest "this one is protected by that one" link |
| DOOM Eternal, Buff Totem | [guide](https://gamepressure.com/doom-eternal/red-shield-what-does-it-do/z1d166) | Buffed allies marked on their own bodies; an arena-entry warning |
| DOOM Eternal, Arch-vile | [guide](https://www.gamepressure.com/doom-eternal/archvile-how-to-easily-defeat-him/zfd164), [wiki](https://doomwiki.org/wiki/Arch-vile_(Doom_Eternal)) *(excerpt)* | A mobile buffer: priority target with a punishable moment |
| Halo, leaders and Grunts | [Halopedia](https://www.halopedia.org/Unggoy/Gameplay), [Bungie AI post-mortem](https://gamedeveloper.com/game-platforms/in-depth-bungie-on-eight-years-of-i-halo-i-ai) *(excerpt)* | Killing the leader visibly breaks the group |
| Halo, Brute Chieftain | [Halopedia](https://www.halopedia.org/Jiralhanae_Chieftain) | A leader picked out by headgear and colour |

## What makes them good
**Spotting the buffer in a crowd**
- Idol: a bright blue circular aura and a **tall light beam visible from far away**.
- Chieftain: a large horned headdress and its own armour colour; the head silhouette says "leader".
- Totem: the game warns you when you enter an arena that has one.
- Arch-vile: other demons suddenly carrying red shields tells you one is there.

**Showing who is buffed**
- Idol: the protected enemy gets a bluish-white aura, a pale see-through beam runs from it **to the Idol, even through walls**, and its health bar changes colour. Three cues, and the line points at the answer.
- Totem: red shields on the allies, but **no line to the source**; the guide's advice is to run around the arena looking for it.

**Paying off the kill**
- Halo: the leader's death "breaks" the squad; Grunts run or, from Halo 3, sometimes charge with two grenades. The player sees the whole group react.
- Arch-vile: staggering it mid-summon removes the demons it was summoning *(excerpt)*. The Super Shotgun does it up close.
- Idol: destroying it refills health and launches you away: the dive is rewarded.

## What to avoid
- **Total immunity** (Idol: blessed enemies take no damage). That makes the buffer the only legal target. Ours keeps weakpoints at 100% so aim is always a second answer (D).
- **A buffer you have to hunt for.** The totem guide says it can make fights very hard; a [Steam player guide](https://steamcommunity.com/sharedfiles/filedetails/?id=2056376398) says the Arch-vile spawns out of sight and teleports a lot *(excerpt)*. The Herald walks, never teleports, and its cables lead to it.
- **A weakpoint that only works in melee** (Idol, Totem): ours is shootable.
- **A quiet buff.** If damage is reduced and nothing says so, it reads as a bug. Different hit sound and different damage number.
- **Stacking buffs:** one Herald alive at a time (D).

## In our style
| Reference element | Herald version |
|---|---|
| Idol's tall beam | The silhouette itself: 3.5 m thin vertical, taller than everything but a wall, with a flared horn crown |
| Idol's tether to the source | A thick physical **cable** in pale violet-white from the arm spools to each ally's upper back |
| Idol's aura / totem's red shield | Ink-white rim around the cabled enemy (not red: red is Rage) |
| Health bar colour change | Resisted body hits: small grey damage number, dull "thunk", no blood splat |
| Totem's arena warning | One long horn blare when the Herald arrives and on each cast |
| Halo's broken squad | Crown breaks → all cables whip back, allies stagger 1 s with ink "shriek" lines |
| Chieftain's headdress | Crown of 4–5 mismatched loudspeaker horns, no head |

## Build notes
All numbers are starting values for `tuning.tres` (`herald_*`), unless DESIGN already fixes them (marked D).

### Size and silhouette
| Part | Start value |
|---|---|
| Total height (D) | 3.5 m (a door is 2.4 m, player eye 1.7 m) |
| Stilt legs | 1.9 m, backward knee, feet 0.25 m |
| Torso | 0.7 m wide, hunched forward |
| Horn crown | 1.2 m across; horn mouths 0.25–0.4 m, facing outward in every direction |
| Footprint (collision) | capsule radius 0.5 m |

At 1080p / 68° vertical FOV (about `800 × size ÷ distance` px):

| Distance | Height | Crown |
|---|---|---|
| 15 m | 187 px | 64 px |
| 25 m | 112 px | 38 px |
| 40 m | 70 px | 24 px |

Only the horn **mouths** are amber; one 0.25 m mouth is just 8 px at 25 m, so the amber must fill every mouth and add up to a visible ring. At least two mouths face any viewing angle.

### Colours
| Part | Colour |
|---|---|
| Tarpaulin | bone white, about `#d8cfc0` (proposed, not in the art bible) |
| Stilts, horns outside | near-black with rust `#956544` |
| Horn mouths | amber `#ffb21f` (reserved: weakpoint) |
| Cable | pale violet-white, about `#d9ccff` (proposed): must not read as cyan `#36f0ff` |
| Cabled rim | off-white, 2 px outside the ink line |
| Outline | ink `#141012` |

It must stand out against Outpost 2: olive `#afb46e`, khaki `#a49657`, shadow `#363a23`.

### Behaviour
- ~220 HP (D). Walk 4 m/s with a slow, tall, two-beat step (own footstep clank + horn hum as its looping audio).
- Wants 15–20 m from the player with allies between; backs off, never runs.
- Spawn it where the arena entrance can see it, and let the first cast happen after 1.5 s so the player watches the cables go out.

### Cables
| Rule | Value |
|---|---|
| Targets (D) | up to 3 ground enemies within 15 m; never Kites |
| Target order | Brute, then nearest to the player |
| Cast | 0.8 s (48 f): spools swing out, long horn note, cable whips to target in 0.25 s |
| Thickness | 8 cm (about 3 px at 20 m, 6 px with outlines) |
| Look | sags slightly, ink outline, a bright pulse travels **Herald → ally** every 0.8 s so the eye follows it back |
| Break distance | over 17 m |
| Re-cast after an ally dies | 3 s |
| Damage while cabled (D) | body and blast 25%, weakpoint 100% |
| Rage Burst (D) | snaps all cables for 4 s |

### Horn crown
- Breaks after ~150 weakpoint damage (D): two pistol hits (30 × 2.5 = 75 each).
- One crown hurtbox, radius about 0.6 m, so any horn counts.
- At 75: two horns bend or drop and the note goes sour: shows progress.
- At 150: hit-stop, horns gib, cables whip back, cabled allies stagger 1 s (D), Herald never casts again (D).

### Close horn blast (not parryable, so no cyan)
| Phase | Duration | What happens |
|---|---|---|
| Trigger | player within 4 m (D) | |
| Tell (D ~0.7 s) | 42 f | leans back 25°, stilts spread, sharp inhale, dust drawn **inward** in a flat ring marking the 4 m edge |
| Blast | 4 f | horns snap forward, ink shockwave ring to 4 m |
| Effect | | 10 damage; knockback through `Player.launch()`: about 12 m/s away, 5 m/s up |
| Recovery | 1.5 s (90 f) | horns droop: free shots at the crown |
| Cooldown | 4 s | |

Jumping or satchel-launching out of the 4 m radius avoids it.

### Implementation traps
- `Damageable.apply_damage` has no way for another node to scale incoming damage, and weakpoint vs. body is only known inside it. The 25% rule needs a **change to the `damage` contract** (for example a `body_damage_scale` field, default 1.0, owned by systems) before the Herald is built.
- Blast damage must go through the same scale (D: blasts count as body).
- Damage numbers need to know a hit was resisted (`lane:ui`).
- Every shootable part needs a `Hurtbox` (contract `damage`); thin stilts need generous ones.
- Cables should be drawn only; they block no shots and have no health.

## Open questions for NEFER
1. After the crown breaks, is the stump still a weakpoint (like the Brute's)? Assumed **yes**: 70 HP are left, one more weakpoint hit.
2. Can the player shoot or parry a cable itself? Assumed **no**: the answers are the ally's weakpoint or the crown.
3. Should allies react to the Herald **dying** differently from the crown breaking (Halo-style panic)? Assumed same 1 s stagger.
4. If the crown still has damage to go but the body is shot to 0 HP, it just dies and cables drop. Fine?

## Checklist (a build PR passes when all are true)
- [ ] Black silhouette at 20 m is the tallest thin shape, with a flared crown
- [ ] From a cabled enemy, the cable can be followed to the Herald at 15 m
- [ ] Resisted body hits look and sound different from normal hits
- [ ] Amber crown visible from front, side and back at 25 m
- [ ] Horn blast tell is ≥ 42 frames with pose, ring and sound, and uses no cyan
- [ ] Breaking the crown visibly drops every cable and staggers every cabled ally

## Animation tells (#1003)
- Blast wind-up (0.7 s): torso and horns rear back, arms flung wide, so the silhouette opens; strike: horns slam toward the player in 0.07 s, held 0.3 s, then recover. Cable cast: both fists and horns thrown forward.

## Entrance shot (#2024)
Beats for a tall enemy seen from the ground: folded heap (hold 0.35 s), dip before the heave, one stilt stamped at a time (dust and a small shake each), overshoot past walking height while still bowed, cloth swing, horns one by one with a snap past open, a breath in, then the blast toward the camera (big shake, ground ring) settling into the held pose. One camera move that starts low beside the heap and tilts up as the body rises; the tilt sells the height.

Written breakdowns read for this (no footage watched, no timings measured):

| Entrance | Where | Taken from it | Ours |
|---|---|---|---|
| Shadow of the Colossus, Valus | [Kotaku breakdown](https://kotaku.com/the-first-shadow-of-the-colossus-fight-is-a-masterpiece-1746770936) | A giant is heard before it is seen whole, the feet come first, and every step shakes and throws dust | Stilt creak from 0.3 s, one stilt stamped at a time with its own dust and shake, camera low by the feet, tilting up only as it rises. Nothing is off screen first: a 5 s shot has no room |
| ULTRAKILL, Corpse of King Minos | [wiki](https://ultrakill.wiki.gg/wiki/The_Corpse_of_King_Minos) | A huge thing breaks in, then waits 1.5 s before attacking, so the arrival can be taken in | A still beat before the heave and a held last pose; the hold is shorter in the clip, and the info card freezes on it |
