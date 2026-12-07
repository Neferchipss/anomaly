# 05: Modeling Craft for an Agent Driving Blender (3.0 to 5.3; tested on 5.1.1)

> File map for cross-references in this doc: **01** = `python-api-versions.md`, **02** = `game-pipeline-ue5.md`, **03** = `lookdev-rendering.md`, **04** = `archviz.md` (Part A) + `addon-tooldev.md` (Part B), **05** = `modeling.md`; helper scripts (`mlib.py`, `compat.py`) live in `~/.claude/skills/blender/scripts/`. Research-time scratch paths (`scratch_py/...`) are historical; the tested scripts there are kept in `~/blender-skill-research/scratch_py/`.

**Contents:** 0. The 20 rules (read this if nothing else) · 1. Version map: modeling-relevant changes 3.0 to 5.3 · 2. Modeling workflows: when to use which · 3. Topology rules · 4. Organic vs hard surface vs modular environment · 5. Agent technique (code that works) · 6. Design craft · 7. Gotchas and known bugs (with versions) · 8. Add-ons and how far Python can drive them · 9. Research: LLM agents and bpy modeling (what works) · Sources

Scope: how Claude should **model well** through bpy in a live Blender (official Blender Lab MCP or blender-mcp). Covers workflows, topology, design craft, verified bmesh and modifier code, validation, add-ons, and gotchas.
Not repeated here, see the other files: export, UV, bake, LOD, collision, UE units (`02-game-pipeline.md` §1 to §5), and the general bpy API, context, MCP architecture and screenshots (`01-python-automation.md` §2, §4, §7). For retopo of AI or sculpt meshes, use the existing `game-retopo` skill.

Tags:
- **[verified 5.1]**: ran in `blender.exe -b --factory-startup` 5.1.1. Scripts are in (local research scripts, not included) (`mlib.py` holds the helpers, `m01` to `m11` are the tests, renders are in `out/`).
- **[DOC]**: official docs or release notes.
- **[COMMUNITY]**: tutorials, Polycount, forums.
- **[UNCERTAIN]**: not confirmed.

---

## 0. The 20 rules (read this if nothing else)

1. **Ask or decide the real-world size first. Model in metres at unit scale 1.0, Z-up, and put the origin at the base centre (props) or a grid corner (modular).** Assert the bounding box after every build step (`mlib.world_bbox`).
2. **Blockout, then approval, then detail.** Build the primary forms only (5 to 20 parts, no bevels), render 4 views, show the user, and wait for approval. Only then add secondary forms, then tertiary.
3. **Bake dimensions into mesh data, not into object scale.** Build with `bmesh.ops.scale` or explicit coordinates, so `ob.scale == (1,1,1)` always. Unapplied scale silently breaks Bevel and Solidify [verified 5.1, §7].
4. **Prefer modifiers to destructive operations.** Use Mirror, Boolean, Bevel, Solidify, Array, Screw, Weighted Normal and Subsurf. Apply them only for export or when a later step needs real geometry.
5. **Never ship "fused primitives".** Two primitives that just overlap are not a model. Either boolean-union them (Exact or Manifold), embed them deliberately (≥2 to 5 mm), or build the connection as real topology (extrude or bridge from the parent).
6. **No floating parts.** Every part must touch or embed into its parent. Check this with `mlib.floating_parts()` [verified 5.1].
7. **Every hard edge gets a bevel.** Use one asset-wide bevel width, plus a narrower one for small parts: Bevel modifier, Angle 30°, Harden Normals, Weighted Normal. Perfectly sharp CG edges are the number-one "toy/AI" tell.
8. **Silhouette first.** Judge the front, side and top orthographic silhouettes in flat-shaded renders before any surface detail.
9. **Use a primary/secondary/tertiary hierarchy with rest areas.** Roughly 70/20/10 calm-to-busy, and never spread detail evenly.
10. **Real thicknesses.** Sheet metal 1 to 3 mm, plastic shells 2 to 4 mm, wood boards 18 to 25 mm, glass 4 to 6 mm. There are no zero-thickness planes in a solid prop except decals and cards.
11. **Use quads where it deforms or subdivides.** Tris and n-gons are fine on flat, non-deforming, non-subdivided faces of game hard surface. Engines triangulate anyway.
12. **Normals: Smooth shading plus sharp edges or custom normals (4.1+).** Never leave a hard-surface prop flat-shaded or fully smooth without split normals.
13. **Validate after every step.** Check non-manifold, boundary, loose, zero-area, doubles, flipped winding, negative volume, unapplied scale, self-intersections and floating parts (`mlib.mesh_report`).
14. **Look at it.** After every meaningful step, render 4 views (front, right, top, persp) and also a wireframe overlay. Use the MCP screenshot tool in a live session (§5.5).
15. **Check the operator return value.** A headless `bpy.ops.mesh.loopcut()` returns `{'CANCELLED'}` with no exception [verified 5.1]. Prefer bmesh for geometry and use operators only where they're needed.
16. **Name everything:** `SM_<Asset>_<Part>`, `CUT_*` for boolean cutters (WIRE display, hidden in render), one collection per asset, and stable names so later edits target the same objects.
17. **Edit, don't regenerate.** Modify the existing objects and code. Regenerating from scratch drifts the design (LL3M, Planner–Actor–Critic findings, §9).
18. **Booleans:** cutters must overshoot (no coplanar faces), and both operands must be manifold. Use Manifold (4.5+) for speed and Exact for messy inputs. Check that the boolean actually changed the face count [verified 5.1].
19. **Detail must read at the intended view distance.** A recess that is 8 mm deep on a 60 cm crate barely shows [observed in m06 renders]. Scale secondary details to about 3 to 10% of the part size.
20. **Version-gate.** Boolean `'FAST'` (≤4.4) becomes `'FLOAT'` (5.0+), and `'MANIFOLD'` needs 4.5+. LoopTools operators are native in 5.2/5.3. The Smooth-by-Angle modifier exists in 4.1+. GN modifier input access changed in 5.2 (see 01 §1).

---

## 1. Version map: modeling-relevant changes 3.0 to 5.3

| Ver | Change | Source |
|---|---|---|
| 3.x | Exact boolean the default. Mesh attributes become the generic system. GN fields (3.0). | DOC |
| 4.0 | Bevel weight and crease moved to **attributes** `bevel_weight_edge`, `bevel_weight_vert`, `crease_edge`, `crease_vert` (old `edge.bevel_weight` and `edge.crease` were removed) [names verified 5.1]. | [4.0 notes](https://developer.blender.org/docs/release_notes/4.0/modeling/) |
| 4.1 | **Auto Smooth removed.** Use the "Smooth by Angle" modifier, and custom normals are always used. Rewrite `use_auto_smooth` code (see 02 §1.1). | [4.1](https://developer.blender.org/docs/release_notes/4.1/modeling/) |
| 4.2 | Modifiers can be **pinned last**. `object.shade_auto_smooth` adds a pinned Smooth by Angle. Normal Edit and WN moved to the Normals menu. Snap to Grid mode added. | [4.2](https://developer.blender.org/docs/release_notes/4.2/modeling/) |
| 4.3 | Bevel modifier can read **any custom attribute** as weight (`BevelModifier.edge_weight` = attribute name, default `bevel_weight_edge` [verified 5.1]). | [4.3](https://developer.blender.org/docs/release_notes/4.3/modeling/) |
| 4.4 | `mesh.select_by_pole_count(pole_count, type, extend, exclude_nonmanifold)` [verified 5.1]. Join Triangles gains `topology_influence` for grid-like quads. Dissolve behaviour changes. | [4.4](https://developer.blender.org/docs/release_notes/4.4/modeling/) |
| 4.5 LTS | **Manifold boolean solver** (Manifold library: fast and robust, but needs manifold inputs, with a plane cutter as the exception). "Free" custom-normal storage. Dissolve Edges gets an angle threshold. **Grid Fill can re-grid existing geometry.** | [4.5](https://developer.blender.org/docs/release_notes/4.5/modeling/) |
| 5.0 | Boolean "Fast" renamed **"Float"** (also in the Python enum `'FLOAT'`). New **GN-based modifiers** in the Essentials library: Array (line, circle, curve, randomize), Scatter on Surface, Instance on Elements, Randomize Instances, Curve to Tube, Geometry Input. Merge by Distance now picks a deterministic centre vertex and gains a **Centroid** option (on by default; `remove_doubles(use_centroid=True)`). **Bevel and Symmetrize honour Auto Merge.** | [5.0](https://developer.blender.org/docs/release_notes/5.0/modeling/) |
| 5.1 | Apply Transform **flips normals for negative scale** (on by default). Exact boolean is over 35% faster with many attributes. Snapping to face centres. N-gon triangulation is about 5× faster. New loop/ring select delimiters. | [5.1](https://developer.blender.org/docs/release_notes/5.1/modeling/) |
| 5.2 LTS | LoopTools **Circle, Space and Flatten built in**: `mesh.circularize`, `mesh.space_edge_loops_evenly`, `mesh.flatten`. Selection works through back-face-culled faces. GN **Mesh Bevel node**, Merge Points, Cluster by Distance. GN modifier Python access changed. | [5.2 modeling](https://developer.blender.org/docs/release_notes/5.2/modeling/), [5.2 GN](https://developer.blender.org/docs/release_notes/5.2/geometry_nodes/) |
| 5.3 | **Rest of LoopTools built in**: `mesh.relax_edge_loops`, `mesh.curve_edge_loops_between_selected`, `mesh.fit_edge_loops_to_annotation` (Gstretch). **Quad-Sphere primitive** `mesh.primitive_quad_sphere_add(segments=4, method='EVEN_AREA', radius=1)`. The Edit-Mode Transform panel shows and edits selection **dimensions**. Origin snapping. | [5.3 modeling](https://developer.blender.org/docs/release_notes/5.3/modeling/), [5.3 API mesh ops](https://docs.blender.org/api/5.3/bpy.ops.mesh.html) |

Native LoopTools signatures, taken from the 5.3 API docs [DOC, not run]:
- `mesh.circularize(factor=1.0, fit_method='LEAST_SQUARE'|'CONTRACT', angle=0, use_custom_radius=False, custom_radius=1.0, regular=True, flatten=1.0, lock=(F,F,F))`
- `mesh.flatten(factor=1.0, method='BEST_FIT'|'NORMAL'|'VIEW', lock=…)`
- `mesh.space_edge_loops_evenly(factor=1.0, interpolation='CUBIC'|'LINEAR', lock=…)`
- `mesh.relax_edge_loops(iterations=1, even_spacing=True, interpolation='CUBIC')`
- `mesh.curve_edge_loops_between_selected(factor, clamp_elevation='NONE', extend_loop, regular, lock)`
- `mesh.fit_edge_loops_to_annotation(factor, delete_strokes, method='SPREAD', lock)`

Gate on availability with `hasattr(bpy.ops.mesh, "circularize")`, which is False on 5.1 [verified]. On ≤5.1, use the LoopTools extension (`bpy.ops.mesh.looptools_circle/relax/space/flatten/curve/bridge/loft/gstretch`, [UNCERTAIN exact names, check with `dir(bpy.ops.mesh)`]) or the bmesh "to circle" projection in §5.1 R6.

---

## 2. Modeling workflows: when to use which

| Workflow | Use for | Agent suitability | Key ops |
|---|---|---|---|
| **Box modeling** (start from a cube, extrude, inset, loop-cut) | Props, furniture, vehicles, blockouts, low-poly | ★★★ The best fit for code: deterministic and topology stays clean | `extrude_face_region`, `inset_region/individual`, `subdivide_edgering`, `bevel` |
| **Poly/edge extrude** (start from a vert, edge or profile and extend) | Pipes, trims, frames, mouldings, retopo strips | ★★★ Profiles are just coordinate lists | `bmesh.ops.extrude_edge_only`, `spin`, `bridge_loops`, Screw modifier |
| **Subdivision surface** (cage + support loops) | Smooth high-poly for baking, organic-ish manufactured goods (mice, controllers, cars) | ★★ Needs careful loop control. Use the bevel-modifier support-loop trick | `SUBSURF` + holding loops (§2.1) |
| **Non-destructive hard surface** (boolean + bevel + WN stack) | Mid-poly game props, weapons, sci-fi panels | ★★★ The ideal agent workflow: parametric, editable, robust | §2.2 |
| **Boolean + cleanup** (apply, then dissolve, then triangulate or regrid) | Final game mesh from a boolean stack | ★★ Clean up with `dissolve_limit`, `remove_doubles`, `fill_grid` | §2.3 |
| **Kitbashing** (library parts, instanced) | Greebles, sci-fi, modular dressing | ★★ Needs a library. GN instancing on points | §2.4 |
| **Curve-based** (Bezier + bevel depth/profile, Curve modifier, Curve to Tube 5.0) | Cables, handles, rails, pipes, trims along paths | ★★★ Precise and cheap | §2.5 |
| **Geometry Nodes procedural** | Arrays of bolts, fences, stairs, buildings, scatter, parametric families | ★★★ For repetition and variants | §2.6 |
| **Sculpt then retopo** | Creatures, faces, cloth, rocks | ★ The agent can't sculpt meaningfully. Use generated or imported sculpt plus Quad Remesher/QRemeshify and the `game-retopo` skill | §6 |
| **From reference/blueprint** | Real objects (cars, guns, buildings) | ★★★ if numbers are given. Use reference images as empties | §2.7 |

### 2.1 Subdivision surface modeling
- Catmull-Clark rounds everything. Edges stay crisp only when **holding (support) loops** sit close to them, or with creases. Measured on a 1 m cube at Subsurf L3, as the gap between cage corner and surface, plus volume ratio [verified 5.1, m09]:

| Method | Corner gap | Edge gap | Volume | Faces | Shading |
|---|---|---|---|---|---|
| Plain subsurf | 433 mm | 276 mm | 0.32 | 384 | blob |
| Crease 1.0 on all edges | 0 | 0 | 1.00 | 384 | **visible pinching/warping across faces** (render m09) |
| Crease 0.8 | 54 mm | 30 mm | 0.97 | 384 | artifacts |
| Bevel mod 20 mm ×1 seg → Subsurf | 75 mm | 43 mm | 0.95 | 1536 | soft, clean |
| Bevel mod 20 mm ×2 seg → Subsurf | 17.5 mm | 10.4 mm | 0.99 | 3456 | clean |
| **Holding loops** (bevel 20 mm, 2 seg, **profile 1.0**) → Subsurf | **8.7 mm** | **4.7 mm** | 1.00 | 3456 | clean, tight |

- Rules [COMMUNITY: Polycount wiki [Subdivision Surface Modeling](http://wiki.polycount.com/wiki/Subdivision_Surface_Modeling), FrankPolygon [sketchbook](https://polycount.com/discussion/221392/sketchbook-frank-polygon)]:
  - Support-loop distance controls edge tightness. Use **consistent** distances across the model so highlights match.
  - Keep loops parallel to the edge they hold. For cylinders, the existing wall segments act as support, and perpendicular loops near a curve cause smoothing artifacts (FrankPolygon).
  - **Match segment counts** where a cylinder meets a flat or curved face: the boolean hole's vertex count should line up with the surrounding grid (multiples of 4 or 8). The R6 recipe shows a hole whose roundness is limited by the 8 border verts available.
  - Put poles (3- and 5-valence) on **flat areas**, away from curvature and deformation (Polycount Topology).
  - **N-gons and triangles under subsurf** create pinches and dimples on curved areas. They're fine on perfectly flat areas surrounded by holding loops.
  - Adding density to "fix" smoothing usually makes things worse and costs editability (FrankPolygon).
  - **Creases** are Blender-only (they don't survive export to bakers or other DCCs: Polycount), and weights near 1.0 shade badly. Prefer geometry loops.
- For agents, the **Bevel modifier before Subsurf** (`limit_method='ANGLE'`, segments 2, `profile=1.0`, or a weight-limited bevel) gives holding loops non-destructively and keeps the cage editable. FrankPolygon recommends exactly this kind of modifier-based support loop [COMMUNITY]. Set `harden_normals=False` here because subsurf recomputes normals.

### 2.2 Non-destructive hard-surface stack (game mid-poly) [verified 5.1, m02/m03]
Order: **Mirror → Booleans → Bevel → (Triangulate) → Weighted Normal → Smooth by Angle (pinned last)**. Mirror can also go after the booleans when cutters are symmetric (it then halves the boolean cost). Cut first, bevel after, normals last.
```python
import bpy, math
def hs_stack(ob, cutters=(), width=0.003, segs=2, angle=30, solver=None):
    V = bpy.app.version
    solver = solver or ('MANIFOLD' if V >= (4,5,0) else 'EXACT')   # 'FLOAT' on 5.0+, 'FAST' on <=4.4
    for c in cutters:
        c.display_type = 'WIRE'; c.hide_render = True
        b = ob.modifiers.new(f"Bool_{c.name}", 'BOOLEAN'); b.operation = 'DIFFERENCE'; b.object = c; b.solver = solver
    bv = ob.modifiers.new("Bevel", 'BEVEL')
    bv.limit_method = 'ANGLE'; bv.angle_limit = math.radians(angle)
    bv.width = width; bv.segments = segs; bv.profile = 0.5
    bv.use_clamp_overlap = True; bv.harden_normals = True; bv.miter_outer = 'MITER_ARC'
    wn = ob.modifiers.new("WeightedNormal", 'WEIGHTED_NORMAL')
    wn.mode = 'FACE_AREA'; wn.weight = 50; wn.thresh = 0.01; wn.keep_sharp = True
    for p in ob.data.polygons: p.use_smooth = True            # harden/WN need smooth faces to matter
    if V >= (4,1,0):
        with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob], selected_editable_objects=[ob]):
            bpy.ops.object.shade_auto_smooth(angle=math.radians(angle))   # adds pinned "Smooth by Angle" [verified 5.1, works in -b]
    return ob
```
- Verified facts (5.1):
  - The pinned Smooth by Angle sits after WN and **does not destroy WN custom normals**: the deviation on big faces was the same with and without it.
  - Bevel **Harden Normals** alone made big-face normals exactly flat (0.0° deviation). WN at weight 50 left 0.59°. Smooth plus bevel with no normal fix left **10.6°**, which is the classic gradient shading on big faces.
  - `BevelModifier` properties: `width, width_pct, segments, affect, limit_method, edge_weight, vertex_weight, angle_limit, vertex_group, use_clamp_overlap, offset_type, profile_type, profile, material, loop_slide, mark_seam, mark_sharp, harden_normals, face_strength_mode, miter_outer, miter_inner, spread, custom_profile, vmesh_method`.
- Use **Bevel limit Weight** when angle-limit catches the wrong edges: write the `bevel_weight_edge` attribute (§5.1 E). Since 4.3, `bv.edge_weight` can name any float edge attribute, for example a per-part "bevel_small".
- Width guidance [COMMUNITY]:
  - Hero mid-poly: 1 to 3 mm for small parts (pistol), 3 to 10 mm for crates and furniture, 1 to 3 cm for architecture.
  - Keep one or two widths per asset.
  - Segments: 1 (chamfer) is enough for background props with WN, 2 to 3 for hero props, more only for the high-poly bake source.
  - The bevel must be wider than a texel, or the normal-map bake loses it [COMMUNITY].

### 2.3 Booleans: solvers and cleanup [verified 5.1, m03/m04]
| Case | FLOAT (≤4.4 "FAST") | EXACT | MANIFOLD (4.5+) |
|---|---|---|---|
| Cutter face **coplanar** with target face | **non-manifold result (4 bad edges)** | clean | clean |
| Cutter overshoots (no coplanar) | clean | clean | clean |
| **Open (non-manifold) cutter** | cuts | cuts | **does nothing**: console warning `Cannot execute, non-manifold inputs`, mesh unchanged |
| Plane cutter (bigger than target) | non-manifold junk | **cuts away one side** (like bisect) | **cuts away one side** |
| Collection operand (`operand_type='COLLECTION'`) | — | — | works |
| Speed, 65k tri sphere minus 16k tri sphere (eval) | 45 ms | 235 ms | 65 ms |

- Detect silent failure by comparing the polygon count with the modifier on and off:
  ```python
  def boolean_did_something(ob, mod):
      dg = bpy.context.evaluated_depsgraph_get()
      mod.show_viewport = True;  dg.update(); a = len(ob.evaluated_get(dg).data.polygons)
      mod.show_viewport = False; dg.update(); b = len(ob.evaluated_get(dg).data.polygons)
      mod.show_viewport = True;  dg.update(); return a != b
  ```
  `Modifier.execution_time` stayed 0 in `-b`, so it's useless headless.
- Options:
  - `use_self` (Exact: self-intersecting operand).
  - `use_hole_tolerant` (Exact: open meshes, slower; big slowdowns reported on large non-manifold meshes, see [devtalk](https://devtalk.blender.org/t/boolean-improvements/6200)).
  - `double_threshold` (Float), `material_mode` ('INDEX'/'TRANSFER').
- Edit-mode alternative: `bpy.ops.mesh.intersect_boolean(operation=..., solver='EXACT')` works headless with the cutter geometry selected inside the same mesh [verified 5.1].
- **Cleanup after applying** (for the final game mesh):
  1. `bmesh.ops.dissolve_limit(angle_limit=radians(1–5))` removes coplanar fragments (a 6×6 grid became 1 face [verified]).
  2. `remove_doubles(dist=1e-5)`.
  3. Delete loose geometry.
  4. For long thin triangles across flat caps, triangulate deliberately or rebuild the fan as quads around the hole (4.5+ `fill_grid` can re-grid).
  5. Mark sharp by angle.
  6. Check with `mesh_report`.
  Boolean results are full of n-gons and thin triangles. That's acceptable on flat non-deforming faces for real-time, but they will **pinch under subsurf** and can show **shading artifacts** without WN or harden normals.
- **Cutter hygiene:**
  - Name cutters `CUT_*` and put them in a "CUTTERS" collection (`hide_render=True`, `display_type='WIRE'`), optionally parented to the target so they move with it.
  - Overshoot by at least 1 mm through the surface.
  - Cutters must be closed for Manifold.
  - Avoid razor-thin leftover walls (<0.5 mm), which break bevels.

### 2.4 Kitbashing
- Build a small library of parts (bolts, vents, hinges, grilles, pipes) as named objects in a `KIT_` collection, or as GN node groups.
- Place them by **raycast onto the target surface** with `BVHTree.ray_cast` or `Object.ray_cast`, aligned to the surface normal and embedded 0.5 to 2 mm.
- Instance with linked duplicates (`ob.copy()` shares mesh data), or with GN Instance on Points or the 5.0 **Instance on Elements / Scatter on Surface** modifiers.
- Keep kit pieces at real scale and with consistent bevels.

### 2.5 Curve-based modeling [verified 5.1, m06 handle]
```python
cu = bpy.data.curves.new("Handle", 'CURVE'); cu.dimensions = '3D'
cu.bevel_depth = 0.010; cu.bevel_resolution = 3; cu.resolution_u = 6; cu.use_fill_caps = True
sp = cu.splines.new('BEZIER'); sp.bezier_points.add(len(pts) - 1)
for bp, p in zip(sp.bezier_points, pts):
    bp.co = p; bp.handle_left_type = bp.handle_right_type = 'AUTO'
ob = bpy.data.objects.new("SM_X_Handle", cu); col.objects.link(ob)
```
- Custom cross-sections: `cu.bevel_mode = 'OBJECT'` with `cu.bevel_object`, or `'PROFILE'`.
- Convert with `bpy.ops.object.convert(target='MESH')` [verified headless], or keep it live.
- 5.0's **Curve to Tube** GN modifier adds round caps and UVs.
- 5.3 adds a Miter Scale input to Curve to Mesh for consistent radius at corners [DOC].
- **Gotcha [verified 5.1]:** an evaluated *curve* object's `bound_box` returns a bogus −1..1 box in background mode. Measure `to_mesh()` vertices instead (`mlib.world_bbox` does this).

### 2.6 Geometry Nodes procedural modeling [verified 5.1, m06 bolt row]
- Build node groups with `ng.interface.new_socket(name, in_out='INPUT'|'OUTPUT', socket_type='NodeSocketGeometry'|...)`, `ng.nodes.new('GeometryNodeMeshLine')`, `ng.links.new(...)`.
- Set modifier inputs version-safely: on ≤5.1, `mod[identifier] = value`. On 5.2+, use the new properties API (see 01 §1 and §7 #25). Identifiers come from `ng.interface.items_tree`.
- **Essentials GN modifiers (Array etc., 5.0+)**: `bpy.ops.object.modifier_add_node_group(asset_library_type='ESSENTIALS', relative_asset_identifier="nodes/geometry_nodes_essentials.blend/NodeTree/Array")` returns **CANCELLED in `-b` ("Asset loading is unfinished")** [verified 5.1]. A portable approach that works [verified]:
  ```python
  path = os.path.join(bpy.utils.system_resource('DATAFILES'), "assets", "nodes", "geometry_nodes_essentials.blend")
  with bpy.data.libraries.load(path, link=False) as (src, dst): dst.node_groups = ["Array"]
  m = ob.modifiers.new("Array", 'NODES'); m.node_group = bpy.data.node_groups["Array"]
  ```
  The 5.1 essentials file contains: Array, Scatter on Surface, Instance on Elements, Randomize Transforms, Curve to Tube, Geometry Input, Smooth by Angle, Smooth Geometry, Displace Geometry, and selection helpers.
  The Array inputs include Shape, Count, Distance, Offset Method, Rotation, Radius, Curve Object, Realize Instances, Randomize*, Merge, Merge Distance [verified].
- Procedural is right for: bolt rows, rivets, fence posts, stairs (count from height/riser), shelves, cables, and modular building facades. Expose **parameters with real units** (riser 0.17 m, etc.).
- The GN Mesh Bevel node exists only in **5.2+**, not in 5.1 [verified absent].

### 2.7 Modeling from reference and blueprints, with correct scale
- Reference images as empties:
  ```python
  img = bpy.data.images.load(path)
  e = bpy.data.objects.new("REF_Side", None); e.empty_display_type = 'IMAGE'; e.data = img
  e.empty_display_size = real_length_m   # image width maps to this size
  e.rotation_euler = (radians(90), 0, 0)   # side view in XZ
  ```
  Set `e.empty_image_side = 'FRONT'`, `e.show_in_front=False`, `e.color[3]=0.5`, and `e.use_empty_image_alpha = True` for transparency [UNCERTAIN exact property names across versions; `empty_image_depth`, `empty_image_side` exist since 2.8].
- **Scale from a known dimension:** measure the wheelbase, door height or barrel length in pixels, then compute metres per pixel. Never eyeball.
- The agent can't see reference images inside Blender unless it renders them. Instead, extract **key numbers**: overall L×W×H, the major part ratios, and the positions of 5 to 10 landmarks. Write them as a dict at the top of the build script, and assert them against the bbox after each step.
- Real-world dimension cheat sheet [COMMUNITY/common standards; game metrics often exaggerate doors and corridors]:

| Object | Typical size |
|---|---|
| Adult human | 1.70–1.80 m; eye height 1.6 m; UE5 mannequin ≈180 cm, capsule r 42 cm, half-height 96 cm [UNCERTAIN] |
| Door (real / game) | 0.8–0.9 × 2.0–2.1 m / 1.2–1.5 × 2.2–2.5 m |
| Ceiling | 2.4–2.7 m residential, 3–4 m commercial |
| Stairs | riser 0.15–0.19 m, tread 0.25–0.30 m, handrail 0.9–1.0 m |
| Table / desk / counter | 0.72–0.76 m / 0.73 m / 0.90 m high |
| Chair | seat 0.43–0.46 m, back top 0.8–0.9 m |
| Window sill | 0.8–1.0 m |
| Light switch / door handle | 1.1–1.2 m / 0.9–1.05 m |
| EU pallet | 1.2 × 0.8 × 0.144 m |
| 55-gal oil drum | Ø 0.572 × 0.88 m |
| ISO container (20 ft) | 6.06 × 2.44 × 2.59 m |
| Car (mid-size) | 4.5–4.9 × 1.8–1.9 × 1.4–1.5 m, wheel Ø 0.62–0.70 m |
| Assault rifle / pistol | 0.85–1.0 m / 0.18–0.22 m long |
| Longsword | 1.0–1.2 m; grip 0.2–0.25 m |
| Mug / wine bottle / can | Ø 8 × 9.5 cm / 30 cm / Ø 6.6 × 12.2 cm |
| Sheet metal / plywood / brick | 1–3 mm / 18 mm / 215 × 102.5 × 65 mm |

---

## 3. Topology rules

- **Quads** where the mesh deforms, subdivides, or needs edge loops for selection and UVs. **Triangles** are fine in the final game mesh (engines render tris), but "every edge should be there for a reason" and the mesh should support silhouette, deformation, shading and UV seams (Polycount [Topology](http://wiki.polycount.com/wiki/Topology)).
- **N-gons** are fine on flat, non-deforming, non-subdivided faces during modeling. Triangulate before bake and export (see 02 §1.3). The FBX tangent-space export fails on n-gons [COMMUNITY].
- **Poles:**
  - E-pole (5 edges) and N-pole (3 edges) are unavoidable when redirecting flow.
  - Place them on flat areas, away from deformation and curvature. Under subsurf they create dimples and bumps (Polycount).
  - Count them with `mlib.mesh_report` (`poles_3`, `poles_5plus`) or `bpy.ops.mesh.select_by_pole_count(pole_count=4, type='NOT_EQUAL')` (4.4+).
  - Six-plus poles are almost always a mistake.
- **Edge flow:** loops follow the form (around eyes, mouth, joints, the cross-section of cylinders) and the direction of the curvature. Hard-surface loops should run parallel to hard edges.
- **Deformation loops** (characters):
  - 3 loops at elbows and knees (2 at minimum for low-poly).
  - A wedge or extra loop on the inside of a bend to preserve volume.
  - Shoulders and hips need the most care (Polycount BodyTopology/Limb Topology).
  - Topology matters most at the crotch/hips, shoulders/armpits, mouth corners, knees, elbows and fingers (Polycount).
- **Density distribution:**
  - More polygons where curvature or silhouette needs them, fewer on flat areas (Polycount "Polygon Density", "Silhouette").
  - Cylinders: choose segment counts by screen size (props 8 to 16, hero 24 to 32, background 6 to 8), and **use multiples of 4 or 8** so loops connect symmetrically to box geometry.
  - The R6 hole recipe has 8 border verts and gives a visibly octagonal hole. For a rounder hole, start the region with 16 border verts.
- **Diagnosing shading artifacts:**
  1. Gradient smears across big flat faces mean a smooth face with no split or custom normals. Fix with bevel + harden normals or WN (measured 10.6° down to 0°).
  2. Black or inverted faces mean flipped normals. Check `flipped_winding_edges` and negative volume, then `recalc_face_normals`.
  3. Pinching at a vertex under subsurf means an n-gon, a triangle, or a pole on a curved area.
  4. Wavy or streaky highlights on cylinders mean uneven segment spacing or non-planar quads. Relax with `mesh.relax_edge_loops` (5.3) or LoopTools.
  5. Faceting on curved surfaces at low poly means smooth-by-angle is too low (raise it) or the segments are too few.
  6. Shading seams at mirror lines mean the seam verts weren't merged (§7) or custom normals weren't mirrored.
  7. Stripes across a booleaned face mean long thin triangles plus smooth shading. Use WN, or re-grid the face.
- **Normals in 4.1+:**
  - Faces must be `use_smooth=True`.
  - Sharpness comes from the `sharp_edge` attribute: `bpy.ops.object.shade_smooth_by_angle(angle=…)` (destructive) or `bpy.ops.mesh.set_sharpness_by_angle` in edit mode, both [verified headless].
  - The non-destructive option is the Smooth by Angle modifier (`shade_auto_smooth`).
  - Custom normals come from Bevel harden, WN, Normal Edit or data transfer.
  - Python reads normals through `mesh.corner_normals`, `mesh.normals_domain`, `polygon.normal` [verified 5.1].
  - See 02 §1.1 for the removed `use_auto_smooth`.

---

## 4. Organic vs hard surface vs modular environment

| | Organic | Hard surface | Modular environment |
|---|---|---|---|
| Base | Sculpt or subd cage; quads, even density | Box + booleans + bevel stack; tris/n-gons OK on flats | Box modeling on a **grid**; low-poly + trims |
| Edges | Soft; no sharps | Bevelled (consistent widths), harden normals or WN | Bevel or chamfer only where the camera sees it; trim-sheet bevels baked in the texture |
| Topology priority | Deformation loops, poles on flats | Shading on flats, silhouette | Snapping, tiling, vertex economy |
| Agent approach | Imported or generated mesh, then retopo (QRemeshify/QR) | Native bpy, best results | Native bpy + GN |

**Modular kit rules** [COMMUNITY: [strayspark modular kit](https://www.strayspark.studio/blog/modular-kit-workflow-greybox-to-final-ue5), [UE forum](https://forums.unrealengine.com/t/first-time-modular-environment-help/1268900), Polycount [Modular environments](http://wiki.polycount.com/wiki/Modular_environments)]:
- **Choose one grid first.**
  - UE's default snap is 10 cm, and kits are commonly built on a **100 cm** grid (walls 100/200/400 cm, height 300 or 400 cm).
  - The power-of-two variant (128/256/512 cm, or 25/50 cm sub-grids) is legacy but still fine. UE has a "Use Power of Two Snap Size" setting.
  - Every piece's footprint must be an exact multiple of the grid.
- **Pivot:** the same convention on every piece, usually a **bottom corner of the footprint on the floor plane**. Set it with `ob.data.transform(Matrix.Translation(-corner)); ob.location = …`. Wall thickness should sit to one side of the grid line, or centred, but consistently.
- Blender grid snapping for scripted kits: just compute coordinates as integer multiples of the module. For interactive work, 4.2+ "Snap to Grid" mode is available.
- **Seams:** the ends of tiling pieces must have identical edge profiles, so verts match across the joint. Check by duplicating a piece at +module offset and running `remove_doubles` on the joined copy: the number of merged verts should equal the profile vertex count.
- **Trim sheets:** model bevels, mouldings and panel lines as geometry strips whose UVs map onto horizontal bands of a shared texture (the UV side is in 02 §2). Model edge chamfers at a **fixed width that matches the trim band**, for example 2 or 4 cm.
- Power-of-two thinking applies to **texel density** and trim heights, not necessarily to metric dimensions.
- Include variation pieces (corner in/out, T, end-cap, doorway, window) with the same profile.

---

## 5. Agent technique (code that works)

### 5.1 bmesh recipe book [all verified 5.1, `m01_bmesh_recipes.py`; every result passed `mesh_report` with no problems]
```python
import bpy, bmesh, math
from mathutils import Vector, Matrix
# R1 extrude + inset + recess (box modelling)
bm = bmesh.new(); bmesh.ops.create_cube(bm, size=1.0)
top = [f for f in bm.faces if f.normal.z > 0.9]
ret = bmesh.ops.extrude_face_region(bm, geom=top)
bmesh.ops.delete(bm, geom=top, context='FACES_ONLY')        # !! bmesh keeps the original faces -> internal faces otherwise
bmesh.ops.translate(bm, vec=(0, 0, 0.5), verts=[g for g in ret["geom"] if isinstance(g, bmesh.types.BMVert)])
cap = [f for f in bm.faces if f.normal.z > 0.9]
bmesh.ops.inset_region(bm, faces=cap, thickness=0.1, depth=0.0, use_even_offset=True)
bmesh.ops.translate(bm, vec=(0, 0, -0.05), verts=list({v for f in cap for v in f.verts}))   # `cap` is now the inner face
# inset_individual(bm, faces=..., thickness=, depth=-0.008) = per-face recessed panels (used in m06)
# GOTCHA [observed live 5.1, eval run]: inset with depth makes SLOPED walls (slope = atan(depth/thickness)).
# When that slope is under the Bevel modifier's angle limit (30 deg), the recess edges never get bevelled and the panel barely reads.
# Fix: do two insets, first a flat border (depth=0), then a steep recess (thickness small, depth large), or extrude the inner face straight down.

# R2 bevel edges
bmesh.ops.bevel(bm, geom=list(bm.edges), offset=0.05, offset_type='OFFSET', segments=3, profile=0.5,
                affect='EDGES', clamp_overlap=True, miter_outer='ARC', harden_normals=False)

# R3 bridge two loops (+cap ends)
bmesh.ops.create_circle(bm, cap_ends=False, segments=16, radius=0.5)
bmesh.ops.create_circle(bm, cap_ends=False, segments=16, radius=0.3, matrix=Matrix.Translation((0, 0, 1)))
bmesh.ops.bridge_loops(bm, edges=list(bm.edges), use_pairs=False, use_cyclic=False)
bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)   # n-gon caps
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

# R4 lathe / spin a profile (vase) - axis points create triangle fans; weld the seam
vs = [bm.verts.new((x, 0, z)) for x, z in profile]; [bm.edges.new(p) for p in zip(vs, vs[1:])]
bmesh.ops.spin(bm, geom=vs + list(bm.edges), cent=(0,0,0), axis=(0,0,1), angle=math.radians(360),
               steps=24, use_merge=True, use_duplicate=False)
bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
# (to avoid pole fans: end the profile at a small radius and cap with an inset/grid instead of x=0)

# R5 loop cut without a viewport (bpy.ops.mesh.loopcut is CANCELLED headless)
ring = [e for e in bm.edges if abs((e.verts[0].co - e.verts[1].co).normalized().z) > 0.99]
bmesh.ops.subdivide_edgering(bm, edges=ring, cuts=2, interp_mode='LINEAR', smooth=0.0, profile_shape='SMOOTH')

# R6 round hole in all-quad topology ("to circle" for any version)
bmesh.ops.create_grid(bm, x_segments=4, y_segments=4, size=1.0)
centre = [f for f in bm.faces if f.calc_center_median().length < 0.6]
bmesh.ops.inset_region(bm, faces=centre, thickness=0.15, use_even_offset=True)
border = {v for f in centre for v in f.verts if any(lf not in centre for lf in v.link_faces)}
for v in border:
    d = Vector((v.co.x, v.co.y, 0)); v.co.xy = (d.normalized() * 0.4).xy     # project ring to radius 0.4
bmesh.ops.delete(bm, geom=centre, context='FACES')     # 'FACES' also kills leftover inner edges; 'FACES_ONLY' leaves 4 wire edges
ext = bmesh.ops.extrude_face_region(bm, geom=list(bm.faces))           # give the open sheet thickness
bmesh.ops.translate(bm, vec=(0, 0, -0.1), verts=[g for g in ext["geom"] if isinstance(g, bmesh.types.BMVert)])
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)      # result: 64 quads, 0 ngons, manifold
# (on 5.2+ the native alternative is: select ring in edit mode -> bpy.ops.mesh.circularize())

# R7 bisect + symmetrize (make an off-centre mesh symmetric)
bmesh.ops.bisect_plane(bm, geom=bm.verts[:]+bm.edges[:]+bm.faces[:], plane_co=(0,0,0), plane_no=(1,0,0), clear_inner=True)
bmesh.ops.symmetrize(bm, input=bm.verts[:]+bm.edges[:]+bm.faces[:], direction='X', dist=1e-4)   # can leave n-gons at the cut

# R8 limited dissolve (boolean cleanup)
bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(5), verts=bm.verts, edges=bm.edges, delimit=set())
# scale/position without touching object transforms (keeps scale = 1):
bmesh.ops.scale(bm, vec=(0.6, 0.4, 0.3), verts=bm.verts); bmesh.ops.translate(bm, vec=(0, 0, 0.15), verts=bm.verts)
```
Write back with `me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free(); ob = bpy.data.objects.new(name, me); collection.objects.link(ob)`. In edit mode, use `bmesh.from_edit_mesh(me)` and then `bmesh.update_edit_mesh(me)` (01 §7 #2).

**Edit-mode operators in `-b` with no 3D View [verified 5.1, m05].**
- Return FINISHED:
  - `extrude_region_move` (with `TRANSFORM_OT_translate={"value":…}`), `extrude_region_shrink_fatten`, `inset`, `bevel`, `subdivide`, `spin(center=, axis=)`, `bridge_edge_loops`, `remove_doubles`, `normals_make_consistent`, `dissolve_limited`, `symmetrize`, `bisect(plane_co, plane_no)`, `intersect_boolean`, `select_non_manifold`, `select_face_by_sides`, `poke`, `tris_convert_to_quads`, `solidify`, `set_sharpness_by_angle`, `mark_sharp`, `fill_grid` (the name isn't grid_fill), `offset_edge_loops_slide`, `edge_split`, `vertices_smooth`.
  - Object mode: `transform_apply`, `modifier_apply`, `convert`, `origin_set`, `shade_smooth_by_angle`, `shade_auto_smooth`, `join`, `voxel_remesh`, `quadriflow_remesh`.
- **Silently CANCELLED:** `loopcut`, `loopcut_slide`.
- **Raise a poll error:** `knife_project` ("Expected a view3d region"), `rip_move`.
- In a live GUI session these work under `temp_override(window=, area=VIEW_3D, region=WINDOW)` (01 §2).
- **Never call `temp_override(...).__enter__()` without exiting it.** Doing so crashed Blender at quit with `EXCEPTION_ACCESS_VIOLATION` [verified 5.1]. Always use `with`.

### 5.2 Modifier stacks instead of baked operations, and real topology instead of fused primitives
- Keep everything parametric until the end:
  - Mirror (`use_clip`, `use_mirror_merge`, `merge_threshold`, `use_bisect_axis`).
  - Array (`use_relative_offset`, `use_merge_vertices`, or a GN Array).
  - Solidify (`offset=-1` thickens inward and keeps the outer surface at its measured size; `use_even_offset`).
  - Screw (lathe from a profile edge chain: `axis`, `steps`, `use_merge_vertices`, `use_normal_calculate`).
  - Bevel, Boolean, WN, Subsurf.
  Apply only for export, or when a later operation needs the geometry (e.g., an inset on a solidified face).
- Apply with `with bpy.context.temp_override(object=ob): bpy.ops.object.modifier_apply(modifier=name)` [verified headless]. For a full evaluated copy without operators: `me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))`.
- **Join parts properly.** Some parts must be one piece: a handle growing out of a body, a barrel into a receiver, legs into a seat that will be one mesh. Do one of:
  1. Extrude the child from the parent's faces (R1).
  2. Bridge loops between them (R3).
  3. Boolean UNION with Exact or Manifold. Verified: union of an overlapping cube and sphere gave 1 island and 0 problems with all three solvers.
  4. Keep them as separate objects **embedded 2 to 5 mm** so no gap shows. That's fine for game props, since separate mesh islands are normal and cheaper than unions.
- **Not acceptable:** joining overlapping primitives into one mesh. Verified: the cube + sphere join gave 2 islands, **32 self-intersecting face pairs**, and `mesh_report` "problems" stayed empty. Only the intersection check catches it (`mlib.self_intersections`). Joined interpenetrating shells ruin bakes, AO, booleans and voxel remesh.

### 5.3 Proportion, silhouette, real-world dimensions
- Put a **spec dict** at the top of every build script (`H=0.30, W=0.60, ...`). Derive all positions from it. Print the bbox, and assert it within a tolerance (for example 2%).
- Check proportions numerically:
  - Ratios of key parts (head to body 1:7.5 for realistic humans, 1:3 to 1:5 stylized; tabletop thickness about 1/25 of its depth; leg thickness about 1/15 to 1/20 of height for furniture).
  - Silhouette area from the front and side orthographic renders.
- Silhouette test: Workbench with `color_type='SINGLE'`, a black object on a white background, front, side and top. If the object can't be recognised from the black silhouette, the primary forms are wrong.
- Include a **scale reference** in reviews: a 1.8 m human proxy (capsule or box) or a 1 m cube next to the asset in the persp view. A model can look right yet be 10× off.

### 5.4 Validation [verified 5.1, `mlib.mesh_report` + spatial checks]
Run `mesh_report(ob)` on the **evaluated** mesh in world space. It returns counts and a `problems` list:
- Unapplied scale and negative scale.
- Non-manifold edges (>2 faces), open boundary edges, wire edges, loose verts.
- Zero-area faces, zero-length edges.
- Doubles (KD-tree, 1e-5 m).
- Inconsistent winding (two loops on one edge pointing the same way).
- Negative signed volume (inward normals, closed meshes only).
- Plus tris, quads and n-gons, the game triangle count, islands, 3-poles and 5+-poles.

Core checks:
```python
r["non_manifold_edges"] = sum(1 for e in bm.edges if not e.is_manifold and not e.is_boundary and e.link_faces)
r["boundary_edges"]     = sum(1 for e in bm.edges if e.is_boundary)
r["flipped_winding"]    = sum(1 for e in bm.edges if len(e.link_loops) == 2 and e.link_loops[0].vert == e.link_loops[1].vert)
r["volume"]             = bm.calc_volume(signed=True)   # < 0 => normals inward (only if closed)
```
Spatial checks:
- `self_intersections(ob)`: BVH overlap with itself, ignoring pairs that share a vertex.
- `objects_intersect(a, b)`.
- `gap_between(a, b)`: nearest-surface distance sampled at verts, edge midpoints and face centres of both objects.
- `floating_parts(objs, tol=0.5 mm)`.

Lessons from testing:
- BVH `overlap()` does **not** register coplanar face-on-face contact, even with `epsilon`. The first version of `floating_parts` falsely flagged crate skids that sat flush. Sampling face centres fixed it.
- A part buried **completely inside** another reads as a gap (>0). Use a raycast-parity inside test if needed.
- `bpy.ops.mesh.select_non_manifold`, `select_loose` and `select_face_by_sides` work headless for interactive highlighting.
- The 3D-Print Toolbox (extension) has thin-wall and overhang checks [COMMUNITY].

Thresholds for "done":
- 0 problems.
- No floating parts.
- Islands as intended.
- Poles not on curved or deforming areas.
- Triangle budget met.
- Scale (1,1,1).
- Origin as specified.
- Modifiers either intentional or applied.

### 5.5 Seeing the model: screenshots
- **Live session**: the official Blender Lab MCP has `get_screenshot_of_area_as_image`, `get_screenshot_of_window_as_image`, `render_viewport_to_path`, `render_thumbnail_to_path` and `jump_to_view3d_object_by_name`. blender-mcp has `get_viewport_screenshot` (see 01 §4).
  - Before a capture, set the view by code: `with temp_override(area=a, region=r): bpy.ops.view3d.view_axis(type='FRONT'); bpy.ops.view3d.view_selected()`.
  - Toggle overlays (`space.overlay.show_wireframes = True`, `show_face_orientation = True` to spot flipped normals in red, `show_statistics`). Set `space.shading.type = 'SOLID'` with `light='MATCAP'`, which reveals shading artifacts best [COMMUNITY].
- **Headless or for a deterministic set**: `mlib.render_views(objs, out_dir, views=("front","right","top","persp"), wire=False|True)` [verified 5.1].
  - It auto-frames orthographic cameras on the evaluated world bbox.
  - It isolates the subject (hides other objects from render).
  - Workbench with cavity and outline takes about 0.1 to 0.3 s per view.
  - `wire=True` overlays a black Wireframe-modifier copy, so topology is visible in a render.
  - It **restores the user's camera, engine, resolution and filepath** afterwards, so it's safe in a live scene.
- **Iteration protocol:** after each stage, render front + right + top + persp. Write down **3 concrete problems** (proportion, silhouette, contact, bevel, density), fix only those, and re-render.
  - Limit automatic critique loops to about 3 iterations. Quality plateaus or degrades after about 3 (Planner–Actor–Critic paper).
  - VLM critics miss spatial artifacts, so pair every visual check with the numeric checks (LL3M).

### 5.6 Naming and organisation
- Collections:
  - `<Asset>` holds the export parts.
  - `<Asset>_CUTTERS` holds boolean cutters (excluded from export, `hide_render`).
  - `<Asset>_REF` holds reference empties and the human proxy.
  - `<Asset>_WIP` holds backups. Duplicate before a destructive apply: `ob.copy()` plus `data.copy()`, hidden.
- Objects: `SM_<Asset>_<Part>[_L|_R|_NN]`, `CUT_<Asset>_<what>`, `REF_<view>`, and `UCX_SM_<Asset>_NN` for collision (02 §5.2). Mesh data gets the same name as the object.
- Origins: props at base centre, modular pieces at a grid corner, rotating parts (doors, lids, wheels) **at their hinge or axle**. Origin placement is part of modeling, not export.
- Put the design spec and parameters in a text datablock (`bpy.data.texts.new("SPEC_<Asset>")`) or a custom property `ob["spec"]`, so later turns can read the intent back.

### 5.7 Why LLM-made models look bad, and the counter-strategies
| Failure | Cause | Counter-strategy |
|---|---|---|
| **Fused primitives** (sphere stuck in a cube) | Easiest code path; LL3M found the coder "often defaults to using primitive shapes" | Real topology (extrude/bridge), boolean union, or deliberate embedding; `self_intersections()` |
| **Floating parts** (legs not touching the seat) | Arithmetic on centres vs extents; LL3M's critic example is "The legs aren't attached to the seat" | Build parts from **contact surfaces**: compute `z = parent_top` from the parent's bbox; `floating_parts()` |
| **Wrong scale** (1-unit cube chairs) | Default primitive size of 2 m; no spec | Spec dict, cheat-sheet sizes, bbox assert, human proxy in renders |
| **No bevels, razor edges** | Primitives are sharp | Default HS stack (§2.2) on every hard part |
| **Bad proportions** (thick tabletops, stubby legs, giant handles) | No reference ratios | Ratio table, silhouette renders, compare against reference numbers |
| **Toy-like look** | Uniform detail, oversized bevels, everything symmetric and centred, single thickness, missing secondary/tertiary forms, primary colours | Shape hierarchy (§6), consistent but small bevels, varied thicknesses, asymmetric functional details, wear |
| **Faceted or smeared shading** | Flat shading, or smooth without split normals | Smooth + Smooth-by-Angle + harden/WN; check normal deviation |
| **Hidden internal faces, non-manifold** | bmesh extrude keeps original faces; `FACES_ONLY` delete leaves wire edges; Array merge of touching solids [all verified] | `mesh_report` after every step |
| **Low-res cylinders, wrong segment counts** | Defaults (32) everywhere or 8 everywhere | Segments by screen size; multiples of 4/8 |
| **Detail too small to read** | Real-scale micro-detail at prop distance | Exaggerate secondary forms (3–10% of part size), test at game camera distance |
| **Code deletes the problem** | Coder "solves" errors by deleting lines (LL3M) | Never delete parts to pass a check; fix the geometry |
| **Regeneration drift** | Rewriting from scratch each turn | Edit the existing script and objects; stable names (Planner–Actor–Critic: "modify existing objects instead of recreating them") |

### 5.8 Blockout → approval → detail loop (protocol for the skill)
1. **Brief.** Restate the object, its use (hero or background, view distance, poly budget, deforming or static), real dimensions, style (realistic, stylized), and the reference. Ask about anything missing that matters: size and budget.
2. **Spec.** Write a dict of dimensions and part list, plus the hierarchy (primary/secondary/tertiary).
3. **Blockout.** Primary forms only, from scaled bmesh boxes, cylinders and profiles. No bevels. Correct contacts. Human or 1 m proxy. Render the silhouette and 4 views. Validate numerically. **Show the user and wait for approval** of proportions and silhouette.
4. **Secondary forms.** Panels, recesses, chamfers, lips, handles, structural members. Build the boolean cutters and the HS stack. Render and validate.
5. **Tertiary.** Bolts, vents, seams, cables and text plates via kit or GN. Respect rest areas.
6. **Finish.**
   - Normals (Smooth by Angle + harden/WN), origins, names.
   - Apply where needed for export, then clean up (dissolve, doubles).
   - Validate (problems = 0, floating = none), check the triangle count.
   - Hand off to the UV/bake/export pipeline (02).
7. **Wear, if requested.** Model chips and dents only on hero silhouettes (small boolean nicks on corners, bent edges). Most wear belongs in textures.

---

## 6. Design craft

- **Silhouette first.**
  - A design should read as a flat black shape from its main views.
  - Use contrasts: big vs small masses, straight vs curved, tall vs wide.
  - Avoid tangencies, where two parts' outlines just kiss. Overlap them clearly or separate them clearly.
- **Shape language** (Neil Blevins, via [80.lv Exodo](https://80.lv/articles/the-search-of-hard-surface-perfection-in-exodo-environment)):
  - **Primary** forms define the silhouette.
  - **Secondary** forms are panels, plates, tubes and big recesses that break up the large areas.
  - **Tertiary** forms are bolts, wires, small indents and greebles.
  - Vary element size and density on purpose: **areas of visual rest against clusters of high detail** ([Tripo greeble principles](https://www.tripo3d.ai/uk/blog/explore/hd-model-hard-surface-greeble-design-principles)). Don't pile detail into one area while leaving others bare (Packt).
  - Large, calm surfaces are needed to contrast with detailed areas, or the result reads as noise ([80.lv geometry/space/light](https://80.lv/articles/environment-done-right-geometry-space-light/)).
  - Rule of thumb: about 3 sizes per level, each roughly 1/3 to 1/5 of the level above [COMMUNITY].
- **Shape language by genre:**
  - Squares and rectangles read as stable, industrial and military.
  - Circles read as friendly and organic.
  - Triangles and wedges read as aggressive, fast and sci-fi.
  - Pick one dominant shape and one accent shape.
- **Consistent bevel sizes.** Edge highlights are how viewers read scale. One width for the big edges, a smaller one for small parts, all from constants (`BEVEL_W`). An oversized bevel makes something look small or toy-like, and no bevel looks CG.
- **Detail density and rhythm.**
  - Repeat details in groups (bolts in 4s, 6s or 8s, evenly spaced along structural lines).
  - Align details to the **construction logic**: seams where panels would join, bolts where parts are fastened, vents where heat comes out ("imagine the interior structure", [80.lv](https://80.lv/articles/hard-surface-design-imagining-interior-structure)).
  - Make functional asymmetry: a hinge on one side, a latch on the other.
- **Believable wear.**
  - Wear happens on exposed convex edges, at contact points (feet, handles, latches) and along usage paths.
  - Geometry wear: chipped corners (small boolean bites), dents (a few verts pushed with proportional falloff, or a Displace modifier with low-frequency noise and a vertex group mask), bent sheet edges. Keep it subtle, under about 2% of the dimension.
  - Leave scratches, rust and dirt to textures.
- **Work from reference.** Real objects have manufacturing logic: draft angles, fillets on cast parts, uniform wall thickness, fasteners, parting lines. Copy the logic, not just the outline. Ask the user for reference or describe the assumptions explicitly before modelling.
- **Thickness believability.** Shells must show real wall thickness at openings and rims (Solidify + bevel). Zero-thickness planes at visible edges are a strong "amateur" tell.

---

## 7. Gotchas and known bugs (with versions)

**Verified on 5.1:**
1. **Unapplied scale breaks bevel.**
   - Scale (4,1,1) with a 5 cm bevel gave chamfer widths of 7.07 cm on some edges and **20.6 cm** on others. After baking the scale into the mesh, all were 7.07 cm.
   - **Solidify thickness is multiplied by the object scale along the normal**: 1 cm became 4 cm with scale z=4.
   - Fix: build with `bmesh.ops.scale`, or apply scale via `ob.data.transform(Matrix.Diagonal(scale))` and `ob.scale = (1,1,1)` (flip normals if the determinant is negative), or use `bpy.ops.object.transform_apply(scale=True)`. 5.1 auto-flips normals for negative scale [DOC].
2. **Bevel Clamp Overlap.** A 4 mm bevel on a 6 mm plate with clamp ON clamped to the 3 mm half-thickness and produced **4 zero-area faces and 16 overlapping verts** (collapsed geometry). With clamp OFF there's no degenerate geometry, but bevels can overlap and self-intersect. Keep the bevel width **under about 1/3 of the thinnest feature**, and use a per-part width or a weight-limited bevel for thin parts. Clamp also silently shrinks widths, which makes bevel sizes inconsistent.
3. **Mirror merge.** When the seam verts drift 2 mm off the mirror plane and `merge_threshold` is 1 mm, you get **8 open boundary edges** (a visible slit). Fix with `use_clip=True` (prevents crossing during edit-mode transforms only), a merge threshold larger than the drift, or by snapping seam verts to x=0 in code (`v.co.x = 0` for `abs(v.co.x) < eps`). Also, the mirror object or origin must sit on the symmetry plane.
4. **Array merge on closed solids** placed face-to-face creates internal faces: **20 non-manifold edges** in testing. Either leave a gap, use open-ended profiles, or accept separate islands with merge off.
5. **bmesh `extrude_face_region` keeps the source faces** (unlike the operator), which produces internal non-manifold faces. Delete them with `context='FACES_ONLY'`.
6. **`bmesh.ops.delete(context='FACES_ONLY')` leaves wire edges.** Use `'FACES'` to also remove edges and verts that become loose.
7. **Booleans.** Float leaves coplanar junk. Manifold does **nothing** on non-manifold inputs (only a console warning). Exact is about 3.6× slower than Manifold on 80k tris. Detect a no-op boolean via the face count.
8. **`bpy.ops.mesh.loopcut` returns CANCELLED headless** with no exception. Always check `{'FINISHED'}`.
9. **Pinned Smooth by Angle** (from `shade_auto_smooth`) can't be followed by WN, since pinned modifiers stay last. Its effect on WN normals tested as harmless in 5.1. If you need WN to come truly last, add Smooth by Angle unpinned (`m.use_pin_to_last = False`) and move WN with `object.modifier_move_to_index`. Old files converted in 4.1 have Auto Smooth placed at the end of the stack, which changes bevel/WN results ([#116922](https://projects.blender.org/blender/blender/issues/116922)).
10. **Evaluated curve `bound_box`** is bogus in `-b`. Measure the vertices instead.
11. **`temp_override` entered without `with`** crashes at exit (EXCEPTION_ACCESS_VIOLATION).
12. **Essentials GN modifier operator** is CANCELLED in `-b`. Append the node group from `datafiles/assets/nodes/geometry_nodes_essentials.blend` instead.
13. **Crease 1.0 under Subsurf** shades badly on smooth faces. Use holding loops.

**From docs and community:**
14. **Auto Merge** (`scene.tool_settings.use_mesh_automerge`, default False [verified]): when on, edit-mode transforms weld verts. **Since 5.0, Bevel and Symmetrize also honour it** [DOC 5.0]. Set it to False at the start of scripted edit-mode sessions and restore it after.
15. **Merge by Distance changed in 5.0.** It's deterministic, and Centroid is on by default, so vertices may move to the average. Pass `use_centroid=False` to keep the old "keep one vertex" behaviour [DOC + verified signature in 5.3 API].
16. **Subsurf on n-gons** splits each n-gon into N quads around a centre vertex, creating poles and pinches. Triangles create 3-poles. Both show on curved areas [COMMUNITY: Polycount].
17. **Exact boolean is slow** on dense meshes and with `use_hole_tolerant`. Users have long complained ([devtalk Boolean Improvements](https://devtalk.blender.org/t/boolean-improvements/6200)). 5.1 made it more than 35% faster with many attributes [DOC]. Collection operands with dozens of cutters can be slow; use Manifold, or join cutters first.
18. **Non-manifold operands** give undefined Exact results ("works with manifold meshes only"; workaround: Solidify the open operand first). See [T84493](https://developer.blender.org/T84493), [T69150](https://developer.blender.org/T69150).
19. **Weighted Normal / Harden Normals** need the faces to be actually flat. If WN "does nothing", the face isn't planar, so flatten it (`mesh.flatten` on 5.2+, or LoopTools Flatten) [COMMUNITY, attributed to Gambrell].
20. **Bevel on boolean results** gets inconsistent widths and artifacts where a boolean leaves tiny edges or slivers. Bevel before the boolean on the cutter's edges, or limit the bevel by weight [COMMUNITY].
21. **Custom normals are lost** by many destructive ops (dissolve, remesh, some boolean applies). Re-run WN after applying. The Triangulate modifier needs "Keep Normals" (02 §1.2).
22. **Join** (Ctrl+J) of objects with different modifier stacks applies nothing. The modifiers of the active object then affect all the joined geometry. Apply first, or keep parts separate.
23. **Linked duplicates** (`ob.copy()`) share mesh data. Editing one edits all. That's useful for kit parts, but `apply` fails on multi-user data: make it single-user first with `ob.data = ob.data.copy()`.
24. **Grid Fill** needs an even number of boundary verts. With an odd count it fails or makes triangles. 4.5's regrid mode can replace bad fills [DOC 4.5].
25. **Shade Auto Smooth on many objects** adds the node group per object. Old files opened in ≤4.0 lose the smoothing ([4.1 notes](https://developer.blender.org/docs/release_notes/4.1/modeling/)).
26. **Snapping and auto-merge in the GUI** don't apply to scripted coordinates. Code must compute exact grid positions itself.

---

## 8. Add-ons and how far Python can drive them

| Add-on | Status | Python drivability |
|---|---|---|
| **LoopTools** | Extension (extensions.blender.org) up to 5.1. **Native in 5.2 (circularize, space, flatten) and 5.3 (relax, curve, gstretch)** | Native ops are non-modal and work on the edit-mode selection (§1). Extension ops `bpy.ops.mesh.looptools_*` are mostly non-modal; gstretch needs annotation strokes [UNCERTAIN names] |
| **Bool Tool** | Extension (formerly bundled up to 4.1; modernized, adds Carver tools; v1.1.x) [extensions.blender.org/add-ons/bool-tool](https://extensions.blender.org/add-ons/bool-tool/) | Its auto/brush booleans just add or apply Boolean modifiers. **Use the Boolean modifier directly** from code. Operator ids [UNCERTAIN] |
| **F2** | Bundled extension | Interactive, mouse-dependent face filling. Replace with `bm.faces.new(verts)` / `bmesh.ops.contextual_create` / `edgenet_fill` |
| **Edit Mesh Tools** | Extension | Mix of utilities (offset edges, vertex chamfer, …). Mostly replaceable by bmesh ops [UNCERTAIN ids] |
| **HardOps / BoxCutter** (paid) | Popular HS suite | BoxCutter is **modal draw-with-mouse**, so it can't really be scripted. HardOps ops are mostly modal and context-heavy. Their outcome is just modifiers: sharpen = mark sharp + bevel weight + Bevel/WN; Mirror; Booleans; Array. **Reproduce the resulting modifier stacks in code** [UNCERTAIN; no public API docs found] |
| **MACHIN3tools** (free) | Pie menus, Clean Up, Align, Mirror, Focus | Many ops are modal or UI. "Clean Up" is reproducible via `dissolve_limit` + `remove_doubles` + delete loose [UNCERTAIN ids] |
| **Quad Remesher 1.3** (installed, legacy add-on at `scripts/addons/Quad_Remesher_v1.3/.../quad_remesher_1_3`) | Licensed | `bpy.ops.qremesher.remesh()`. Settings in `bpy.context.scene.qremesher`: `target_count` (5000), `adaptive_size` (50 %), `adapt_quad_count`, `use_vertex_color`, `use_materials`, `use_normals`, `autodetect_hard_edges`, `symmetry_x/y/z`, `hide_input`. **Asynchronous** [from source]: exports the selection to FBX, `Popen(xremesh.exe)`, returns `RUNNING_MODAL` with a 0.3 s window timer (`event_timer_add(window=context.window)`), then imports the result FBX (selected, made active) and **hides the input**. From an MCP: select one mesh, call it inside `temp_override(window=wm.windows[0])`, return, and **poll in a later call** for a new selected mesh. It won't work in `-b` (no timer events). Needs licence activation (an interactive dialog the first time) |
| **QRemeshify** (installed, extension `qremeshify`, QuadWild-based, free) | — | `bpy.ops.qremeshify.remesh()`. **Synchronous** (blocks the UI). Uses the **first selected object's evaluated mesh** (modifiers applied, rotation and scale baked). Settings in `scene.quadwild_props` (`enableRemesh`, `enableSmoothing`, `enableSharp`, `sharpAngle`=35, `symmetryX/Y/Z`, `useCache`, `debug`) and `scene.quadpatches_props` (`scaleFact` >1 for bigger quads, `timeLimit`=200 s, `alpha`, `ilpMethod`, …). Sharp features come from the angle, seams, material and face-set boundaries, so **mark seams or sharps or assign materials to guide the loops**. Should work headless since it has no modal code [UNCERTAIN, not run] |
| **UVPackmaster 4** (installed) | See 02 §2 | — |
| Built-in remeshers | Voxel (`object.voxel_remesh`, `mesh.remesh_voxel_size`), QuadriFlow (`object.quadriflow_remesh(target_faces=)`) | Both run headless [verified 5.1]. QuadriFlow is a free fallback but weaker than QR or QRemeshify |

Use the `game-retopo` skill for full retopo grading.

---

## 9. Research: LLM agents and bpy modeling (what works)

- **LL3M** (Lu et al., U Chicago, 2025, [arXiv 2508.08228](https://arxiv.org/abs/2508.08228), [code](https://github.com/threedle/ll3m)).
  - Roles: planner, retrieval (BlenderRAG over 1,729 Blender 4.4 doc pages), coder (Claude 3.7 Sonnet, **edits the existing script**), critic (VLM on **5 rendered views** with bbox-adaptive camera distance, Eevee), verifier (re-renders and checks each fix landed; only 2 of 3 fixes landed in the first pass in their example).
  - RAG raised use of complex operations from 1.20 to 5.86 and cut errors by 26%.
  - Without RAG, "the coder often defaults to using primitive shapes".
  - Failure modes: detached parts (backrest, cap, handles), weak VLM spatial reasoning (spatial edits needed 3 to 4 follow-ups), shape mismatch ("red bucket" came out as a red cylinder), deleting erroring lines, drift when regenerating.
- **Planner–Actor–Critic for agent-augmented modeling** ([arXiv 2601.05016](https://arxiv.org/html/2601.05016v1), built on blender-mcp).
  - Rules that helped: inspect the scene first; **modify existing objects instead of recreating them**; stable explicit names; idempotent code; never reset the scene; end every plan with a screenshot.
  - Single-shot outputs "often fall short". Quality can degrade or plateau after about 3 iterations. The Actor sometimes ignores critique.
- **BlenderGym** (CVPR 2025, [arXiv 2504.01786](https://arxiv.org/abs/2504.01786)). 245 start-to-goal scene edits (placement, lighting, procedural material, blend shape, procedural geometry). Even state-of-the-art VLM systems struggle with tasks that are easy for human Blender users. Verifier quality matters, and inference scaling of the verifier helps.
- **SceneCraft** (Google, ICML 2024, [arXiv 2403.01248](https://arxiv.org/abs/2403.01248)). Scene graph, then **numerical layout constraints** in Python, then VLM review loop, plus a growing library of reusable "spatial skills". +45% CLIP score over the BlenderGPT baseline. Lesson: express spatial relations as constraints (on top, touching, aligned), not as guessed coordinates.
- **BlenderLLM** ([arXiv 2412.14203](https://arxiv.org/abs/2412.14203)). Qwen2.5-Coder-7B fine-tuned on 8k instruction-to-bpy CAD samples (BlendNet) with render-and-verify self-improvement. Outperforms general LLMs on CADBench. Domain-specific bpy patterns plus render verification matter.
- **MeshCoder** (NeurIPS 2025, [arXiv 2508.14879](https://arxiv.org/abs/2508.14879)). Point cloud to **part-based structured Blender code** (1M objects, 41 categories). Supports the idea that part-structured code (named parts with parameters) is the editable representation.
- **3D-GPT** (procedural via Infinigen parameters) and **L3GO** (chain-of-3D-thought placing parts sequentially with collision checks; [arXiv 2402.09052](https://arxiv.org/pdf/2402.09052)) point the same way: decompose into parts, place with explicit spatial reasoning, and verify [abstract-level only].
- Practitioner reports on blender-mcp ([mindstudio](https://www.mindstudio.ai/blog/claude-blender-mcp-real-world-performance), [3daistudio](https://www.3daistudio.com/3d-generator-ai-comparison-alternatives-guide/blender-mcp); vendor-biased).
  - Good at hard surface (stairs, railings, modular walls, furniture).
  - Weak at organic forms. The agent can't sculpt via MCP.
  - Topology often needs cleanup: non-manifold, messy tris.
  - "Scripting primitives gets you boxes and blobs."
  - **Takeaway for the skill:** play to the strengths (hard surface, modular, procedural, parametric). For organic forms, use generated or imported meshes plus retopo, or subd cages built from profiles.

---

## Sources
- Blender release notes 4.0–5.3, modeling, GN and Python: https://developer.blender.org/docs/release_notes/ (4.2, 4.3, 4.4, 4.5, 5.0, 5.1, 5.2, 5.3 modeling pages fetched).
- Blender 5.3 Python API, mesh operators (LoopTools-native signatures, quad sphere): https://docs.blender.org/api/5.3/bpy.ops.mesh.html.
- Blender 5.3 Python API, Boolean modifier solver enum: https://docs.blender.org/api/5.3/bpy.types.BooleanModifier.html.
- To Circle manual page (dev): https://docs.blender.org/manual/en/dev/modeling/meshes/editing/mesh/transform/to_circle.html. LoopTools design proposal: https://devtalk.blender.org/t/looptools-design-proposal/44122.
- bmesh ops: https://docs.blender.org/api/current/bmesh.ops.html.
- Modifier manual pages: https://docs.blender.org/manual/en/latest/modeling/modifiers/.
- Polycount wiki: [Topology](http://wiki.polycount.com/wiki/Topology), [Subdivision Surface Modeling](http://wiki.polycount.com/wiki/Subdivision_Surface_Modeling), [Face weighted normals](http://wiki.polycount.com/wiki/Face_weighted_normals), [Modular environments](http://wiki.polycount.com/wiki/Modular_environments), [ReTopologyModeling](http://wiki.polycount.com/wiki/ReTopologyModeling).
- FrankPolygon sketchbook: https://polycount.com/discussion/221392/sketchbook-frank-polygon (and comments 2751340, 2751156, 2733596).
- Boolean background: https://projects.blender.org/blender/blender/issues/120182, https://devtalk.blender.org/t/boolean-improvements/6200, https://developer.blender.org/T84493, https://developer.blender.org/T69150, https://www.cgchannel.com/?p=168478 (4.5 Manifold).
- Hard-surface craft: https://80.lv/articles/the-search-of-hard-surface-perfection-in-exodo-environment, https://80.lv/articles/hard-surface-design-imagining-interior-structure, https://80.lv/articles/environment-done-right-geometry-space-light/, https://80.lv/articles/hard-surface-modeling-tips-and-tricks, https://www.tripo3d.ai/uk/blog/explore/hd-model-hard-surface-greeble-design-principles, https://garagefarm.net/blog/hard-surface-modeling-in-blender. Gambrell attribution is second-hand via https://www.skills.sh/edemaistre/blender-expert-skills/blender-hard-surface.
- Modular: https://www.strayspark.studio/blog/modular-kit-workflow-greybox-to-final-ue5, https://forums.unrealengine.com/t/first-time-modular-environment-help/1268900.
- Bool Tool extension: https://extensions.blender.org/add-ons/bool-tool/. HardOps manual: https://hardops-manual.readthedocs.io/en/latest/faq/. BoxCutter manual: https://boxcutter-manual.readthedocs.io/.
- Agents/LLM: LL3M https://arxiv.org/html/2508.08228v1. Planner–Actor–Critic https://arxiv.org/html/2601.05016v1. BlenderGym https://blendergym.github.io. SceneCraft https://proceedings.mlr.press/v235/hu24g.html. BlenderLLM https://github.com/FreedomIntelligence/BlenderLLM. MeshCoder https://arxiv.org/abs/2508.14879. blender-mcp https://github.com/ahujasid/blender-mcp.
- Local add-on source read: `%APPDATA%/Blender Foundation/Blender/5.1/scripts/addons/Quad_Remesher_v1.3/.../qr_operators.py`, `__init__.py`; `.../extensions/user_default/qremeshify/{operator,props}.py`.
- Channels named in the brief (Josh Gambrell, Ponte Ryuurui, Arrimus 3D, CG Cookie, Grant Abbitt, Blender Guru, Kaizen, Ryan King Art, Danny Mac): their teaching is reflected in the community-consensus rules above (bevel/WN stack, holding loops, boolean cleanup, blockout first). Specific video claims were **not individually verified** [UNCERTAIN attribution].
