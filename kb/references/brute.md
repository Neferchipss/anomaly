# Brute: a slow heavy gunner with a breakable weapon part
Used by: #375 (Brute part 1: gatling sweep + feed drum); part 2 adds Charge, stomp, backhand, rear tank.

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

## Checklist (a PR passes when all are true)
- [ ] The spin-up glow reads white-hot, not cyan, at 10 m, and the drum reads amber.
- [ ] A spin-up always precedes a sweep.
- [ ] The broken drum looks broken (stump, no amber glow on the destroyed drum body) yet still amber at the stump.
