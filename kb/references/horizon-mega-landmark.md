# Horizon Mega-Landmark (Fog-Exempt Colossal Wreck Backdrop)
Used by: #284

## References
| Game / Source | Where | Why it's good |
|---|---|---|
| **Our concept art (2D & 3D)** | `design/refs/concept/slide-09-environment-concept.png`, `design/refs/env-concept-3d/` (`env-concept-cam1.png`, `env-concept-cam2.png`, `env-concept-top.png`) | Authoritative colossal spider-machine silhouette: split jagged crown tower, concentric ringed waist, open ribcage torso, splayed jointed spider-legs, twin diagonal shoulder arms, and sweeping catenary siphon cables reading dark maroon-brown against the `#d96743` sunset / `#397d8a` teal sky. |
| **Half-Life 2 (The Citadel)** | [BFI — Architecture of Half-Life 2](https://www.bfi.org.uk/) · [Game Developer — Level Design Analysis](https://www.gamedeveloper.com/) · [D-003 Research](../../design/decisions/D-003-level-structure/research.md) §6 | Gold-standard "weenie" mega-landmark: unmistakable asymmetric broken vertical crown, rendered on a dedicated distant skybox layer decoupled from near-level fog so it stays legible from early outskirts through urban canyons and looms larger every chapter as a UI-free compass. |
| **Sable (Colossal Wrecks)** | [GDC 2022 — The Art of 'Sable'](https://www.gdcvault.com/play/1027721/The-Art-of-Sable-Imperfection) · [Game Developer Postmortem](https://www.gamedeveloper.com/marketing/how-shedworks-refined-the-art-of-sable-in-pursuit-of-readability) | *Ligne claire* comic desert landmarks: flat value blocking (no noisy PBR mid-tones) keeps distant hulks razor-sharp against sunset/teal skies while mid-range fog separates playable terrain from the horizon; silhouette clarity comes from bold negative space (ribs, arches, cables) rather than micro-detail. |

## What makes it good (measured)
- **Shape & vertical silhouette zones** (measured from `env-concept-cam1.png`, `env-concept-cam2.png`, `slide-09-environment-concept.png`; source sketch ~128 × 142 × 95 m, normalized here to exact `100.0 m` peak height `H` for clean sky-fill math):
  - `0.00–0.42 H` — **Splayed spider-legs:** 4 heavy segmented crab/spider legs (2 wide foreground legs + 2 angled rear buttresses) with angular bent knees, wide stance (~`1.55 H` span), and bristling broken pipes/rebar on the right upper leg. Anchors the silhouette to the horizon.
  - `0.12–0.46 H` — **Open structural ribcage & recessed core:** curved external armor ribs framing a hollow dark central cavity with **one dim glowing furnace core** centered around `0.30 H` (negative space between ribs lets sunset sky peek through at close/L4 scale).
  - `0.42–0.62 H` — **Ringed waist & twin shoulder crane-arms:** tapered mechanical neck with 3–4 stacked collar rings plus two diagonal crane-mandible arms extending outward to `±0.44 H` at `0.58 H` height.
  - `0.62–1.00 H` — **Asymmetric broken crown tower:** tall sheared left hull plate peaking at `1.00 H`, jagged stepped right plate at `0.80 H`, and a recessed spherical dome inside the split (`0.86 H`) — immediately readable from any yaw angle like the Citadel's split spire.
  - **Catenary siphon cables:** 6 thick silhouetted power cables sweeping in deep catenary curves from the crown (`0.90 H`) and shoulder arms (`0.58 H`) out to flanking anchor pylons (`±1.15 H`), tying the landmark to D-003 Proposal C's cable wayfinding across L1–L4.
- **Scale progression (sky fill at 68° vertical FOV, level horizon at frame midline):**
  - Full upper-sky angular span = `34°` (`tan(34°) = 0.6745`). At placement distance `D`, world height `H = scale_factor * D * tan(FOV / 2)`:
  - **L1 Abandoned Outskirts:** `scale_factor = 0.20` (~20% of sky above horizon — distant ominous silhouette).
  - **L2 Outpost 1 (Junkyard):** `scale_factor = 0.35` (~35% of sky — cables and ribs clearly readable).
  - **L3 The Street:** `scale_factor = 0.50` (~50% of sky — towers down the boulevard vanishing point).
  - **L4 Outpost 2 (Military):** `scale_factor = 0.75` (~75% of sky — looms directly behind the blast wall).
- **Colour, value & fog exemption (`kb/art-bible.md`):**
  - Outdoor sky runs `#d96743` sunset orange at the horizon to `#397d8a` teal overhead, with flat depth fog `40–180 m` toward `#6f7376`.
  - Any standard fogged mesh disappears completely by `180 m`. The wreck uses `render_mode unshaded, fog_disabled` (zero depth-fog washout at 150 m, 400 m, or beyond) and `cast_shadow = OFF`, drawing cleanly behind opaque world geometry.
  - Body palette: dark maroon-brown `#2b1617` shadow band / `#472221` warm sunset-edge lit band, `#1a1113` ink-charcoal cables & contour rim (compensating for `CompositorComicOutline` fading world outlines at `40–160 m`), and a subdued dim furnace-ember core `#b84729` → `#d96743` (deliberately muted and red-orange, staying clear of reserved weakpoint hot amber `#ffb21f` and Rage red `#ff2d3a`).
- **Budget:** Large prop ceiling `2k–6k` triangles (`swarm/lanes/art.md`); target `~3.5k–5.0k` triangles, flat vertex/material colour blocking (zero heavy 2K textures needed for a distant unshaded silhouette).
- **Gameplay role:** Zero-UI horizon compass (D-003 Proposal C §4). Every outdoor exit opens onto a clearer, larger silhouette of the wreck, telling players both where to head and how close they are to entering the Factory (L5) without HUD arrows or reserved colours.

## In our style
- Half-Life 2's atmospheric smog-blended Citadel → hard comic-book silhouette with `#141012` ink contour and 2-band unshaded maroon-brown shading (`#2b1617` / `#472221`), completely exempt from `40–180 m` depth fog so it pops cleanly against the `#d96743` sunset sky.
- Sable's minimal desert monoliths → Anomaly's specific asymmetric spider-machine from `slide-09` & `env-concept-3d` (cracked crown, ringed waist, open ribcage, splayed legs, catenary siphon cables, one dim furnace core).
- Glowing core → dim warm foundry ember (`#b84729` / `#d96743`, below `1.25` HDR bloom threshold) rather than bright yellow-amber, preserving `#ffb21f` strictly for combat weakpoints.

## Checklist (a PR passes when all are true)
- [x] Single `.glb` under 6,000 triangles (`swarm/lanes/art.md` large prop budget; built: 3,008), origin at base centre, `100 m` tall at `1.0` scale
- [x] Spider-machine silhouette matching `slide-09` & `env-concept-3d`: asymmetric broken crown, ringed waist, open ribcage, splayed legs, shoulder arms + catenary cables, one dim recessed core
- [x] Material is unshaded & fog-disabled (`fog_disabled`), casts no shadows, draws behind world geometry, and stays dark maroon-brown at both **150 m** and **400 m** under `40–180 m` art-bible fog
- [x] Exported `scale_factor` drives sky-fill height (`0.20` L1, `0.35` L2, `0.50` L3, `0.75` L4)
- [x] Captures show fog exemption at 150 m & 400 m and sky fill at 20% & 75% (`game/tools/shots/task-284.json`)

## How the build compares (#284)
- Matches `env-concept-cam1.png`: tall sheared left crown plate with the dome beside it, ringed waist, two angled crane arms, cables sagging out to two flanking pylons.
- Differs: the concept's lower body is a dense tangle of machinery; ours is four rib pairs round one core and long open legs, so it still reads at 20% of the sky. Far less surface detail than the concept.

## Standing on the ground (#1950)
- A distant landmark needs something between it and the sky at its foot: the Citadel rises from behind the city skyline, never from open sky. Ours is a two-layer comic ridge (`wreck_horizon.gdshader`): the far crest covers the standing legs' feet (up to 22 % of model height), a darker lower dune adds depth, both fade to haze at eye level.
- The ridge must close all the way round the viewer (two rings that follow the camera): a strip with ends showed them as a hard colour edge 20 degrees off the wreck. Below the horizon it is flat haze, which only reads as land if every yaw has it.
- The ridge stands nearer than the wreck, so its crest is scaled towards eye level by `ridge distance / wreck distance`.

## The fallen machine (#2065)
- Sky share is measured on the standing BODY (100 model units), not on the torn-off arm: an arm in the air took most of the height and left a tiny body. L1 0.35, L2 0.50, L3 0.65.
- Nothing floats: every part touches the ground or something that does (`settle` in `art-src/props/wreck_team/build_wreck_team.py`).
- Level walls decide how much is seen. They reach about 19 degrees from inside the L3 arenas, so the base height in the level (75 m in L1 and L2, 130 m in L3) matters as much as the scale.
- The dead pump beats twice every 2.4 s in Amber (`beat` signal, `set_alive`); darkening `lit_color` also removes the halo.
- Black cables: the model's own run along the sand; with `ridge` on, those stop at the ridge and ribbons on its face carry on towards the viewer.
