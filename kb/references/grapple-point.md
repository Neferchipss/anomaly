# Grapple point readability (25 m peripheral vision)
Used by: #99

## References
| Game | Where | Why it's good |
|---|---|---|
| DOOM Eternal | [Steam store page & combat footage](https://store.steampowered.com/app/782330/DOOM_Eternal/) · [Game Developer — Hugo Martin combat design Q&A](https://www.gamedeveloper.com/design/q-a-evolving-the-combat-design-of-id-software-s-i-doom-eternal-i-) | Embraces unmistakable arcade visual language for monkey bars and Meathook/traversal cues: isolated high-saturation colour + chunky standardized industrial bar silhouettes that cut through busy rust/stone/hell arenas from across the room with zero pixel-hunting. |
| Ghostrunner | [Steam store page & gameplay trailers](https://store.steampowered.com/app/1139900/Ghostrunner/) | High-velocity first-person platforming where split-second death demands instant peripheral anchor recognition: uniform geometric ring/node silhouettes paired with high-contrast luminescent accents and dynamic lock-on brackets that pull the player's gaze upward into aerial routes. |
| Titanfall 2 | [Steam store page & campaign trailers](https://store.steampowered.com/app/1237970/Titanfall_2/) · [GDC Vault — Designing Unforgettable Titanfall Single Player Levels with Action Blocks](https://www.gdcvault.com/) | Pairs clean high-contrast structural silhouettes (cranes, protruding beams, cylindrical anchor geometry) with crisp state-changing reticle brackets so players immediately distinguish valid slingshot anchors from background clutter at high speed. |
| Sekiro: Shadows Die Twice | [Steam store page & trailers](https://store.steampowered.com/app/814380/Sekiro_Shadows_Die_Twice/) | Direct design north star for Anomaly's grapple (`design/VISION.md`): luminous green anchor indicators break cleanly out of earthy brown/grey environments, using **shape + fill state** (hollow/dormant out of range → filled bright green ring in range) so range status reads in peripheral vision without reading text. |

> *Note:* No third-party frames are committed to this public repo (`kb/guides/references.md`). Angular-size and contrast measurements below are derived from Anomaly's camera tuning (`player_fov_deg = 68.0` vertical ≈ 100° horizontal at 1080p) and published developer breakdowns.

## What makes it good (measured)
- **Angular size at 25 m (1080p, 68° vFOV):** At 25 m, the full vertical frustum spans $2 \times 25 \times \tan(34^\circ) \approx 33.7\text{ m}$, so **$1.0\text{ m} \approx 32\text{ px}$** on screen. Peripheral vision target detection during fast FPS camera sweeps requires roughly **1.5°–2.5°** visual angle (**~28–48 px** at 1080p).
  - Unhighlighted prop span: **~0.95–1.1 m (~30–35 px at 25 m)** — reads immediately as an anchor landmark without cluttering sightlines.
  - Highlighted lock-on ring + brackets span: **~1.45–1.55 m (~46–50 px at 25 m)** — unmistakable peripheral pop when entering range/aim cone.
  - Minimum feature thickness: **≥ 0.08–0.12 m (≥ 3–4 px at 25 m)** so rings and prongs never sub-pixel alias or vanish at max grapple range.
- **Double-contrast figure-ground framing:** Arenas combine both **bright warm backgrounds** (sunset orange sky `#d96743`, dusty sand `#c1ac91`) and **dark cool backgrounds** (slate walls `#505358`, charcoal/olive cover). A single light or dark colour fails against one half of the arena. Pairing a **thick dark outer border (`#141012`)** with a **high-value inner ring** guarantees strong contrast against sky, sand, grey concrete, and dark steel alike.
- **360° angle-invariant silhouette:** Flat one-sided rings collapse into a thin sliver when viewed edge-on during aerial chains. Combining a chunky radially symmetric 3D anchor housing (spool + 4 clamp lugs + central beacon core) with a **camera-facing (billboarded) lock-on ring and corner brackets** keeps the target silhouette identical from below, side-on, or across the arena while still respecting depth occlusion behind walls.
- **State separation (shape + colour + motion, not colour alone):**
  - **Unhighlighted (out of range / not targeted):** Compact closed industrial anchor with pale-chalk contrast ring and muted dormant core; **zero reserved gameplay colours** so it never looks lockable or confused with weakpoints/parries.
  - **Highlighted (in range & targeted):** Snaps immediately (`0` frames lag) to blazing reserved **acid green `#9dff4a`** (unshaded/emissive so shadows never mute it), expands an outer segmented lock-on ring + 4 diagonal corner brackets (~1.5× silhouette expansion), and adds a crisp steady rotation/pulse (~2.5 rad/s outer bracket pulse) that catches peripheral motion sensitivity.
  - **Disabled (`enabled = false`):** Darkened inert iron casing with dormant core and ring hidden so locked-off routes never bait a wasted grapple press.
- **Placement for gameplay flow:** Positioned 2–10 m above ground with unobstructed sightlines from arena entrances, ≥ 2.5 m clearance from surrounding walls/obstacles, and safe landing space directly beneath or on an adjacent platform deck.

## In our style
- DOOM Eternal's chunky arcade monkey bar silhouette → **Our heavy scrap-wasteland winch anchor**: bevelled octagonal/circular dark-iron collar (`#141012` ink casing + weathered iron `#38353a`) with 4 chunky bolted lugs and central cable spool (`≥ 4 cm` bevels to catch the comic outline shader).
- Ghostrunner's luminescent cyberpunk ring + lock brackets → **Our comic-inked billboard reticle ring**: crisp `#141012` ink backing ring + high-value warm chalk ring (`#ebe5d5`) when unhighlighted, snapping to un-halftoned emissive **`#9dff4a` acid green** (`kb/art-bible.md` reserved grapple colour) with 4 sharp corner brackets when highlighted.
- Sekiro's hollow-to-filled green range state → **Our silhouette expansion**: compact closed anchor (~1.0 m) when unhighlighted → expanded active lock-on halo + brackets (~1.5 m) when `set_highlighted(true)` is called.
- Titanfall 2's momentum-guiding vertical anchors → **Our triangular arena placement** in `test_arena.tscn`: mid-arena swing anchor + high central vantage + far upper platform, all visible from spawn and chainable within 25 m.

## Launches stay inside (#2258)
Anomaly's own measurement, not from a reference game: an early release from a 10.6 m jib reaches 18-22 m, over a 16.5 m wall. Carry such walls up with invisible boxes (the Crusher Pit's `OOBBlockers`) instead of weakening the grapple; `test_grapple_stays_in_arena.gd` checks every hook.

## Checklist (a PR passes when all are true)
- [ ] Anchor reads clearly at **25 m** against both dark slate/grey architecture and bright sunset sky/ochre ground without blending in.
- [ ] **Unhighlighted** state uses zero reserved gameplay colours (`#ffb21f`, `#36f0ff`, `#ff2d3a`, `#9dff4a`) and reads clearly as a dormant grapple anchor.
- [ ] **Highlighted** state (`set_highlighted(true)`) pops unmistakably in reserved acid green **`#9dff4a`** with both colour AND silhouette/ring expansion feedback.
- [ ] **Disabled** state (`enabled = false`) reads clearly as inactive and suppresses highlight.
- [ ] Silhouette stays readable from **360°** (never collapses edge-on) and respects wall/cover occlusion (never renders through solid geometry).
- [ ] All placed arena anchors sit 2–10 m above ground, within 25 m horizontal reach, with clear sightlines from spawn and safe landing space below.
