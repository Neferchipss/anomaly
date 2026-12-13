# Art bible

Status: **approved by NEFER** (2026-12-07); still open: the Street's palette, the UI font. Nefer approves every change; the orchestrator proposes edits as `pending-ok` decisions. Sources: `design/VISION.md` (wins on conflict), the concept slides in `design/refs/concept/`, the moodboard (local only).
Verified against: _(no build yet)_. Values marked *starting* get confirmed by the milestone-1 shader research task, with captures.

## The look in one sentence
A sun-scorched scrap wasteland around a colossal wrecked machine, drawn like a living comic book: heavy ink lines, hard flat shading, halftone shadows, saturated sunset light.

The **rendering** follows Forgive Me Father 2's comic-book shading (VISION); **everything drawn** (characters, world, weapon, levels) is our own design from the concept art. Never copy another game's assets, characters or layouts.

## Rendering rules (`lane:feel` builds them; every visual task is judged by them)
| Element | Rule | Starting value |
|---|---|---|
| Outlines | Dark ink line around every silhouette and major form break, screen-space so thickness stays constant with distance | outer 2.5 px, inner creases 1.25 px at 1080p; colour `#141012`, never pure black |
| Light | Hard bands, no smooth gradients on characters or props: **lit / mid / shadow** | 3 bands; band edges at 0.65 and 0.30 of N·L |
| Shadow texture | Halftone dots in the shadow band (screen-space), denser in deeper shadow | dot cell 5 px at 1080p, 45° grid |
| Characters | Enemies wear `CharacterLook`: shadows keep their own colour, no halftone dots on bodies, and a thin hard light along the upper silhouette, so they read against a shadowed wall. The world keeps its dots | edge light 0.65, 0 on the world |
| Highlights | Few, hard-edged, sharp shapes; no soft bloom on surfaces | spec threshold 0.85 |
| Colour | Saturated mids, dark shadows tinted toward the zone's shadow colour (never neutral grey) | shadow tint = zone shadow swatch below |
| Muted world, vivid characters | World surfaces give up some colour and value; enemies, the gun, pickups, weak points, hazard marks, grapple points and effects keep full colour. Shadow fill follows the albedo so shadows stay deep, not washed out | `world_saturation` 0.82, `world_value` 0.92 (`shaders/comic/world_mute.gdshaderinc`; 1.0 on the enemy shader and chevrons); floor `tint × mix(1, albedo, 0.85) × strength × 0.95`. A shader whose `shadow_tint` is a near-white multiplier scales it with `shadow_fill` |
| Fog / distance | Flat colour fade toward the sky colour, keeps silhouettes readable | starts 40 m, full at 180 m |
| Post | Slight paper grain; no motion blur, no film grain over 3%, no chromatic aberration | |

## Palette by zone
Measured from the moodboard swatches (`ffmpeg` pixel samples, 2026-12-07). Each zone: base surfaces, secondary, shadow tint.
| Zone | Base | Secondary | Shadow / dark | Notes |
|---|---|---|---|---|
| 1 Abandoned Outskirts | `#c1ac91` dusty sand | `#b2956d` tan | `#505358` slate | bleached, quiet; broken buildings, garbage dumps |
| 2 Outpost 1 (junkyard) | `#d2bb8d` warm cream | `#956544` rust | `#312b2d` charcoal | warm, cluttered, few enemies |
| 3 The Street | `#d9a35b` ochre | `#c46b45` terracotta | `#3b2f2c` warm shadow | faded teal `#4f8a8b` and cream `#e8d5b0` accents; NEFER approved 2026-12-11 |
| 4 Outpost 2 (military) | `#afb46e` olive | `#a49657` khaki | `#363a23` dark olive | militarised, the huge fighting area |
| 5 Inside the Factory | `#cda67d` tan | `#793d3d` crimson | `#2f393b` teal-grey / `#281819` maroon | industrial; teal darkness with red-coral lights |
| Sky (all outdoor) | `#d96743` sunset orange | `#397d8a` teal | `#6f7376` haze | the wreck reads dark maroon-brown against it |

## Reserved colours (gameplay meaning: never used on decoration)
| Meaning | Colour | Why |
|---|---|---|
| Weakpoint glow | `#ffb21f` hot amber | must pop against every zone palette; Rage depends on finding them |
| Parryable attack / projectile outline | `#36f0ff` electric cyan | distinct from teal world tones by brightness and saturation |
| Rage | `#ff2d3a` red (screen edges, HUD bar) | the player's power spike |
| Grapple point (in range) | `#9dff4a` acid green | readable at 25 m, nowhere else in the world |
_(Reserved colours are a design call: NEFER approves or swaps them.)_

## Characters and enemies
- **Silhouette first.** Every enemy type is identifiable from its black silhouette at 20 m. Test: render the silhouette pass (flat black on white) and compare.
- Chunky, exaggerated proportions; big shapes, few small details. Detail that can't survive the ink lines and banded shading is wasted.
- **Jackal Claw** (fodder): magenta-crimson armour (approx. `#c23a6e` lit, `#742b44` shadow), teal-green mask and claws (approx. `#3f8f8a`), ochre mane, tan skin, gold studs. *Approximate: match against `design/refs/concept/fodder-jackal-colour-and-parts.jpg` with `reference-inspector`.*
- **Brute** (centaur gunner): heavy armour plates, mohawk, gatling arm; colours not painted yet (concept is line art + sculpt): a colour pass is a `tool:imagegen` concept task.
- Enemy accents should contrast with their zone: no olive enemies in Outpost 2.

## World and shapes
- The **wrecked spider-machine** is the landmark: visible from most outdoor arenas, dark maroon-brown against the sunset.
- Structures are scrap built on scrap: shanties on wreck parts, cables strung between towers, cranes. Bold, slightly leaning, hand-made.
- Bevels large enough to catch the outline shader (min 2 cm on props, 5 cm on architecture).
- Scale: doors 2.4 m, player eye 1.7 m, cover waist-high (1.1 m) or full (2.2 m), nothing in between.

## Materials and textures
- Albedo is **hand-painted**: value shifts and colour, not photo texture. Banded lighting does the shading; textures don't fight it.
- Roughness mostly high and flat; metal reads through colour and highlights, not reflections.
- Grime and rust go in crevices and lower edges, never as uniform noise.
- Environments use shared trim sheets per zone (`swarm/lanes/art.md` → Budgets).
- Generated textures and decals (Nano Banana) follow `kb/guides/image-generation.md`, prompted with this section's words, not other games' names.

## UI (from slides 5–6)
- HUD: segmented Rage bar, Multi-F Gun mode + ammo panel, health in 4 segments, satchel count, button prompts. Same ink-line treatment as the world (outlined panels, flat fills).
- Font: _(NEFER to choose: a bold condensed display face for numbers, a clean sans for text)_.
- Nothing ever covers the crosshair or the screen centre third; reserved colours keep their meaning in the HUD.
- **Damage numbers**: comic lettering with the ink outline, popping from the hit point and drifting up. Body hits in off-white, **weakpoint hits larger in amber** (`#ffb21f`, the weakpoint colour), Rage-shot hits largest with a red edge. Merged per enemy for rapid fire. They must never hide an enemy's tell.

## Do / don't
| Do | Don't |
|---|---|
| Hard shadows, strong silhouettes, saturated sunset light | Soft realistic lighting, photo textures, PBR showpieces |
| Ink lines on every form break that matters | Outlines on tiny details that turn into noise |
| Zone palette + reserved gameplay colours | Using amber/cyan/red/acid green as decoration |
| Our concept art as the source for every design | Copying shapes, characters or UI from other games |

## References
- `design/refs/concept/slide-09-*`: world, the wreck, silhouettes, greybox.
- `design/refs/concept/slide-10-*`: the Multi-F Gun.
- `design/refs/concept/slide-11-*`, `fodder-jackal-*`: Jackal Claw and Brute.
- `design/refs/concept/slide-05-*`, `slide-06-*`: HUD mock-ups.
- Moodboard `design/refs/moodboard/` (local only, third-party images: for mood, never copied).
