# Crosshair and hit markers
Used by: #101

## References
| Game | Where | Why it's good |
|---|---|---|
| ULTRAKILL | https://ultrakill.fandom.com/wiki/HUD (Crosshair HUD & Options) | High-contrast minimalist center reticle that stays readable through blood, muzzle flash, and fast vertical motion; crisp zero-clutter silhouette |
| Apex Legends | https://www.ea.com/games/apex-legends (weapon reticles & hit/headshot/kill feedback) | Distinct per-weapon reticle silhouettes (precision dot, tight dynamic cross, wide shotgun spread bracket); clear 3-tier hit-marker escalation (white body → larger gold/amber headshot → bold red kill confirm) |
| VALORANT | https://playvalorant.com/ (crosshair outline & firing error readability) | Thin 1–2 px dark ink outline around a bright inner fill keeps the exact pixel center readable over both bright sunlit sand/sky and dark slate shadows |
| Forgive Me Father 2 | https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/ | Hand-drawn comic-book UI language: bold dark ink outlines, flat solid fills, zero soft glow, hard-edged geometry that sits natively over comic-shaded 3D |

## What makes it good (measured)
- **Timing (frames @60 fps):**
  - **Fire bloom kick:** instant outward impulse on frame 0; fast exponential/ease-out snap back to resting gap in **7–11 frames (0.12–0.18 s)** so semi-auto pistol settles before the next shot (3 rps = 20 frames) while full-auto rifle (10 rps = 6 frames) stacks cleanly up to a tight cap instead of flying off-screen.
  - **Body hit marker:** snaps in on frame 0 at **1.20–1.25×** scale, holds crisp readability for **2–3 frames**, decays over **8–9 frames (0.14 s total)** so rapid rifle fire pulses cleanly without strobing.
  - **Weakpoint hit marker:** larger **1.35×** scale on frame 0 with an extra comic accent, **12 frames (0.20 s total)** — long enough to confirm a Rage-building weakpoint strike mid-strafe.
  - **Rage shot / kill confirmation:** boldest **1.65×** scale with flared comic outer ticks, **15–16 frames (0.26 s total)** so the player reads target death immediately without looking away from center screen.
- **Shape (distinct mode silhouettes at 1280×720 design scale):**
  - **Precision (Pistol):** bold central dot (`2.5 px` radius) anchored by 4 short, fine hairline cardinal ticks (`5 px` length, `2 px` width, `6 px` resting gap) — reads immediately as surgical weakpoint aim.
  - **Dynamic cross (Assault Rifle):** clean open center (no dot occluding distant heads) with 4 crisp medium cardinal bars (`9 px` length, `2.5 px` width, `6 px` resting gap) that kick outward on fire.
  - **Spread bracket (Volley Gun):** wide twin side brackets `[ · ]` (`20 px` resting gap, `24 px` vertical span with chamfered inward hooks) plus a small center dot (`1.8 px` radius) — communicates the 6° pellet cone at a glance without cluttering the center third.
  - **Hit-marker X:** 4 tapered 45°-diagonal comic wedges radiating cleanly between the 0°/90° reticle arms so reticle and hit marker never collide visually. Kill/Rage adds distinct outer barbed/chevron accents so tiers read by **both shape/size and colour**.
- **Layers:** 1) dark `#141012` comic ink outline pass behind every primitive (`1.5–2.0 px` stroke at 720p), 2) flat high-contrast fill pass, 3) diagonal hit-marker X overlay with its own ink outline pass.
- **Colour and value:**
  - Resting reticle & body hit: warm off-white `#f4ecdf` + `#141012` ink outline — maintains >10:1 local contrast over bright desert sand (`#c1ac91`), sunset sky (`#d96743`), and dark slate cover (`#312b2d`).
  - Weakpoint hit: reserved hot amber `#ffb21f` + `#141012` ink outline (matches art bible weakpoint glow & weakpoint damage numbers).
  - Rage shot & kill confirm: reserved Rage red `#ff2d3a` + `#141012` ink outline (weakpoint kills add a subtle inner amber pip while staying unmistakably `#ff2d3a` red).
- **Motion:** instant frame-0 punch (bloom offset & hit-marker scale pop) with smooth exponential decay (`1 - exp(-k * dt)` / quadratic ease-out); zero rubbery overshoot so aim never feels floaty.
- **Gameplay:** confirms weapon mode in peripheral vision, confirms every damaging hit vs. zero-damage wall impact, separates Rage-building weakpoints from body shots, and confirms kills right on the focal point without blocking enemy tells.

## In our style
- VALORANT's 1 px black outline → Anomaly's `#141012` comic ink outline (`1.75–2.0 px` at 720p, scaled smoothly with viewport height/width).
- Apex Legends' soft additive glow hitmarker → flat solid fills (`#f4ecdf` / `#ffb21f` / `#ff2d3a`) wrapped in hard `#141012` ink outlines with tapered comic-brush polygon ticks (FMF2 ink-and-flat-fill language, zero soft bloom).
- Apex Legends' weapon optic shapes → Multi-F Gun's 3 modes (`&"pistol"` precision dot+ticks, `&"rifle"` tight open dynamic cross, `&"volley"` wide chamfered side brackets + center dot).
- Multi-pellet / same-frame escalation: within a single frame, higher tier wins (`KILL > RAGE > WEAKPOINT > BODY`), and `damage <= 0.0` (wall/floor hits) never triggers a marker.

## Checklist (a PR passes when all are true)
- [ ] All 3 mode silhouettes (`pistol`, `rifle`, `volley`) are unmistakably distinct at a glance against the arena backdrop.
- [ ] Every reticle stroke and hit-marker wedge has a crisp `#141012` ink outline + flat high-contrast fill (readable on bright sand, sunset sky, and dark cover).
- [ ] `weapon_fired` triggers an immediate outward bloom kick that decays cleanly back to resting gap.
- [ ] `hit_landed` with `damage == 0.0` (walls/floor) never flashes a hit marker.
- [ ] Body (`#f4ecdf`), weakpoint (`#ffb21f`), and Rage/kill (`#ff2d3a`) hit markers differ clearly in colour, size, and comic silhouette.
- [ ] Scales cleanly between 1280×720 and 2560×1440 with zero overlap of the screen centre third outside the reticle footprint.
