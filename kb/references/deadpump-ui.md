# Deadpump UI: metal plates (our approved direction, #2014)

Source: NEFER's approved pictures and rules, https://github.com/Neferchipss/anomaly/tree/orch/d-013-story/design/refs/deadpump-ui (14 Dec 2026).

| What the pictures do | What the kit does (`game/ui/kit/`) |
|---|---|
| Plates with grinder-cut corners, slight lean, hard drop shadow | drawn polygon (`plate_art.gd`), `seed` and `slant_deg`, shadow offset (6, 7) |
| Selected = dark plate, lit rim, pink halo; one per screen | `powered` on focus or hover, halo on focus or `glow` only, 0.12 s clamp |
| Enamel titles, steel items, shut (corrugated) locked, rust secondary | the `kind` values |
| Weld seam as the bar | `WeldBar`, glow at the moving tip that cools in 0.6 s |
| Stencil plates, Saira reading text, Doto numbers | `deadpump_theme.tres`, `DotNumber` |

Cleaner than the prototype: no patches, seams or speckle in the metal (seamless tiles from the plain stretches of our trim sheets), four bolts per plate (riveted keeps rows), three text styles.

HUD (#2030): `HudPlate.behind` for backdrops; only Rage glows. Rage = red streaks from the edges; low health = black jagged edge, drained sides, grown plate, no red.
