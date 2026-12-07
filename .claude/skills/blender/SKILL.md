---
name: blender
description: Power-user Blender playbook (3.0 → 5.3, main install 5.1) for driving the user's live Blender through the official Blender Lab MCP (execute_blender_code, screenshots, scene summaries) or headless `blender -b`. Covers modeling (hard surface, subdivision, booleans, bmesh, modular kits, blockout→detail with validation), game assets for Unreal Engine 5 (normals, UVs, baking, LODs, UCX collision, FBX/glTF export, UE naming, ORM packing), rigging and animation for UE (Auto-Rig Pro, Rigify, hand-built rigs, Mannequin retarget, slotted actions), lookdev and rendering (Cycles/EEVEE, AgX, product, portfolio and engine-match renders, AI-reference passes), Geometry Nodes, archviz, add-on/tool development, Python API version changes and known bugs. Use this whenever Blender, bpy, .blend files, Cycles, EEVEE, Geometry Nodes, Rigify, Auto-Rig Pro or any `mcp__blender__*` tool is involved, or when a modeling, game-asset, render or export task could reasonably be done in Blender — even if the user doesn't say "Blender".
---

# Blender — power-user playbook

The user is an extreme Blender power user and game tech artist (UE5 5.5–5.8 plus engine-agnostic glTF/FBX/USD). **Just do the work.** Don't explain basics or teach unless asked; explain only decisions that aren't obvious, and gotchas you hit.

**Setup:** this skill was verified on one laptop (Windows 11, RTX 3060 6 GB VRAM, Blender 5.1.1). Your machine may differ: the tools and add-ons every worker has are listed in `swarm/tools.json`; never assume an add-on is installed unless it's listed there (check with `bpy.context.preferences.addons`).

## House rules

- **Save before big operations.** Before a destructive or wide operation (applying modifiers, remeshing, booleans on real meshes, batch edits, deleting, import over an existing scene), save an incremental copy: `bpy.ops.wm.save_as_mainfile(filepath=..._v###.blend, copy=True)`. If the file is unsaved, ask where to save it.
- **Keep MCP calls lean.** These sessions use up the user's limits. Batch a whole build step into one `execute_blender_code` call and return a compact dict, not prints. Take screenshots only at milestones.
- **Never publish Artifacts.** The user has said no to publishing. When they need to see a render or screenshot, save it to disk (PNG, or a local HTML contact sheet for several images) and give the full absolute path to open. Images in tool results don't render on their client, so don't rely on those either.
- **Respect the scene.** Inspect it before acting, and never assume missing values. Don't rename, reorganize or delete existing objects, collections or materials unless the task requires it. Don't destructively modify objects without confirmation unless they're ones you created this session.
- **UE conventions by default:** `SM_` / `SK_` / `A_` / `M_` / `MI_` / `T_` prefixes, texture suffixes `_BC` / `_N` / `_ORM` (Occlusion, Roughness, Metallic → R, G, B), **DirectX normals** for UE (Blender bakes OpenGL, so flip green), and `UCX_` / `UBX_` / `USP_` / `UCP_` collision plus `SOCKET_` names. Glance at `05 §5.6` for object naming.
- **Verify before claiming.** "success" from a tool proves nothing. Check counts, bounding boxes, validation and a look.

## Two ways to drive Blender

| Mode | Use when | How |
|---|---|---|
| **Live (official Blender Lab MCP, `mcp__blender__*`)** | Anything in the user's open Blender, which is the default | See the next section. |
| **Headless** | Batch exports, overnight renders, file processing without touching the open session, tests | `blender.exe -b file.blend --factory-startup --python-exit-code 1 -P job.py -- args`. Without `--python-exit-code`, a Python error exits **0**. Arguments run left to right, so put `-E` / `-o` / `-F` / `-P` **before** `-f` / `-a`. Write results to JSON, not stdout. Timers, undo, `render.opengl` and screenshots don't work in `-b`. See `python-api-versions.md §3`. |

### Live MCP: tools and connection

The server is `blender-mcp` v1.0.3, from projects.blender.org/lab/blender_mcp, registered at user scope as `blender`. The add-on is `mcp` in Blender's `lab_blender_org` extension repo. The add-on stays at v1.0.0 even upstream, because server and add-on versions are separate. On 2026-11-25 its files were patched from upstream `main` to fix #31, where large responses such as screenshots were truncated. The original is backed up at `~/blender-skill-research/mcp-addon-backup-1.0.0`. If Blender's extension updater ever reinstalls 1.0.0 without that fix and screenshots come back cut off, re-copy `deferred_tool.py` and `mcp_to_blender_server.py` from `projects.blender.org/lab/blender_mcp/src/branch/main/addon/blender_mcp_addon/`.

**If tools fail to connect:**
- Blender must be running with the add-on enabled.
- Preferences → System → Network → **Allow Online Access** must be on, or the server won't start.
- Start the server from the add-on preferences, or enable auto-start.
- The protocol differs from community `blender-mcp`/`mcp-for-blender`, so never mix their add-on and server.

| Need | Tool |
|---|---|
| Orient in a scene (do this first) | `get_objects_summary`, `get_blendfile_summary_usage_guess` / `_datablocks` / `_path_info` / `_missing_files` |
| One object in depth | `get_object_detail_summary` |
| Run bpy | `execute_blender_code` (`_for_cli` variants run a background Blender on a .blend file) |
| See it | `get_screenshot_of_area_as_image`, `get_screenshot_of_window_as_image`, `render_viewport_to_path`, `render_thumbnail_to_path`, `jump_to_view3d_object_by_name` |
| Look up the API or manual for the installed version | `search_api_docs`, `get_python_api_docs`, `search_manual_docs`. Prefer these over memory when unsure of an operator signature or enum. |

**`execute_blender_code` returns data through a variable named `result`,** which must be a JSON-serializable dict. A bad `result` is rejected only **after** the code has already run, so side effects such as a save have already happened. Convert Vectors and tuples to lists.

**Load the helpers once per session** in your first `execute_blender_code` call:
```python
import sys, os, importlib; p = os.path.abspath(".claude/skills/blender/scripts")  # Blender started from the repo root
sys.path.insert(0, p) if p not in sys.path else None
import mlib, compat; importlib.reload(mlib); importlib.reload(compat)
```
- `mlib` (tested on 5.1):
  - `mesh_report(ob)` checks non-manifold, open edges, loose geometry, zero-area faces, doubles, flipped or inward normals, unapplied scale, poles and islands.
  - `world_bbox(objs)`, `floating_parts(objs)`, `self_intersections(ob)`, `objects_intersect(a,b)`, `gap_between(a,b)`.
  - `obj_from_bmesh(name, bm)`.
  - `render_views(objs, out_dir, views=("front","right","top","persp"), wire=False)` renders isolated Workbench views in about 0.1–0.3 s each and restores the user's camera and render settings.
- `compat` holds version shims:
  - `eevee_id()`
  - `action_fcurves(id)`, which goes through channelbags on 4.4+
  - `set_gn_input(mod, "Count", 7)`, which takes the input's display name or identifier and handles the 5.2+ API
  - `boolean_solver("MANIFOLD"|"FAST")`
  - `compositor_tree(scene)`
  - `principled_input(node, old_name)`
  - `run_op(...)`

## The working loop

1. **Orient.** Check `bpy.app.version`, units, the active scene, and existing objects and collections. This is one cheap call.
2. **Clarify only the user's forks.** These are real dimensions, poly/texture budget, target (UE static or skeletal, glTF, portfolio render), style, and "exact vs representative". How to build it is your call.
3. **Look it up** in the routing table below. For anything version-sensitive, check `python-api-versions.md §1` or `search_api_docs`. Guessed property and enum names are the main cause of silently broken scripts.
4. **Build in batches.** Use one `execute_blender_code` call per logical step. Prefer the data API and bmesh. Call `bpy.ops` only where needed, with `context.temp_override(window=, area=, region=)`, and **check its return set**, because a headless `{'CANCELLED'}` raises nothing.
5. **Verify with numbers.** Use `mesh_report`, bounding boxes, tri counts, and modifier results via `evaluated_get(depsgraph)`.
6. **Look.** At milestones, capture a screenshot or `render_views` and inspect it yourself. When the user needs to see it, save it to disk and give them the full path.
7. **Save** at milestones (incremental) and before anything destructive.

## Routing: where to read next

| Task | Reference |
|---|---|
| Any modeling: props, hard surface, subdivision, booleans, modular, from reference | `references/modeling.md`. Always read §0 (the 20 rules) and §5.7–5.8 (LLM failure modes, blockout loop) before building. |
| Normals, UVs, texel density, baking, LODs, collision, sockets, FBX/glTF/USD export, UE import settings | `references/game-pipeline-ue5.md` (§7 gotchas, §8 quick recipes) |
| Rigging and animation for UE: armatures, ARP/Rigify, root motion, slotted actions, shape keys, retarget to Manny | `references/game-pipeline-ue5.md §4–5` |
| Shading, lighting, Cycles/EEVEE, color management, cameras, compositor, GN zones and recipes, sculpt, NPR, VRAM limits | `references/lookdev-rendering.md` |
| Cloth: Simply Cloth Helper (drapes, presets, pins, sewing) and Garment Tool (2D sewing patterns -> garments, stitches, finalize), their 5.x fixes | `references/cloth-addons.md` |
| Archviz: SketchUp/CAD/IFC import, interiors, glass, two-point perspective, big scenes, UE/Twinmotion handoff | `references/archviz.md` |
| Writing add-ons and tools: operators, modal, UI, keymaps, handlers, msgbus, gpu drawing, extensions, testing | `references/addon-tooldev.md` |
| bpy API, context, depsgraph, headless CLI, GPU selection, pip, MCP internals, version map 3.0→5.3, compat shim | `references/python-api-versions.md` |
| Retopo, auto-quad remesh, topology grading, game-ready chain for AI, sculpt or scan meshes | the **`game-retopo`** skill. Blender is the DCC; that skill owns the method and grading. |

Read only the relevant section. Every reference has a contents line at the top. Claims are tagged `[verified 5.1]` / `[V]` (tested or doc-checked) versus `[COMMUNITY]` / `[K]` / `[?]` / `[UNCERTAIN]`. Treat the weaker tags as hypotheses and test them before relying on them.

## Which tool for the job

The user also has Houdini 22 (`houdini-gamedev` skill), SketchUp 2023 (`sketchup` skill), and Higgsfield generation. Route by strength, and say so in one line when it isn't Blender:

| Task | Best home |
|---|---|
| Hand modeling, hard surface, modular kits, UV/bake for normal props, rigging, animation, quick lookdev, portfolio renders | **Blender** |
| Heavy procedural work (terrain, large scatter, destruction or FLIP baked to VAT, grooms at scale, PDG batch over many assets, HDAs for UE) | **Houdini** |
| Architectural massing from plans, quantity takeoffs, clean planar archviz geometry | **SketchUp**, then Blender for lookdev or UE. SketchUp 2023 can't export glTF and Blender 5.0+ dropped COLLADA, so use **FBX**. See `archviz.md`. |
| AI-generated base meshes, image or video from renders | Higgsfield, then Blender and the `game-retopo` skill for cleanup |
| Multi-part bakes with skew painting and curvature | Marmoset or Substance. Blender has no curvature bake and no bake groups. |

**Handoffs:**
- Houdini ↔ Blender: FBX or USD for meshes, Alembic for caches.
- Keep UE units in mind: 1 uu = 1 cm, while Blender works in metres at unit scale 1.0.
- Apply transforms before every handoff.

## Versions: 3.0 → 5.3, staying current

- **Always branch on `bpy.app.version`.** The user works across versions. The main install is 5.1. **5.2 LTS** (2026-07) and **5.3** (2026-11-10) are out, and 4.5 is the previous LTS.
- When a version newer than this skill appears, read `https://developer.blender.org/docs/release_notes/<X.Y>/python_api/` (plus the `/pipeline_assets_io/`, `/modeling/`, `/animation_rigging/` and `/cycles/` pages) and `https://docs.blender.org/api/<X.Y>/change_log.html` **before** writing version-sensitive code. Then add what you learn to `python-api-versions.md §1`.
- Deprecations show up as `DeprecationWarning` on stderr. Introspect when unsure, e.g. `hasattr(...)` or `bpy.types.X.bl_rna.properties.keys()`.

The breaks you'll hit most:

| Version | Change |
|---|---|
| 3.2 / 4.0 | The context-override dict was replaced by `context.temp_override()`; the dict form fails from 4.0 |
| 4.0 | Principled BSDF socket renames (`Subsurface`→weight, `Specular`→`Specular IOR Level`, `Emission`→`Emission Color`, …); bone collections replace layers; GN `tree.interface` |
| 4.1 | Auto Smooth removed. Use `shade_auto_smooth` / Smooth by Angle modifier, or `mesh.set_sharp_from_angle()`. Opening old files appends a modifier that can change shading. |
| 4.2 | EEVEE Next (`BLENDER_EEVEE_NEXT` in 4.2–4.5); extensions platform; bloom removed |
| 4.4 | Slotted actions: when assigning an action, also set `animation_data.action_slot` |
| 4.5 | Boolean `MANIFOLD` solver |
| 5.0 | `action.fcurves` gone (use channelbags via `compat`); engine id back to `BLENDER_EEVEE`; `scene.node_tree` → `scene.compositing_node_group` (starts empty); boolean `FAST`→`FLOAT`; `bgl` gone; new C++ FBX importer `wm.fbx_import`; COLLADA removed; `use_nodes` deprecated |
| 5.2 | GN modifier inputs: `mod["Socket_2"]` → `mod.properties.inputs.Socket_2.value`; "Only Insert Available" keying on by default; native LoopTools; texture cache |
| 5.3 | Vulkan is the default on Windows (fall back to OpenGL if the viewport glitches); DLSS viewport denoise; asset-library extensions |

## Modeling: the essentials

Read `modeling.md` for the full method. These rules prevent the typical "AI-made model" look:

- **Blockout → approval → detail.** Write a spec (real dimensions, part list, primary/secondary/tertiary forms). Block out the primary forms only, with no bevels and a 1.8 m human or 1 m proxy for scale. Render 4 views, **show the user and wait for approval**. Then add secondary forms, then tertiary, then finish (normals, origins, names, validation).
- **Real-world size, metres, unit scale 1.0, Z-up.** Bake dimensions into mesh data, so `ob.scale == (1,1,1)`; unapplied scale silently breaks Bevel and Solidify. Put the origin at the base centre for props, a grid corner for modular pieces, and the hinge or axle for moving parts.
- **No fused primitives, no floating parts.** Connect parts with real topology, a boolean union, or a deliberate 2–5 mm embed. Place parts from contact surfaces (the parent's bbox), not from centres. Run `floating_parts()`.
- **Every hard edge gets a bevel.** Use one consistent width per asset. Stack: Bevel (angle 30°, 2–3 segments, Harden Normals) + Weighted Normal (Face Area, Keep Sharp), Smooth shading. For subdivision, prefer support loops over creases.
- **Booleans:**
  - Cutters must overshoot, with no coplanar faces, and both operands must be manifold.
  - Use Manifold (4.5+) for speed, Exact for messy input, never Float on coplanar geometry.
  - Check that the face count actually changed. Manifold silently does nothing on an open cutter.
  - Name cutters `CUT_*`, display them as WIRE, keep them hidden in render, in an `<Asset>_CUTTERS` collection.
- **Detail must read at view distance.** Make secondary forms about 3–10% of the part size, and keep about 70/20/10 rest-to-busy areas. Use real thicknesses: sheet metal 1–3 mm, plastic 2–4 mm, wood 18–25 mm.
- **Validate after every step** with `mesh_report`, and **look** with 4 views plus a wireframe. Fix the top 3 issues per pass, and stop auto-critique after about 3 passes.
- **Edit, don't regenerate.** Modify the existing objects and code with stable names. Store the spec in a text datablock (`SPEC_<Asset>`) so later turns can read the intent.
- **bmesh traps:**
  - `extrude_face_region` keeps the original faces; delete them or you get internal faces.
  - `delete(context='FACES_ONLY')` leaves wire edges.
  - `mesh.loopcut` returns CANCELLED without a viewport; use the bmesh recipe instead.
  - Quad Remesher runs async (external exe), so poll for its result in a later call. QRemeshify is synchronous.

## Top cross-domain gotchas

1. **Edit Mode data isn't synced.** `ob.data.vertices` edits made in Edit Mode are lost when leaving it. Use `bmesh.from_edit_mesh` + `update_edit_mesh`, or switch to Object Mode first.
2. **Stale references.** They raise `ReferenceError` or crash after undo, a mode switch, collection growth or file load. Store names, not objects, and re-fetch.
3. **Stale matrices and modifier results.** `matrix_world` and modifier results are stale until `view_layer.update()`; evaluated data comes only via `ob.evaluated_get(depsgraph)`.
4. **Name collisions.** A new datablock may be named `Foo.001`, so always use the returned object. This breaks UCX matching.
5. **Shared data.** `ob.copy()` shares mesh data; use `ob.data = ob.data.copy()` to make it independent.
6. **Color spaces.** Roughness, metallic, normal, AO, height and ORM maps must be **Non-Color**. UE and Substance normal maps are DirectX, so invert green in Blender.
7. **Cycles defaults to CPU** even with OptiX configured. Set the device in Preferences **and** `scene.cycles.device = 'GPU'`. On 6 GB VRAM:
   - Render via `-b`.
   - Lower Simplify → Texture Limit.
   - Use 5.2+ Texture Cache.
   - Prefer instances over realized copies.
8. **UE 5.4+ Interchange recomputes normals on static mesh import by default.** That destroys weighted and custom normals. Use a pipeline asset with Recompute Normals off.
9. **FBX:**
   - Add Leaf Bones is **on** by default; turn it off.
   - Use Apply Scalings = FBX Units Scale.
   - Bendy bones and constraints don't export; constraints only come through as baked keys.
   - "All Actions" can pull in actions from other rigs that share bone names, and skips broken actions without warning.
   - Skeletal meshes: unit scale 0.01 avoids the ×100 root-bone problem, but rescales bevel widths, merge distances and bake extrusion.
10. **Baking:**
    - Black bakes mean a material has no active, selected Image Texture node.
    - Triangulate the low poly before baking.
    - Bake in MikkTSpace to match UE.
11. **Materials barely transfer** through FBX or glTF. Plan to rebuild a master material and instances in UE.
12. **Headless operator failures.** Operators that need a viewport (`loopcut`, `knife_project`, `render.opengl`, `screen.screenshot`) fail or cancel in `-b`. Use bmesh or a real render instead.
13. **Never call bpy from threads.** It is not thread-safe. Use timers or the MCP's main-thread execution.

Each reference has its own gotcha table with sources and version numbers. Check it when something behaves strangely before assuming a new bug.

## When something breaks

- **Verify before blaming.** Isolate the stage: data, modifier, evaluation, export, or engine import. Reproduce it in a minimal scene, or headless with `--factory-startup`, to rule out add-ons and preferences.
- Search the relevant reference's gotcha table, then `search_api_docs` / `search_manual_docs`, then the release notes and projects.blender.org issues for the user's version.
- If you find a new confirmed gotcha, add it (with version and source) to the matching reference's gotcha table.

**Matching a reference?** When a photo, concept or blueprint is the target, also use the `reference-inspector` skill (dissect into variables, judge every round). This skill builds and renders; that one measures.
