# Blender to Godot

How art gets from Blender into the game. Written for Blender 4.5+/5.x and Godot 4.6.x, 2026-12-06. The `blender` skill covers Blender itself in depth; this guide is only our pipeline. Ignore that skill's Unreal/FBX export steps: we export glTF.

## Where files go
| What | Where | Git |
|---|---|---|
| Source `.blend` | `art-src/<category>/<name>.blend` | LFS |
| Exported model | `game/art/<category>/<name>.glb` | LFS |
| Textures (if not embedded) | `game/art/<category>/textures/` | LFS |

Godot can import `.blend` directly, but only if every machine and the CI have Blender configured in the editor. **We commit `.glb` exports instead**, so the build never needs Blender.

> **Headless / fresh-checkout `.glb` gotcha (Godot 4.6.2, verified 2026-12-07):** without `.godot/imported/` populated by `godot --import`, `load("res://...glb")` returns `null` in headless tests and `screenshot_rig.tscn`. Attach `res://art/weapons/glb_loader.gd` (uses native `ResourceLoader.load` when imported and falls back to `GLTFDocument.append_from_buffer` when unimported) so scenes render and pass tests everywhere.

## Two ways to drive Blender
- **Blender MCP** (`blender` server in `.mcp.json` / `.gemini/settings.json`): talks to a running Blender with the MCP add-on enabled. Best for interactive modelling and looking at the result.
- **Headless** `blender -b`: no UI, scriptable, good for exports and batch work:
  ```
  blender -b art-src/enemies/fodder.blend --python-expr "import bpy; bpy.ops.export_scene.gltf(filepath='game/art/enemies/fodder.glb', export_format='GLB', export_apply=True)"
  ```

## Modelling rules
- **Scale:** 1 Blender unit = 1 metre = 1 Godot unit. Model at real size (a door is ~2.1 m).
- **Orientation:** Godot's forward is **-Z**. The glTF exporter (`export_yup=True`) maps Blender **+Y** to Godot **-Z**, so model characters and directional props **facing +Y** in Blender (you see their back in Blender's Front view). Confirmed in #66 with `multi_f.glb` in Godot 4.6.2 (barrel at `+Y` in Blender aims straight down `-Z` in Godot).
- **Apply transforms** (Ctrl+A, all) before export. Unapplied scale is the top cause of wrong-sized collisions and stretched physics.
- **Origin** at the base centre for props and characters (feet on the floor), pivot point for doors and hinged parts.
- **Budgets** (triangles, texture size) are in `swarm/lanes/art.md`. Over budget = sent back.
- **Names:** objects and materials in `snake_case`, no `.001` suffixes in the export.

## Collision and special nodes via name suffixes
Godot reads suffixes on object names at import:
| Suffix | Result |
|---|---|
| `-col` | mesh + a static collision from its shape |
| `-colonly` | collision only, mesh hidden |
| `-convcolonly` | convex collision only (cheaper, for dynamic objects) |
| `-navmesh` | navigation mesh source |
| `-noimp` | not imported (helpers, references) |

Prefer a simple `-colonly` proxy over `-col` on a detailed mesh.

## Materials
- Use Principled BSDF with image textures; that's what glTF carries over. Procedural node setups don't export; bake them to textures first (the `blender` skill covers baking).
- Packed maps: glTF uses metallic in **blue** and roughness in **green** of one texture. The exporter packs this for you when the inputs are image textures.
- After import, if a material needs Godot-specific tweaks (emission strength, transparency mode), set them in the import dialog's material override or a `.tres` next to the model, never by editing the `.glb`.

## Animation
- One armature per character; actions named `snake_case` (`walk`, `attack_lunge`). Export with "Animation" enabled; Godot creates an `AnimationPlayer` with the same names.
- Root motion: decide per character in its lane file; don't mix.

## Proof for art tasks
A turntable render from Blender (EEVEE, 8–12 frames into a GIF or a 2×2 contact sheet) on a neutral background, **or** the asset in a Godot test scene captured per `proof-capture.md`. Include a wireframe view if the task was about topology.

## Generated or scanned meshes
Dense or messy meshes (from generators or sculpts) go through retopology first: `game-retopo` by default, `manual-retopo` for tasks labelled `asset:hero`. Then UVs, bake, and export here. Matching a concept image? Use `reference-inspector` to measure the result against it.

## Checklist before the PR
- [ ] Transforms applied, origin correct, real-world scale
- [ ] Within the triangle and texture budget
- [ ] `.glb` exported to the right folder, `.blend` saved in `art-src/`
- [ ] Imports in Godot without warnings; collision present if needed
- [ ] Proof render attached
