# UVs: seams, tools, density, baking, grading

Full research: `reports/Game asset UV mapping.md` in the game engine repo. Summary page:
https://claude.ai/artifact/6ym3xfVeDL6EH32BTNv4nU

## Which script
| Asset | Script | Notes |
|---|---|---|
| MetaHuman / wrapped human | keep template UVs; `uv_unwrap.py --keep` only to repack | match head/body density at the neck |
| Rigged character or creature | `uv_seams_parts.py --profile character|creature` | parts from skin weights; unnamed rigs (bone_N) fall back to chain parts |
| Second candidate, same seams | `uv_houdini.py` (Houdini UV Flatten ABF + UV Layout) | grade both, `pick.py` |
| Prop / hard surface | `uv_unwrap.py --method seams --angle 60` (hard edges become seams) | `--method smart` for scans/quick props |
| Creature with an unnamed auto-rig + cleaned regions | `uv_seams_parts.py --parts-csv regions.csv` | regions = rig weights grouped by anatomy, leaks trimmed (yak: tools/fur/yak_regions_from_rig.py); beats chain parts |
| Organic mesh without rig | `uv_seams_parts.py --parts material` (paint parts as materials) | `uv_unwrap --method seams` on a closed smooth mesh has no seams and collapses (it warns) |
| Trims, cards, mirrored halves | not scripted yet (see gaps) | cards: root edge fixed, 50% atlas reserved for LODs |

Packing: `--packer uvpm` uses UVPackmaster 4 when installed (falls back to Blender and says so).
UVPM runs headless (its operator has a blocking non-interactive path) but only WITHOUT
`--factory-startup`: that flag skips user extensions. `_uvlib.pack` re-enables it after
`clear_scene()` (read_factory_settings unloads it too). Settings live in
`scene.uvpm4_props.default_main_props` (pixel_margin_enable/pixel_margin/pixel_margin_tex_size,
rotation_enable/rotation_step, heuristic_enable/heuristic_search_time); env UVPM_SEARCH_S (default
10) and UVPM_ROT_STEP (default 15 for ANY) tune it. Success = prefs.engine_retcode 0. The
load_post KeyError UVPM prints after a factory reset is harmless.
Blender: CONCAVE + AXIS_ALIGNED by default (default rotate_method is ANY; CONCAVE + CARDINAL hits
bug #108335). `uv_seams_parts` uses ANY (skin has no grain). Padding = FRACTION pad/tex, pixel exact.

## Seam rules (from the research)
- Humans: ring at each limb end + one line on the underside; torso sides under the arms; back of
  head under the hairline; head/body/hands separate sets; face ~2x, unique, never mirrored.
- Creatures: long seam on the least-seen side (belly for third person); a ring at every ear, horn,
  leg, tail base. Under fur, seams break data (UE `groom_root_uv`, our shell fur read skin UVs):
  few big islands, no mirroring (reverses combing), no overlaps.
- Garments: one island per panel, cut on stitch lines, grain straight, one density for all panels.
- Hard surface: a hard edge requires a UV seam; a seam doesn't require a hard edge.
- Trims: straight strips cut at every angle change, snapped to rows, ±25% density.

## Numbers (conventions, not standards)
Characters ~1500 px/m (Frozenbyte), face 2x, cutscene heads ~3400 px/m, soles/mouth 0.5x; anchors
10.24 px/cm first person, 5.12 third, 2.56 top-down. Padding 4/8/16 px at 1K/2K/4K, halves per mip.
4 texels between lightmap charts (BC 4x4 blocks). One 0-1 texture per set (UE reads UDIMs only as
virtual textures). Lightmaps (UV1) only for baked lighting, never characters. LODs reuse LOD0 UVs.

## Baking sync
MikkT: tangent.w stores the bitangent sign; shader uses interpolated, unnormalised T/B/N; bake and
export the same triangulation (bake.py saves _low_tri). Mirrored copies shift +1 U for the bake
(grader exempts islands at u >= 1). Blender bakes OpenGL normals (our engine); UE wants DirectX
(flip green). BC5 for normals, 16-bit bakes.

## How uv_seams_parts works
1 parts: dominant skin weight per face; bones -> parts by the profile's `uv_parts` regexes walking up
the hierarchy (twist/corrective bones inherit); head split into face (front, weight 2x) + scalp;
stray faces smoothed; parts under 1.5% area merged into their neighbour.
2 seams: part borders; parts with b border loops get b-1 cheapest-path cuts (Prim-like), closed
parts one slit. Edge cost = length x (1 + 8 vis^2) x convexity term; vis = fraction of 48
third-person camera directions (0-45 deg up, all azimuths) that see the vertex unoccluded.
3 Minimum Stretch (SLIM) unwrap, no_flip.
4 refine (6 passes): spots squeezed below half the island's density (fingertips, toes, claws) get
a cut from the island border; islands with L2 > 1.25 get one; re-unwrap.
5 folds: islands with flipped triangles get a cut to the fold (ABF re-unwrap crushed fingers - don't).
6 face attr `uv_weight` from part weights, islands scaled, pack. Also writes face attr `uv_part`.

## Texture sets (head / body)

Research page: https://claude.ai/artifact/3Gb7n1eSoT1RdyJrzHgbF5 (sources there).
- MetaHuman: head and body are separate meshes, materials and textures. Measured on our export
  (Unbled, 3.0 m): head mesh 2.50 m to crown, shared 92-vertex loop at ~2.56 m = 85% of height,
  the neck base. The head owns the whole neck and the tops of the trapezius (T-shirt collar line).
  Head normal/spec bake up to 8K; bodies ship 4K or 2K. Epic still lists the neck seam as a 5.8 issue.
- Character Creator: head, body, arm, leg skin sets. Fortnite guidance: ideally one material per
  mesh; every section is drawn again per pass (depth, shadow, velocity). Split only where it pays.
- Substance Painter: a texture set per material ID; paints across UDIM tiles of one set, never
  across sets. Hence: one material + tiles for painting, per-set materials for the engine.
- Unreal grooms colour strands from the skin texture via Root UV (Hair Attributes). Needs groom
  root UVs matching the skin mesh (else spherical fallback). Body set = tile 1001 so root UVs stay 0-1.

How the scripts do it:
- Profile `uv_sets` (or `--sets '[{"name":"body","parts":["*"],"tex":4096},...]'`, `--sets none`):
  parts match sets by prefix, `*` takes the rest. Defaults: character head = face, head, neck;
  creature head = face, head (neck, horns, hooves, claws stay in the body set as islands).
- `uv_seams_parts`: each set packed into 0-1 then moved to tile 1001+k; face attr `uv_set`, object
  props `uv_sets` / `uv_set_tex`, material slots `M_<name>_<Set>`.
- `uvqa`/grade: each set graded in its own tile (stretch and density normalised per set, so a 4K
  head does not read as stretch), mesh result = worst set; per-set numbers in details.uv.sets;
  `uv_set_seam_ratio` = density jump across the set seams (warn > 2).
- `bake.py`: one image per set and map at the set's size; sets shifted into 0-1 only for the bake.
- `uv_sheet.py`: three UV tiles per set.
Blender traps hit while building it: `me.materials.clear()` / `bm.to_mesh` reset face material
indices (assign indices AFTER the slots exist); an edit-mode round trip reallocates the UV layer
(fetch `me.uv_layers.active.data` on every access); UVPackmaster moves unselected islands too
(each set's packed UVs are saved and written back at the end).

Yak (SkinTokens parts, creature sets, UVPM 60 s): body 17 islands 71.6% fill, L2 1.01; head 2
islands (face + skull star) 52.8% fill, L2 1.02; density body 12.2 px/cm @4K, head 31.6 px/cm @4K
-> seam ratio 2.8 (warn). Head at 2K gives ~15.8 px/cm, ratio ~1.3.
Head as ONE island (no face/skull split, now automatic when a set holds face + head): fill
52.8 -> 58.4%, L2 1.015, the ring seam around the face is gone; the cut runs under the jaw (beard).
The face/skull split only exists to boost face density inside a single shared layout.
Symmetric head (`uv_head_sym.py`, run after uv_seams_parts): clears every cut inside the head,
finds the centre line on the head's mirror plane (nape -> crown -> muzzle tip, picked by HEIGHT:
a hunched creature's nape can sit ahead of its throat), ONE cut chin -> throat on that line, horn
holes stay holes, pins nape/crown/muzzle tip on one vertical line, MINIMUM_STRETCH unwrap.
Yak: mirror mismatch 11.9% -> 1.6%, L2 1.05, spread 0.18, fill 61%, 0 flips. Pinning the whole
centre line straight: 0.6% but L2 1.53 + flips; ANGLE_BASED: area spread 0.67. Don't.
The dark slit on the yak's nose bridge is a scar sculpted into the high (AO), not a UV seam.
Yak final: body 4K (12.2 px/cm, 17 islands, 71.7%), head 2K (17.4 px/cm, 1 symmetric island,
60.9%), seam ratio 1.64 (passes). Small heads on big creatures: head set at half the body size.

EXPERIMENTAL, not part of the chain: `uv_limb_straight.py` (whole-limb parts cut down the inner
side, outer line pinned straight) + `uv_arrange.py` (upright, mirrored MetaHuman-style layout).
On the yak the limbs unrolled as fans with tails (huge shoulder/hip masses, short tapered limbs),
fill 33% with overlaps (mirroring assumes L/R islands of equal size; UniRig meshes are lopsided).
Pure rearrangement of the packed islands: 14-31%. MetaHuman's orderly layout needs near-cylinder
limbs; try these on human bodies, keep packed layouts for bulky creatures.

## Grader (uvqa.py) and calibration
Sander L2 (flips excluded, outliers capped 10x), L-inf p99.5, angle p95, density vs the weighted
target (face attr uv_weight), % area off target, seam density jumps, hard edges not on seams
(skipped when >30% of edges are sharp = flat-shaded import), tiny islands, fill, rasterised
overlap/padding, mirror tags (u >= 1). `uv_sheet.py` = checker renders + stretch/density/mask tiles.

| Mesh | Islands | L2 | angle p95 | spread | fill | flips | verdict |
|---|---|---|---|---|---|---|---|
| MetaHuman body, template UVs | 14 | 1.196 | 3.19 | 0.35 | 72% | 0 | pass (organic limits calibrated on it) |
| MetaHuman body, uv_seams_parts | 13 | 1.014 | 1.35 | 0.11 | 53% | 15 (toe tips) | fail: flips; fill warn |
| same seams, uv_houdini (ABF) | 13 | 1.332 | - | - | 62% | 4304 (2 islands folded) | fail; Blender wins pick |
| Yak (unnamed 52-bone auto-rig), uv_seams_parts | 11 | 1.010 | - | 0.10 | 48% | 0 | pass UV checks; fill warn |
| Bear body (old unwrap_body.py) | 199 | 1.293 | 1.30 | 0.35 | 66% | 2 + 145 degenerate | fail (Smart UV hands/claws) |
| MetaHuman seams, UVPM 60 s, 5 deg | 13 | | | | 64% | 15 | fail: flips only; fill just under 65 |
| MetaHuman, `--split-front torso`, UVPM 60 s | 14 | 1.012 | 1.34 | 0.10 | 66% | 15 | fill passes; flips still fail |
| Yak, `--parts-csv yak_regions.csv`, UVPM 60 s | 16 | 1.009 | 1.30 | 0.09 | 69% | 0 | pass all UV checks (needs fragment cleanup: 31 islands/12 tiny without it) |
| Yak, anatomical regions (bones only + trim + horn/hoof masks, hand from the wrist joint), `--split-front torso` | 21 | 1.010 | - | 0.09 | 68% | 0 | pass all UV checks; seams follow joints |
| Yak seams, UVPM 10 s / 60 s 5 deg | 11 | | | | 55% / 58% | 0 | fill warn; island shapes are the cap |
| Yak, Smart UV Project | 251 | 1.019 | 1.52 | 0.09 | 48% | 1 | warn: 98 tiny islands, fill |
Smart UV scores low stretch because it chops everything into tiny charts: judge it by islands,
tiny islands and fill, not stretch.

## Gaps
- Fill: UVPM lifts it +8-11 points (MH 53->64, yak 48->58) but not to Epic's 72%: the cap is now
  the long concave islands (whole-leg, torso). Torso front/back split (`--split-front torso`,
  opt-in) gave only +1.8 (64->66). What's left is the star-shaped hand and toe islands (splayed
  fingers): next lever is cutting fingers off the palm or packing hands on their own.
- 15 flipped triangles left at MetaHuman toe tips after two fix strategies.
- uv_mirror.py, uv_trim.py, uv_cards.py, Ministry of Flat wrapper: not built (MoF licence unconfirmed).
- No grain-direction check for garments yet.
- UniRig lets hand bones claim ~1/3 of the forearm (29 cm raw, 15 cm after the groom trim) and skins the
  horns ~45% to the muzzle bone: clamp hands at the wrist joint (soft +-2.5 cm) before using its weights.
- split_face on small heads: the face is under the 1.5% small-part merge; 'face' is now exempt.
