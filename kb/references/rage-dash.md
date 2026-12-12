# Rage dash look: speed lines, FOV kick, ground trail
Used by: #1151

The dash (`rage_dash.gd`: 7 m in 0.15 s, 0.5 s cooldown, ground or air) is Pillar 2's fastest move. This is what makes a dash read in other games, and what we took.

## References
| Game / Film | Where | Why it's good |
|---|---|---|
| DOOM Eternal | Steam page [store.steampowered.com/app/782330](https://store.steampowered.com/app/782330/DOOM_Eternal/); the air-dash and ground-dash in the Slayer's movement tutorial (Training Room, "Dash" prompt) | A quick FOV push plus streaks at the screen edge, no blur; the dash is over before you can read it, so the cue has to land in the first 3 to 4 frames. |
| Hi-Fi RUSH | [GDC Vault: 3D Toon Rendering in Hi-Fi RUSH](https://www.gdcvault.com/play/1034720/3D-Toon-Rendering-in-Hi) | Flat, hard-edged accent shapes that read as drawn, not rendered; effects are on a stepped cadence instead of smooth. |
| Spider-Man: Into the Spider-Verse | Foundry / Sony Pictures Imageworks comic-comp breakdowns | Stepped "on twos/threes" speed lines (shuchusen) hugging the frame border; centre kept clean. |
| Our own measurements | `rage-overlay.md`, `combat-movement-feel.md` (dash row: +8 deg FOV, edge speed-lines, no blur) | Safe radius `rage_overlay_safe_radius` (0.62) and the 8 deg kick already agreed. |

## What makes a dash read
1. **One fast kick, one slow return.** FOV rises in about 2 to 3 frames (we use 0.04 s) and eases back over a tail of about 0.2 s. A symmetric kick feels like a camera bug.
2. **Edge streaks, not a full-screen filter.** Lines live in the outer ring; the crosshair area stays 0.0 alpha. No motion blur and no chromatic aberration (our art bible forbids both).
3. **A mark on the world.** A dash that leaves a trail on the ground tells you where you were and sells distance. In the air there is nothing to mark, so we skip it.
4. **Stepped, not smooth.** Lines re-roll at 15 Hz and the trail fade moves in four hard steps, matching the Rage overlay's comic cadence.

## How ours adapts it
- Lines: the Rage overlay's ink wedges plus Rage-red needles, strongest on the side the dash comes from (a sideways dash streaks the opposite edge).
- Kick: +8 deg additive on the camera, applied around `grapple_fx.gd`'s writes (we take our offset off first and put it back last) so the two never fight; the Options FOV stays the base and is restored exactly.
- Trail: a flat cream dust smear with an ink edge laid where the dash began, halftone-dissolving over 0.5 s after the dash ends.
- `reduce_flashing`: no speed lines, kick at half size (4 deg); trail stays.

> No third-party frames or textures are committed (`kb/guides/references.md`).
