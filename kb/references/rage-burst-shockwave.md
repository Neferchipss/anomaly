# Rage Burst shockwave (ground-pound VFX)
Used by: #1150 (the Rage Burst is an inked comic shockwave, not a flat red ring)

## References
| Game | Where | Why it's good |
|---|---|---|
| Doom Eternal | Blood Punch and Ground Pound moments (Steam page and trailers: https://store.steampowered.com/app/782330/DOOM_Eternal/) | One bright expanding ring plus a short burst of debris. The hit lands on frame 0 and the screen is clear again in under a second, so the next demon is readable. |
| Hi-Fi RUSH | Beat shockwaves (GDC 2024 talk on 3D toon rendering, see `comic-explosion.md`) | Flat-banded rings with hard ink edges, timed to the beat; the ring is the whole effect, not a particle storm. |
| Spider-Man: Into the Spider-Verse | Ground-impact comic words (film) | A single hand-lettered word pops on the hit, holds a few frames, and is gone. It names the impact instead of adding more effects. |

> No third-party frames are committed to this repo (`kb/guides/references.md`). The numbers below are our own targets distilled from watching these.

## What makes it good
- **One clear ring.** The ring is the readable part: it tells the player exactly how far the hit reached. Everything else supports it.
- **Frame 0 lands.** The ring, cracks and word all show on the first frame at full strength; the motion is the ring racing out with an ease-out (fast, then slowing at the edge).
- **Short.** The ring finishes in ~0.45 s; the floor cracks linger to ~1.1 s so the hit leaves a mark; nothing hides enemy tells after that.
- **Debris, not a screen full of particles.** A dust skirt behind the ring and cracks on the floor sell weight. No fullscreen flash, no smoke curtain.
- **Ink and bands.** `#141012` outline, two or three flat colour bands, no gradients.

## In our style
- Ring: `game/shaders/vfx/spatial_vfx_rage_burst.gdshader` (shape 0). Rage red `#ff2d3a` band with a hot-cream `#fff4d4` core and ink edges. The ring ends exactly on the radius read from `Events.rage_burst(position, radius)`, so Aftershock's 10 m reads bigger than the base 8 m.
- Dust skirt: scalloped sand puffs (pale `#f2d59a` and `#d3aa6a`) trailing the ring, ink-edged, thinning as the ring reaches the edge.
- Cracks: shape 1 of the same shader; 12 jagged zig-zag lines with a red core and ink body, growing in the first 0.2 s, lingering, then eroding with the 45-degree halftone dissolve.
- Word: a `Label3D` "BOOM" in Rage red with an ink outline, 0.3 s, one pop (big on frame 0, settles in 0.08 s). Rage red is allowed because this is Rage; never amber `#ffb21f` or cyan `#36f0ff`, which stay reserved for weakpoints and parries.
- Spawned by `RageBurstSpawner` (`game/vfx/rage/rage_burst_spawner.gd`, mounted under `Abilities` in `player.tscn`) on `Events.rage_burst`, so every level with a player has it. Scene `game/vfx/rage/rage_burst_vfx.tscn`; at most 3 live, the oldest is dropped.

## Checklist (a PR passes when all are true)
- [ ] Sized by the `radius` in the signal (8 m base, 10 m Aftershock), at the signal's position.
- [ ] Gone within 1.5 s (this one is 1.1 s); never more than 3 alive.
- [ ] No amber or cyan; nothing brighter than the Rage overlay.
- [ ] `reduce_flashing` removes the word and keeps the ring.
- [ ] Weakpoint amber and parry cyan markers stay readable next to the ring (proof frames in `game/tools/shots/task-1150.json`).
