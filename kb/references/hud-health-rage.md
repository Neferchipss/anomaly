# HUD health segments and Rage bar
Used by: #72

## References
| Game / Source | Where | Why it's good |
|---|---|---|
| Our concept mock-ups (wins on layout/shapes) | `design/refs/concept/slide-05-gdd-rage-precision.png`, `design/refs/concept/slide-06-gdd-movement-weapon.png` | Slanted comic segmented Rage bar with a 50% halfway pointer notch; slanted dark-crimson panels with ink borders and chunky segmented blocks |
| Forgive Me Father 2 | https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/ | Heavy ink-framed comic HUD panels; aggression-driven Madness bar that shifts screen-edge tone and stark red accents when crossing thresholds / activating |
| DOOM Eternal | https://interfaceingame.com/games/doom-eternal/ | Bottom-left angular segmented health built for peripheral glances; Blood Punch meter stays muted while charging and flares brightly when ready; entire center screen stays completely unobstructed |
| ULTRAKILL | https://store.steampowered.com/app/1229490/ULTRAKILL/ | Discrete segmented pips read faster than continuous bars in fast arena combat; elements stay calm at rest and flash strictly on damage or ready-state transitions |

## What makes it good (measured)
- **Timing (frames @60):** Damage red flash peaks immediately on frame 1 and decays over ~20–24 frames (~0.35 s) so it registers as a punch without blinding follow-up aim. Rage-ready pulse cycles at ~3 Hz (20 frames per cycle, hard comic on/off-beat brightness shift) so peripheral vision catches "ready now" without strobing harshly. Active Rage edge border settles in 6 frames and holds steady with a slow ~1.5 Hz pulse until `rage_ended`.
- **Shape:** 4 discrete slanted parallelograms (`skew = 0.18`, matching `AmmoPanel`) for both Health (4 × 25 HP) and Rage (4 × 25 Rage). Rage adds a small downward ink-outlined triangle notch at the 50% split (our `slide-05` mock-up + `DESIGN.md` safe-half rule). Partial segments fill cleanly along the slanted interior from left to right.
- **Layers:** (1) Dark comic backplate with `#141012` ink border, (2) empty segment troughs, (3) flat-coloured segment fills + hard-edged top highlight band (no soft gradients), (4) bold ink-outlined numeric/prompt text, (5) peripheral screen-edge flash/active strips strictly outside the center third.
- **Colour/value:** Ink outline `#141012` (never pure black). Health uses saturated comic green `#2fb355` (distinct from grapple's reserved acid green `#9dff4a`), shifting to sunset orange `#d96743` when critical (≤ 25 HP), and flashes `#ff2d3a` on `player_damaged`. Rage uses reserved Rage red `#ff2d3a` with crisp off-white `#f4ecdf` / hot pink-red `#ff6b78` highlight; flashes `#f4ecdf` ↔ `#ff2d3a` when full (`100`).
- **Motion:** Zero idle bounce; flash/pulse triggers strictly on damage, Rage ready (`>= 100`), and Rage active.
- **Gameplay:** Bottom-left Health + bottom-center Rage + bottom-right Ammo creates a balanced lower-edge strip that leaves the entire center third and crosshair 100% clear. Players count 1–4 health blocks and spot the red Rage-ready flash in peripheral vision without taking eyes off weakpoints.

## In our style
- **DOOM Eternal angular bottom-left health + ULTRAKILL discrete pips** → 4 slanted comic segments of 25 HP inside a dark-crimson/charcoal ink-outlined panel (`#3a0c20` / `#141012`), partial fill shows exact remainder (`60/100` = 2 full + 1 at 40% + 1 empty).
- **FMF2 Madness screen/bar shift + DOOM Blood Punch ready flare** → 4-segment slanted Rage bar (`#ff2d3a`) with 50% halfway notch (`slide-05`); flashes when full alongside an InputMap-bound `"RAGE READY — <KEY>"` prompt; switches to `"RAGE ACTIVE"` + peripheral ink/red screen-edge frame between `rage_activated` and `rage_ended`.
- **Smooth UI gradients / soft glow** → flat colour fills, hard highlight strip, solid `#141012` comic ink borders (`kb/art-bible.md`).

## Checklist (a PR passes when all are true)
- [x] Health sits bottom-left with 4 slanted segments of 25 (partial segment shows remainder) and flashes red on `player_damaged`
- [x] Rage sits bottom-center as a segmented bar with 50% notch, flashes when full, shows `"RAGE READY — <KEY>"` from `InputMap`, and switches to a clear active state between `rage_activated` and `rage_ended`
- [x] Uses `#141012` ink outlines, flat comic fills, reserved `#ff2d3a` for Rage/damage only (no collision with `#ffb21f`, `#36f0ff`, `#9dff4a`)
- [x] Readable at 1280×720 and 2560×1440 with zero overlap and nothing in the center third / near the crosshair
