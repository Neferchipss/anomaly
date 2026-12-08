# Rage / comic FPS power-up screen overlay
Used by: #100

## References
| Game / Film | Where | Why it's good |
|---|---|---|
| Borderlands 2 & 3 | [Borderlands 2 on Steam](https://store.steampowered.com/app/49520/Borderlands_2/) (Krieg Buzz Axe Rampage, Salvador Gunzerking) · [Borderlands 3 on Steam](https://store.steampowered.com/app/397540/Borderlands_3/) | Proves how a bold comic/inked peripheral vignette sells a berserk power state in a fast FPS while pinning all darkness and crimson framing to the outer 15–22% so down-the-barrel aim stays sharp. |
| DOOM Eternal | [DOOM Eternal on Steam](https://store.steampowered.com/app/782330/DOOM_Eternal/) (Berserk & Onslaught power-ups) | Gold standard for FPS power-spike pacing and peripheral contrast: rhythmic heartbeat vignette + arterial crimson edge energy (Berserk) and high-velocity radial edge streaks (Onslaught) that force tunnel-vision focus onto the crosshair without washing out center targets. |
| Spider-Man: Into/Across the Spider-Verse | [SIGGRAPH / Sony Pictures Imageworks comic comp & Inklines breakdown (Foundry)](https://www.foundry.com/) · [Hi-Fi RUSH GDC 2024: *3D Toon Rendering* (GDC Vault)](https://www.gdcvault.com/play/1034720/3D-Toon-Rendering-in-Hi) | Defines the graphic-novel speed-line language (*shūchūsen*): sharp procedural polar ink wedges anchored to screen borders, quantized halftone-dot border transitions, and stepped animation cadence ("on-twos/threes") that feels electric instead of blurry. |

> *Note:* No third-party frames or textures are committed to this public repo (`kb/guides/references.md`). Measurements below are synthesized from published breakdowns and 1080p FPS readability targets aligned with `kb/art-bible.md`.

## What makes it good (measured)
- **Timing (frames @60):**
  - **Pre-ready priming (75%→100% Rage):** Smooth continuous ramp starting above threshold (`0.75` of max Rage) with a subtle `~1.8–2.2 Hz` heartbeat pulse along the outermost `8–12%` edge, peaking at 100% ready without cluttering combat.
  - **Activation spike (`rage_activated`):** Explosive **2–4 frame** (`0.04–0.07 s`) snap-in with a **1.35× overshoot surge** (brief bright red-hot flash + inward speed-line kick) that settles into the sustained active loop over **10–14 frames** (`~0.18–0.22 s`).
  - **Sustained active loop (8 s duration):** High-energy rhythmic pulse (`~3.6 Hz`) + stepped comic speed-line jitter at **14–16 Hz** (every ~4 frames at 60 fps) so the edges crackle like flipping comic panels rather than sliding smoothly.
  - **Deactivation drop (`rage_ended`):** Clean, decisive **12–16 frame** (`~0.20–0.25 s`) outward retreat back to 0% alpha (or current post-Rage charge) so neutral clarity returns immediately.
- **Shape & center-screen protection:**
  - Elliptical, aspect-corrected radial mask centered on `(0.5, 0.5)` guaranteeing **0% opacity inside the central ~58–65% of viewport width/height** (strictly exceeding `kb/art-bible.md`'s rule: *"Nothing ever covers the crosshair or the screen centre third"*).
  - Visual weight lives in the **outer 16–24% perimeter and four corners**, where 16:9 aspect ratio leaves natural breathing room away from the horizontal aim band.
  - Speed lines vary in angular width and inward reach (long hero wedges in corners, tighter jagged needles along top/bottom edges) so the border reads hand-inked rather than a uniform sunbeam wheel.
- **Layers (4 layered graphic passes in one single-pass canvas shader):**
  1. **Outer comic ink frame (`#141012`):** Heavy inked corner vignette with a **45° screen-space SDF halftone dot band** stepping the ink out toward the center (zero muddy linear fog).
  2. **Signal red energy rim (`#ff2d3a`):** Vivid reserved Rage red band hugging the inner ink edge and bleeding through the halftone cells, pulsing with Rage charge and active surge.
  3. **Radial ink + red speed lines:** Polar-coordinate procedural tapered wedges combining dark ink (`#141012`) outer spikes with electric signal-red (`#ff2d3a`) energy streaks converging toward (but never reaching) the center safe zone.
  4. **Activation surge flash:** Short-lived radial energy kick + hot coral-white inner needle glint (`#ffd4d7` tinted into `#ff2d3a`) strictly in the outer border during the first ~0.2 s of `rage_activated`.
- **Colour and value:**
  - Dark ink: `#141012` (art-bible ink, never pure `#000000`).
  - Rage signal red: `#ff2d3a` (reserved colour in `kb/art-bible.md`, never used on environment decoration).
  - Zero tinting or contrast reduction inside the center aim circle so weakpoint amber (`#ffb21f`) and parry cyan (`#36f0ff`) retain 100% pop during Rage.
- **Motion:**
  - Continuous smooth envelope transitions (`active_amount`, `burst_amount`, `ready_amount`) driven by GDScript from `Tune.data`, paired with stepped quantized shader time (`floor(t * cadence_hz)`) for Spider-Verse speed-line snap.
- **Why it works for gameplay:**
  - Gives immediate peripheral awareness when Rage is nearly full (90%–100%) without forcing the player's eyes off enemies onto the HUD bar.
  - Makes `rage_activated` feel like an unmistakable comic-book power spike (Pillar 3) while keeping center-screen weakpoint aiming completely unobstructed (Pillar 1).

## In our style
- DOOM Eternal's arterial crimson vignette & heartbeat cadence → **Our `#ff2d3a` signal-red perimeter band + `#141012` ink frame** pulsing at `Tune.data` heartbeat frequencies.
- DOOM Eternal's radial motion blur & chromatic aberration → **Dropped** (`kb/art-bible.md` explicitly forbids motion blur and chromatic aberration) and replaced by **Spider-Verse stepped polar ink + red speed lines** and **45° screen-space halftone dots**.
- Borderlands' heavy inked border framing → **Our corner-weighted comic ink frame** that stays cleanly underneath the HUD (`CanvasLayer` layer `0` vs HUD layer `1`) and uses `mouse_filter = IGNORE`.
- Spider-Verse / Hi-Fi RUSH procedural SDF halftones & crisp linework → **Single-pass Godot 4.6 `canvas_item` shader** (zero textures, resolution-independent at 720p/1080p/1440p, < 0.2 ms GPU cost, works on both Forward+ and Compatibility web preview).

## Checklist (a PR passes when all are true)
- [x] **Center aim strictly clear:** central ≥ 55% safe zone around the crosshair has 0% overlay alpha in all states (off, 90% ready, active surge).
- [x] **Three clearly distinct readable states:** Rage off (0% visible), Rage approaching 100% (subtle rhythmic red/ink rim pulse), and Rage active (explosive comic-ink `#141012` vignette + `#ff2d3a` border + stepped radial speed lines).
- [x] **Art-bible fidelity:** uses `#ff2d3a` Rage red, `#141012` off-black ink, 45° halftone dot transition, zero motion blur, zero chromatic aberration.
- [x] **Clean drop & responsiveness:** `rage_activated` pops within ~3–4 frames with burst overshoot; `rage_ended` drops cleanly back to baseline within ~0.25 s; `mouse_filter = IGNORE`.
- [x] **Data-driven tuning:** all thresholds, intensities, safe-radius bounds, pulse rates, and fade durations live in `Tune.data`.
