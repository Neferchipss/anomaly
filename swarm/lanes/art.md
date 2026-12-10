# Lane: Art

<!-- Placeholder budgets until the game's art direction is locked. The orchestrator updates them with Nefer. -->

## What this lane is
3D models, textures, materials and animations, made in Blender and exported to Godot as `.glb`.

## Read first
- `kb/guides/blender-to-godot.md` (the pipeline: folders, scale, orientation, collision, export)
- `kb/guides/proof-capture.md` (turntable or in-game capture)
- Skills: `blender`; `reference-inspector` when matching a concept image; retopology per the table below
- `kb/guides/image-generation.md`: concept art, turnaround sheets and hand-painted textures with Nano Banana (`tool:imagegen` tasks, Antigravity workers)
- Look: `kb/art-bible.md`. FMF2-style comic rendering comes mostly from shaders (`lane:feel`), so models need clean silhouettes and readable, chunky shapes more than fine surface detail

## Retopology: which skill
| Asset | Label | Skill | Bar |
|---|---|---|---|
| Most assets (props, environment, background enemies) | none | `game-retopo` (automatic, graded) | passes the grader, shading-clean, within budget |
| **Hero assets**: main enemies seen up close, the first-person weapon, anything the orchestrator marks | `asset:hero` | `manual-retopo` (designed edge flow, scripted patch fills) | quad cage: loops on every design line, deformation loops at joints, poles off curved highlights |

Only the orchestrator adds `asset:hero`, and hero assets get the higher budgets below. A hero task still runs the `game-retopo` grader on the result as a check.

## Rigging
| Character | How | Who can do it |
|---|---|---|
| Human-shaped | **Rigify** (bundled with Blender), deform bones only on export, mapped to Godot's humanoid skeleton profile | any art worker |
| Creatures, odd anatomy | **UniRig** skeleton + **SkinTokens** weights (`--use_skeleton`), then fix the head weights by hand | only machines with `rigging` (task labelled `tool:rigging`) |

Every rig task's proof shows the model in at least three test poses (arms raised, crouch, twist), and runs the `game-retopo` grader's posed-deformation check. A rig that only looks right in the rest pose is not done.

## Budgets (placeholder)
| Asset | Triangles | Textures |
|---|---|---|
| Fodder enemy | 8k–15k | 1× 2048 set |
| Brute / boss enemy (hero) | 20k–35k | 1–2× 2048 sets |
| Weapon, first-person (hero) | 10k–20k | 1× 2048 set + detail normal |
| Large prop (door, machine) | 2k–6k | 1024–2048, or a shared trim sheet |
| Small prop | under 1.5k | shared atlas or trim sheet |
| Modular wall / floor piece | under 1k | shared trim sheet |

A "set" = base colour, normal, and packed occlusion/roughness/metallic. Target is desktop (Forward+), but FURY's 4 GB GPU sets the ceiling: keep total texture memory modest and prefer shared trim sheets for environments.

## What exists
| Asset | Source | Export | Notes |
|---|---|---|---|
| Level 1 walks kit (#343) | `art-src/env/level1/walks_kit.blend` (built by `build_walks_kit.py`; `dress_walks.py` places it) | `game/art/env/level1/*.glb` | 16 pieces, 120–844 tris; placed with `dry_cistern_prop.gd` (#335), so keep its material names. Open bmesh surfaces: check winding, an inverted face renders as solid ink |
| Jackal Claw (fodder) sculpt | `design/refs/concept/fodder-jackal-*` | | concept, colour sheet and a Blender sculpt exist; earlier retopo work outside this repo |
| Jackal Claw (fodder) | `art-src/enemies/jackal_claw/` (`.blend`, 2K set, `build_claw_from_sculpt.py`) | `game/art/enemies/jackal_claw/jackal_claw.glb` | 14,448 tris, built from the team sculpt's `retopo` + decimated mid-poly (#438); rigid parts `body` > `head` > `mask`, `claw_l`/`claw_r` under `body`, `leg_l`/`leg_r`; pivots at the joints. Rebuild with the script run on the sculpt `.blend`, then `godot --import` (see `kb/references/jackal-claw-model.md`). The old procedural builder lives on as `jackal_pouncer/claw_builders_legacy.py` |
| Jackal Pouncer (fodder B) | `art-src/enemies/jackal_pouncer/` (`.blend`, 2K set, `build_jackal_pouncer.py`) | `game/art/enemies/jackal_pouncer/jackal_pouncer.glb` | 10,840 tris; rigid parts `body` > `head`, `arm_l/r`, `bottle_l/r`; `leg_l/r`; only the bottle tanks are amber (material `jackal_bottle`). The script execs the Claw's builders (no copy), so Claw changes carry over; not wired in yet (#377) |
| Boss Core (final boss centrepiece, #561) | `art-src/enemies/boss/` (`.blend`, 2K set in `core_textures/`, `build_core.py` execs the Claw's builders) | `game/art/enemies/boss/core.glb` | 14,120 tris, 8.1 m; rigid parts `body`, `petal_0..3`, `valve_0..2`, `valve_0..2_broken` (hidden), `iris` > `iris_lid_up/down` (open = lids rotate about X by ±100°); only valve funnels and the iris lens are amber (material `core_glow`); proof scenes `core_viewer*.tscn` |
| Jackal Pouncer (fodder B) | `art-src/enemies/jackal_pouncer/` (`.blend`, 2K set, `build_pouncer_from_claw.py`, README lists the changes) | `game/art/enemies/jackal_pouncer/jackal_pouncer.glb` | 11,162 tris, derived from the team Claw mesh (#484): slimmed body/legs/head, mask merged into `head`, machine claws scaled into `arm_l/r`, modelled bottles; Claw albedo recoloured violet, same UVs/normal/ORM; only the flat amber `jackal_bottle` (bottles) is amber. Parts `body` > `head`, `arm_l/r`, `bottle_l/r`; `leg_l/r`. Re-run the script when the Claw changes |
| Brute (centaur gunner) | `art-src/enemies/brute/` (`.blend`, 2K set, `build_brute.py`; source = NEFER's Higgsfield mesh, kept out of git in `.swarm/src/`) | `game/art/enemies/brute/brute.glb` | 21.0k tris visible; shoulder 3.04 m; rigid parts `body` > `torso` > `head`, `gatling_arm` > `gatling_barrel`, `feed_drum`, `feed_drum_stump`; `leg_fl/fr/rl/rr`, `rear_tank`, `rear_tank_burst` under `body`. Amber only on drum and tank (`brute_amber`); stump and burst hidden by default (glb extra `hidden_by_default`). Source scaled 4x, decimated with its UVs kept, cut by UV plate into parts. Not wired in yet; `brute_viewer.tscn` is the proof scene (#396) |
| Scrap Kite (air enemy, hero) | `art-src/enemies/scrap_kite/` (`build_scrap_kite.py` + `kite_segments.py` + `.blend`, 2K set) | `game/art/enemies/scrap_kite/scrap_kite.glb` (+ `scrap_kite_core_broken.glb`) | 12,732 tris, ten rigid parts with joint pivots; made from NEFER's Higgsfield mesh (not in git, release `art-sources`) cut by face centre, decimated per part, re-UVed and baked to 2K; only `kite_core` glass glows. Details in `kb/references/scrap-kite.md` (#522) |
| Boss Piston Arm (hero, phase 1) | `art-src/enemies/boss/` (`build_piston_arm.py` + `.blend`, 2K set) | `game/art/enemies/boss/piston_arm.glb` | 8,372 tris; bones `shoulder` > `elbow` > `wrist` > `knuckle`, plus `piston`; actions idle, slam, sweep, jab, retract, die (ends torn out). Origin = wall face, points -Z in Godot; only `knuckle_joint` uses amber `piston_knuckle`. `test_piston_arm_model.gd` holds the contract (#560) |
| Brute (centaur gunner) | `design/refs/concept/slide-11-*` | | silhouettes, line art, sculpt |
| Dry Cistern kit (L1 A1) | `art-src/env/level1/build_kit.py` -> `dry_cistern_kit.blend` | `game/art/env/level1/*.glb` | 10 flat-colour pieces (panels with waterline, pump head, pipes, sluice gate, rubble, dead trees), all under 1.3k tris; `dry_cistern_prop.gd` loads a glb and swaps in the comic shader + ink pass by material name; visual only, no collision. Cover shells envelop the greybox boxes by 1–2 cm (tops 5–8 mm above, or the box shows through); `cistern_surface.gdshader` gives any CSG box world-space masonry, tide lines and cracked silt with the comic lighting (generated by `build_surface_shader.py`; re-run it if the comic shader changes) (#335) |
| Breakable prop kit (#629) | `art-src/props/breakables/` (`build_breakables.py` + `breakables.blend`) | `game/art/props/breakables/bk_*.glb` | crate, drum, lamp, jar, junk, each intact + `_broken` (284-548 tris) plus `bk_rivet_mark.glb`, the bone-white X-on-rivets mark that flags a breakable (never amber/cyan/red/green). `breakable_prop.gd` (`kind`, `broken`) gives comic shader + ink by material name, no collision; `breakables_lineup.tscn` / `breakables_level1_still.tscn` are the proof scenes. Details in `kb/references/breakables.md` |
| Tool pickups (#860) | `art-src/pickups/` (`build_tool_pickups.py` + `tool_pickups.blend`) | `game/art/pickups/tool_{grapple,volley,satchel}.glb` | 852–1,428 tris, one surface; palette-swatch UVs, the 8 colours live in `pickups/tool_pickup.gd` (`PALETTE`); `tool_pickups_lineup.tscn` is the proof scene |
| Multi-F Gun (hero FP weapon) | `art-src/weapons/multi_f/multi_f.blend` (+ 2K textures) | `game/art/weapons/multi_f.glb` | 17,596 tris, 83.2% quads, 13 `snake_case` parts, wired into `multi_f.tscn` (#66) |
| Crusher Pit kit (Level 2 A1) | `art-src/env/level2/` (`build_crusher_kit.py` + `.blend`; `dress_crusher_pit.py` dresses the scene once; `build_crusher_surface_shader.py` generates the shader) | `game/art/env/level2/cp_*.glb` | 14 pieces, 144–1,872 tris (3 colour-worn containers, press head, 16 m crusher platen, wall bay, cover shell, scrap piles, ladder, cable span, chute hood, hook + plate, half-built cage); `crusher_pit_prop.gd` gives comic shader + ink hull by material name, no collision; chute hoods screen the `SpawnChute` mouths; warm-white exit frame is visual only. A camera placed inside a closed kit shell sees only its inside: keep proof cameras on roofs/floor (#400) |
| Level 2 walks dressing (#485) | `art-src/env/level2/dress_walks.py` (run once on the greybox scenes) | `Dressing` node in `l2_c2a_riggers_gap.tscn` / `l2_c2b_cable_catwalk.tscn` | Reuses the `cp_*` / `dd_*` kit via `crusher_pit_prop.gd` and `crusher_surface.gdshader`; wall stacks are containers scaled 0.5 in depth so they hug the walls; cables are `cp_cable_span` stretched between two points; wreck backdrop scaled 1.9x (no collision). Only visual-only arm boxes are hidden |
| Level 3 walks dressing (#486) | `art-src/env/level3/dress_walks.py` (run once on the greybox scenes) | `Dressing` node in `l3_c3a_shanty_overpass.tscn` / `l3_c3b_blast_breach.tscn` | Reuses the `l3_*` kit via `bazaar_prop.gd` and `bazaar_surface.gdshader`; wall rows are `l3_stack_*` at x scale 1.45 on both inner wall faces (3-4 tiers); the barricade's rubble crown is a child of `CrackedBarricade/Panels` so it vanishes when the satchel opens it; wreck backdrop scaled 2.5x (no collision) |
| Windmill Basin kit (Level 1 A2) | `art-src/env/level1/` (`build_windmill_kit.py` + `.blend`) | `game/art/env/level1/wb_*.glb` | 13 pieces; `windmill_basin_prop.gd` gives comic shader + ink hull, no collision; `windmill_surface.gdshader` (generated) paints greybox boxes (#342) |
| Slanted Bazaar kit (Level 3 A1) | `art-src/env/level3/` (`build_bazaar_kit.py` + `.blend`; `dress_bazaar.py` dresses the scene once; `build_bazaar_surface_shader.py` generates `bazaar_surface.gdshader`) | `game/art/env/level3/l3_*.glb` | 24 pieces, 120–2,960 tris: bus hull shells + tread gouges, step crates, carts, stall screens, facades, back-wall stacks, plank bridges, laundry, roof litter, tread scar, chute tarp/curtain, billboard + shrine. `bazaar_prop.gd` gives comic shader + ink hull (materials ending `_nl` = flat paint, no outline), no collision. Shells are children of the collision boxes they wrap (origin = box centre or bottom) so a layout nudge carries the dressing (#408) |
| Boss siphon cable kit (L5 boss) | `art-src/enemies/boss/` (`build_siphon_cable.py` + `.blend`) | `game/art/enemies/boss/siphon_cable.glb` | 1,400 tris, 4 top-level objects at x offsets: `siphon_segment` (1.5 m, origin top, runs down), `siphon_end_clamp`, `siphon_anchor` (origin = cable attach point, girder above), `siphon_anchor_broken`. Same 4-strand black bundle as L1-L4 (`1d1819`, clamp `4a474d`) at ~2.2x. Material `siphon_weakpoint` (`#ffb21f`, only on the anchor lens band) is the weakpoint: collider and glow belong to the boss task. `siphon_cable_proof.tscn` shows the comic-shader setup (#562) |
| base08 bunker kit (team art, #439) | `art-src/env/kit_base08/base08.blend` (`build_base08.py` builds, `build_b08_trim_shader.py` generates the shader; `pieces.json` is the piece list) | `game/art/env/kit_base08/b08_*.glb` + `.tscn` | 151 unique pieces from 665 source meshes, each a `StaticBody3D` with the shared `b08_trim.tres` (slate) or `b08_trim_orange.tres` plus box/boxes/convex/trimesh collision; `kit_base08_catalogue.tscn` lays them out in rows; README lists size in grid units (1.28 m) and tris. Origin = bottom centre. Wall/floor panels are built in the object's local frame (the source rotates copies), everything else keeps its placed orientation |
| Remnant props (D-006, #654) | `art-src/props/remnants/` (`build_remnants.py` -> glb, `build_scenes.gd` -> scenes, `make_palette.py`) | `game/art/props/remnants/<id>.tscn` | 10 props (ration_tag, boot, wedding_wire, work_card, radio_battery, tin_cup, spectacles, key_ring, spoon, dog_tag), 204-640 tris, 10-28 cm; root `MeshInstance3D` `Model`, base pivot; shared `remnant_trim.tres` (comic shader + 8-swatch palette UV; `emissive_energy` is the pickup's pulse slot). Parts thinner than ~5 mm vanish under the ink pass |
| Killing Yard dressing (Level 4 A2, #604) | `art-src/env/level4/dress_killing_yard.py` (run once on the greybox scene) | `game/art/env/level4/yard_prop.gd` | Visual-only `Dressing` node in `l4_a2_killing_yard.tscn`: base08 pieces (slate only: the orange trim reads red) via `kit =` plus primitives for dragon's teeth, sandbag walls, floodlight rigs, emplacements; ~240 nodes, bench 172 fps avg vs 203 before. Use `b08_*.glb` meshes, not the `.tscn` (those carry collision); AABB origins are bottom-centre in X/Z, length runs along Z. Kit decals are red: skip them |

## Rules
- **References first** (NEFER's quality standard): before building, check `kb/references/` or research games that do this really well, write the breakdown, match its quality in our style, compare side by side (`kb/guides/references.md`). The PR's References section is checked.
- Only change `art-src/**` and `game/art/**`.
- Deliver the asset only; wiring it into gameplay is a separate task in the gameplay lane.
- Proof: turntable render or in-game capture, plus a wireframe shot when topology was the point.

## Gotchas
- **AI-mesh to rigid parts (#522):** import the glb, bake its object matrix into the mesh, scale, then assign each face to a part by its centre (`kite_segments.part_of`) and decimate each part on its own; split first, shift to the body origin after. Bake per part with `use_selected_to_active`, `use_clear=False` (fill the image first), cage 2 cm. Don't name a scratch file `inspect.py` in a folder you run python from: it shadows the stdlib.
- **Dressing a greybox arena:** keep the CSG collision boxes and give them a world-space pattern `ShaderMaterial` (no UVs, no moved collision); lay thin collision-free kit shells over cover. Capture the "before" shots first.
- **Never name a mesh object like a bone** (#560): Godot renames the bone (`wrist` became `wrist_2`) with no error. Check bone names on the loaded `.glb`, not in Blender.
- **A `spawn_scene` shot adds to the spec's `scene`**: to show one variant per shot, make `scene` an empty stage and spawn every variant (#560).
- **`agent-tools.mjs blender` hides Python errors** (the traceback goes to stderr and the run looks clean): wrap the script's `main()` in `try` and `traceback.print_exc(file=sys.stdout)`.
- **A glowing material tints everything on it**: give only the faces that should glow the emissive material; dark details on the same part (the Jackal mask's eyes) keep the plain one.
- **Godot 4.6 headless `.glb` loading without `--import`**: running `godot --headless` tests or `screenshot_rig.tscn` on a fresh checkout where the editor hasn't run `--import` returns `null` for `load("res://...glb")`. Use `res://art/weapons/glb_loader.gd` (`ResourceLoader.load` first, `GLTFDocument.append_from_buffer` fallback) so `.glb` scenes work in both the Editor and headless CI/capture runs.
- **Check paint in Godot, not only in Blender**: metallic around 0.5 plus strong baked occlusion made the Multi-F's gunmetal render near black (no reflections to light a metal). Keep metallic low (about 0.2 or less on painted metal) and occlusion to crevices.
- **Horizon backdrops** (`wreck_backdrop.gdshader`): `fog_disabled` alone is not enough. Also squash clip depth in `vertex()` (`POSITION.z *= 0.001`, reverse-Z) so the world always draws in front; that depth also falls under the comic outline pass's sky epsilon, so no fog-tinted ink lands on it.
- **Cycles re-baking on an existing `.blend`**: always clear `scene.render.bake.use_selected_to_active = False` and join temporary copies (or set `use_clear = False`) when baking an entire multi-object asset to one UV sheet, otherwise `use_selected_to_active` errors or `use_clear` wipes every object except the last.
- **Dress a slanted/rotated greybox by parenting kit nodes to the collision boxes they wrap** (child `Transform3D` = box-local offset, e.g. `(0, -h/2, 0)` for a shell whose origin is its bottom). No world-to-slope maths, and nudging the layout carries the dressing. Dress scripts must not alter `size`/`transform` of collision nodes; check `git diff -U0` shows no `-size`/`-transform` on a `use_collision` box (#408).
