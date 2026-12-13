# Level textures (hand-painted albedo detail)

How the hand-painted trim sheets, ground and decals are made and applied to level art. Level 2–5 texture tasks follow this. NEFER approved the method on 2026-12-11 after a before/after test (#964). Built and merged for Level 1 in PR #996 (masonry, cover and floors). Metal and wood are specified (#965) but not applied yet.

Verified: Godot 4.6.2 with PR #996 (merged 2026-12-11). Source tags: **[NB3 · section]** = `nano-banana-3-prompting` skill (`SKILL.md`), **[#964]** / **[#965]** = issue bodies, **[#996]** = PR #996 (what was built), **[#1011]** = the task that asked for this guide.

## 1. What a set is
One set per zone [#1011]:
- **3 trim sheets**: `trim_masonry.png`, `trim_metal.png`, `trim_wood.png`. 1024² with horizontal bands; each band tiles left to right [#964].
- **1 ground**: `ground_sand.png`, tileable [#964].
- **1 decal atlas**: `decals.png`, RGBA 4×4 grid of 16 decals [#964].

Sources go in `art-src/env/level1/textures/`; game copies go in `game/art/env/level1/textures/`, VRAM-compressed with mipmaps [#964, #996]. Later levels set their own paths in their task; keep the same split.

Level 1 status [#996]: masonry sheet and ground are applied. Metal and wood sheets exist but stay at strength 0 ("no gain in the test"). Decals exist, but no `Decal` nodes are placed yet ([#965] is the spec).

## 2. Making one (prompts)
Use the recipes in [NB3 · Game-asset recipes]. They are ours, not from the vendor guide; check every result.

**Settings** [NB3 · Settings]:

| Asset | `thinking_level` | `aspect_ratio` | `background` | `resolution` |
|---|---|---|---|---|
| Trim sheet | `high` [NB3 · recipe] | 1:1 [NB3 · recipe] | `opaque` [NB3 · recipe] | 1k in the settings table; the recipe says 1k–2k. The approved sheets are 1024² [#964]. |
| Tileable ground | `high` [NB3 · recipe] | 1:1 | `opaque` | 2k for finals, 1k for drafts [NB3 · Settings] |
| Decal atlas | `high` [NB3 · recipe] | 1:1 | `transparent` [NB3 · recipe] | not stated for decals; the table gives 1k for icons and 2k for textures [NB3 · Settings] |

- `thinking_level high` for grids, atlases and exact layouts; `minimal` for drafts [NB3 · Settings].
- Use `output_format: png` for anything with alpha [NB3 · Settings].

**Recipes** [NB3 · Game-asset recipes]:
- **Trim sheet**: "Game texture trim sheet for [zone/material], seen flat and straight-on, filling the whole square. Hand-painted comic-book style: flat colour areas with a few value shifts and crisp dark ink line accents, no baked lighting. Six horizontal bands stacked top to bottom, each running edge to edge and continuing seamlessly from the left edge to the right: (1) …, (2) … Palette only: [hex list]. Rust and grime gather in crevices and along lower edges."
- **Tileable ground**: "Seamless tileable ground texture seen straight down, filling the square; every edge continues onto the opposite edge. [Material], evenly spread with no single focal feature. [Style sentence]. Palette only: [hex]."
- **Decal atlas**: "A 4 by 4 grid of 16 separate [decals/icons], each centred in its own cell with empty space around it and nothing touching the cell edges, isolated on a transparent background; no frames, no grid lines, no text. [Style sentence]. The sixteen: … Colours only: [hex]."

**Rules that apply to every prompt** [NB3 · Anomaly rules; Level 1 pilot]:
- Follow the art bible (`kb/art-bible.md`, Materials and textures): hand-painted albedo, flat banded light, ink lines, the zone palette [#964].
- Never use the reserved gameplay colours as decoration. Write "no amber, no cyan, no bright green, no bright red" into the prompt.
- Describe the look in words; don't name other games or artists.
- Check `art-src/concept/` and the team's sculpts first. Team art ships first.
- Say what you want, not what you don't. Use "no logos, no other text" only as a closing exclusion.
- Tileable ground: NB3 put crack patches on a regular grid. Add "features scattered irregularly at random spacing and sizes, no grid or rows". Break the rest of the repeat in the game with a second tile or decals.
- Trim sheets: expect one extra thin band (NB3 split one band into two in the pilot).

## 3. Applying it (Level 1, as built)
**Files** [#996]:
- `art-src/env/level1/trim_uv.py`: `assign_metric_uv(obj)`. Every face gets UVs in metres, box-projected from its normal. Walls: u = metres along the face, v = metres up. Tops and bottoms: u = x, v = y. The triangle count does not change. Imported by `build_kit.py`, `build_walks_kit.py` and `build_windmill_kit.py`.
- `game/art/env/level1/l1_detail.gdshaderinc`: the shader maths and uniforms (below). Included by `cistern_surface.gdshader` (from `build_surface_shader.py`) and `windmill_surface.gdshader` (from `build_windmill_surface_shader.py`).
- `game/art/env/level1/l1_detail.gd`: the `BANDS` table and the piece-to-band rules (`cistern_band`, `windmill_band`), plus `apply_prop`, `apply_greybox`, `apply_cistern_greybox`, `apply_windmill_greybox`.
- `art-src/env/level1/measure_bands.py`: measures the linear mean colour of each band, which becomes `detail_mean`.
- Proof scenes: `game/art/env/level1/l1_detail_proof_a1.tscn`, `l1_detail_proof_a2.tscn`, `l1_detail_both.tscn` (script `l1_detail_proof.gd`).

**Rule** [#964]: `albedo = albedo_color * mix(1, tex / mean(tex), strength)`, strength 0.6–0.8.
- The zone colour stays; the texture only adds detail.
- It changes albedo before `light()`, so banding, halftone, ink and specular are unchanged.
- Floors: strength ≤ 0.5 [#964]. Ground: about 5 m per tile [#964].

**Built values** [#996 · `l1_detail.gd` BANDS]:

| Band | Sheet | Rows (px) | Px per m | Mirror v | Strength | Up-facing only |
|---|---|---|---|---|---|---|
| `blocks` | trim_masonry | 6–338 | 168 | no | 0.75 | no |
| `plain` | trim_masonry | 352–506 | 90 | yes | 0.70 | no |
| `slab` | trim_masonry | 864–1022 | 110 | yes | 0.70 | no |
| `ground` | ground_sand | 0–1024 | 204.8 (1024 px = 5 m) | no | 0.50 | yes |

- Block course: 84 px = 0.5 m in the `blocks` band (168 px/m) [#964 "about 0.5 m tall"; #996 comment].
- `mirror` is on for bands that are not seamless vertically, so there is no seam [#996 shader comment].

**Shader uniforms** [#996 · `l1_detail.gdshaderinc`]: `detail_tex`, `detail_floor_tex` (sampler2D); `detail_uv_mode`, `detail_flat_only`, `detail_mirror` (bool); `detail_strength`, `detail_floor_strength`, `detail_hue` (default 0.3) (float); `detail_mean`, `detail_floor_mean` (vec3); `detail_band_px` (vec2: top, bottom rows), `detail_ppm`, `detail_floor_tile_m` (default 5.0). With `detail_strength` and `detail_floor_strength` at 0, nothing is sampled and the shader renders as before. Greybox cistern boxes also set `mortar_strength` to 0 because the painted rows replace the procedural mortar [#996].

**Which piece gets which band** [#964 rules; #996 `l1_detail.gd`]:
- Dry Cistern (`cistern_band`): sand drift → `ground`; waterline crust → `plain`; rubble → `slab` (`plain` on `cover_` pieces); concrete → `blocks` on `wall_panel`, `shaft_panel`, `culvert_segment`, `cliff_face` pieces, otherwise `plain`.
- Windmill Basin (`windmill_band`): `wb_sand` → `ground`; `wb_concrete` → `plain`; `wb_stone` / `wb_stone_dark` → `blocks`, except `wb_wellhead` and `wb_trough_low` → `plain`; `wb_debris*` → `slab`.
- Pieces that already model their own blocks (`cover_pier_masonry`, `wb_wellhead`, `wb_trough_low`): **no second block pattern**. [#964] says "plaster or plain-concrete band"; [#996] used `plain`. Use `plain`, and say so in the PR.
- Floors and terraces: `ground` (sand), up-facing faces only. Vertical dune and ramp sides get no ground texture (#996 `flat only`); [#964] allowed the plain sand band or no texture, never the cracked-mud pattern.
- Wreck and vehicle bodies: no texture [#996 `PLAIN_PIECES_OFF`].
- Metal and wood: not applied. [#965] specifies narrow bolt-strip and pipe bands at real scale for small round parts, metal pieces on `trim_metal`, wood on `trim_wood`, and about 8 decals per arena as `Decal` nodes (rust under pipes, cracks on walls, bullet holes on cover, grime at wall bases). No reserved colours. Slice `decals.png` into 16 cells by alpha bounding box [#965].

**Paint hidden in unlit faces** (verified Godot 4.6.2, #1930): the comic shader's default shadow fill (`shadow_albedo_retention` 0.45, slate `shadow_tint`) is almost independent of albedo, so a textured wall out of the sun still looks flat grey. Set retention 1.0 with a warm `shadow_tint` of the zone (`art/env/level5/l5_hall.gdshader`).

## 4. Checks before review
- **Tiling**: paste the tile 2×2 before using it. Fix seams with an offset-and-blend pass, not a re-roll [NB3 · Game-asset recipes].
- **Decal atlas**: slice in code; each cell's alpha bounding box stays inside its cell [NB3 · recipe]. Check min and max alpha, and treat alpha < 16 as empty [NB3 · Transparent cut-outs]. Use the arrow and stripe cells only where they make sense [#965].
- **Before/after**: re-render the same spots, with the before/after pair in the PR. Walls and cover improve; no doubled blocks; no sand on vertical faces; floors calmer than the first test [#964 done-when].
- **Look**: banding, halftone and ink still read. Triangle budget unchanged [#964].
- **Tests**: `node scripts/agent-tools.mjs test --changed` passes; proof via `node scripts/agent-tools.mjs capture` [#964; `kb/guides/proof-capture.md`].
- **Learned line** in the PR: say which band each piece got and why.
