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
| Jackal Claw (fodder) | `art-src/enemies/jackal_claw/` (`.blend`, 2K set, `build_jackal_claw.py`) | `game/art/enemies/jackal_claw/jackal_claw.glb` | 14,896 tris; rigid parts `body` > `head` > `mask`, `claw_l`/`claw_r` under `body`, `leg_l`/`leg_r`; pivots at the joints; not yet rigged or wired in (#340). Rebuild by editing the script, not the `.blend` |
| Brute (centaur gunner) | `design/refs/concept/slide-11-*` | | silhouettes, line art, sculpt |
| Multi-F Gun (hero FP weapon) | `art-src/weapons/multi_f/multi_f.blend` (+ 2K textures) | `game/art/weapons/multi_f.glb` | 17,596 tris, 83.2% quads, 13 `snake_case` parts, wired into `multi_f.tscn` (#66) |

## Rules
- **References first** (NEFER's quality standard): before building, check `kb/references/` or research games that do this really well, write the breakdown, match its quality in our style, compare side by side (`kb/guides/references.md`). The PR's References section is checked.
- Only change `art-src/**` and `game/art/**`.
- Deliver the asset only; wiring it into gameplay is a separate task in the gameplay lane.
- Proof: turntable render or in-game capture, plus a wireframe shot when topology was the point.

## Gotchas
- **`agent-tools.mjs blender` hides Python errors** (the traceback goes to stderr and the run looks clean): wrap the script's `main()` in `try` and `traceback.print_exc(file=sys.stdout)`.
- **A glowing material tints everything on it**: give only the faces that should glow the emissive material; dark details on the same part (the Jackal mask's eyes) keep the plain one.
- **Godot 4.6 headless `.glb` loading without `--import`**: running `godot --headless` tests or `screenshot_rig.tscn` on a fresh checkout where the editor hasn't run `--import` returns `null` for `load("res://...glb")`. Use `res://art/weapons/glb_loader.gd` (`ResourceLoader.load` first, `GLTFDocument.append_from_buffer` fallback) so `.glb` scenes work in both the Editor and headless CI/capture runs.
- **Check paint in Godot, not only in Blender**: metallic around 0.5 plus strong baked occlusion made the Multi-F's gunmetal render near black (no reflections to light a metal). Keep metallic low (about 0.2 or less on painted metal) and occlusion to crevices.
- **Cycles re-baking on an existing `.blend`**: always clear `scene.render.bake.use_selected_to_active = False` and join temporary copies (or set `use_clear = False`) when baking an entire multi-object asset to one UV sheet, otherwise `use_selected_to_active` errors or `use_clear` wipes every object except the last.
