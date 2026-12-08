# Damage numbers (floating hit feedback)
Used by: #69

## References
| Game | Where | Why it's good |
|---|---|---|
| Fortnite | [esports.gg: reticle and damage feedback (Cumulative vs List)](https://esports.gg/guides/fortnite/how-to-change-reticle-and-damage-feedback-in-fortnite) · [Gamer Journalist: how much damage you've done](https://gamerjournalist.com/how-to-tell-how-much-damage-you-have-done-in-fortnite-chapter-4-season-1/) | NEFER's direct reference (`design/DESIGN.md`): cumulative rapid-fire merging turns high-RPM AR sprays and multi-pellet shotgun hits into one clean rising sum instead of an unreadable cloud; instant colour-coding separates normal body hits (white) from headshots/weakpoints (yellow), with a dedicated scale & toggle option. |
| Borderlands 3 | [Steam store page & trailers](https://store.steampowered.com/app/397540/Borderlands_3/) · [Borderlands wiki: critical hit](https://borderlands.fandom.com/wiki/Critical_hit_(Borderlands)) | Gold standard for comic-book FPS damage lettering: heavy condensed typography with thick dark ink outlines and hard drop shadows stays crisp over both bright desert sand and dark shadows; slight outward pop + upward arc keeps numbers from masking enemy silhouettes and melee tells. |

## What makes it good
The timings, sizes and distances below are **our targets, not measurements** taken from footage of either game. The links back the behaviour (cumulative totals, a separate colour for critical hits); the visual notes are from general knowledge of the games.
- **Timing (frames @60 fps):**
  - Total lifetime: **~42 frames (0.70 s)**.
  - Impact pop-in: **0–4 frames (0.00–0.07 s)** — snaps from ~0.6× up past 1.0× to overshoot peak (`1.25×` body, `1.45×` weakpoint, `1.70×` Rage).
  - Settle: **4–10 frames (0.07–0.17 s)** — ease-out settle back to `1.0×`.
  - Drift & hold: **10–30 frames (0.17–0.50 s)** — full opacity while drifting upward and slightly outward.
  - Fade-out: **30–42 frames (0.50–0.70 s)** — smooth alpha decay to `0.0` (with slight shrink to `0.9×` so it exits cleanly).
  - Rapid-hit merge window (Fortnite Cumulative mode): **~24 frames (0.40 s)** per target. A new hit on the same target within 0.40 s adds its damage into the active popup, refreshes its 0.70 s lifetime, nudges the anchor toward the latest hit point, and fires a fresh re-pop scale kick.
- **Shape & lettering:** Bold condensed comic display numerals (a later task; for now the HUD's font, the engine default). Thick dark ink outline (`#141012`) plus crisp offset shadow guarantees legibility on both sunlit sand and dark shadow bands.
- **Layers:** Projected 2D screen-space label over the 3D hit point: (1) dark ink drop-shadow offset `(+3, +3)` px, (2) thick `#141012` outline (or `#ff2d3a` Rage rim + dark ink shadow for Rage shots), (3) bright flat-filled comic numeral core. No soft Gaussian glow blur that would clash with `kb/art-bible.md`.
- **Colour and value:**
  - Body hit: off-white `#f4ecdf` (high luminance, matches `hud.tscn`) over `#141012` ink.
  - Weakpoint hit: hot amber `#ffb21f` (reserved weakpoint colour in `kb/art-bible.md`) over `#141012` ink; visually larger (`1.4×` base font size) and punchier pop.
  - Rage-shot hit: huge (`~1.93×` base font size) with `#ff2d3a` reserved Rage red outline/edge and high-value warm cream/amber core (`#fff4d6`, or `#ffb21f` if also a weakpoint) + heavy `#141012` drop shadow.
- **Motion:** Projects `hit_landed.point` via `Camera3D.unproject_position()`, hides if behind the camera (`is_position_behind()`). Adds a small deterministic/randomized outward horizontal nudge (`±34–58 px` at 720p, so the number starts beside the crosshair) and rises `56–76 px` with quadratic ease-out so numbers leap off the hit point and never sit directly on top of the crosshair or the enemy's attack tell.
- **Sound:** Handled separately by `lane:feel` on `Events.hit_landed` (weakpoint ding / heavy Rage crack).
- **Gameplay:** Confirms every hit landed, teaches weakpoint precision instantly through colour + size hierarchy, and gives clean total burst damage on AR/volley without cluttering the centre third of the screen.

## In our style
- Fortnite's clean sans white/yellow numbers → **Our heavily inked numerals** in `#f4ecdf` (body) and `#ffb21f` hot amber (weakpoint), outlined in `#141012` art-bible ink with a hard comic drop shadow.
- Fortnite's Cumulative mode → **Per-target 0.40 s merge window** driven strictly by `Events.hit_landed`: sums AR and volley pellet damage into one label that counts up and re-pops, escalating style to weakpoint/Rage if any hit in the merge burst was a weakpoint or Rage shot.
- Borderlands' critical pop & outward arc → **Three-tier scale & pop curve** (body / weakpoint / Rage-shot) with slight comic slant and ease-out upward drift that clears the crosshair and enemy tells.
- Fortnite's HUD Damage Scale / toggle → **`Tune.data.damage_numbers_enabled` and `Tune.data.damage_numbers_scale`** so the future Options menu controls both directly.

## Checklist (a PR passes when all are true)
- [ ] Every non-zero `Events.hit_landed` pops from its projected 3D `point`, rises, and fades in ~0.70 s; `damage <= 0` (walls) spawns nothing.
- [ ] Weakpoint hits render larger in hot amber (`#ffb21f`) with a punchier pop; Rage-shot hits (`is_rage_shot`) render largest with a `#ff2d3a` red comic edge.
- [ ] Rapid hits on the same target within ~0.40 s merge into a single label showing the running sum and re-popping.
- [ ] Numerals with a thick `#141012` outline read crisply over both bright sand/sky and dark shadows at 720p and 1440p.
- [ ] `damage_numbers_enabled` and `damage_numbers_scale` live in `Tuning` and take effect immediately.
- [ ] Numbers start beside the crosshair, not on it, and never linger past ~0.70 s after the last hit.
