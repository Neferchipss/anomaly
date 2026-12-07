# Cloth add-ons: Simply Cloth Helper and Garment Tool (installed in Blender 5.1)

Both drive Blender's built-in Cloth modifier; neither has its own solver. Use **Simply Cloth** for quick drapes on
an existing mesh (tablecloth, flag, tarp over a car, curtain, pillow, cloth on a prop). Use **Garment Tool** for
real garments built from 2D sewing patterns (shirt, pants, jacket, skirt) with stitches, pockets and buttons.
For game garments, finish either one to a static mesh, then retopo/UV/bake (see game-retopo skill).

Install paths: `%APPDATA%\Blender Foundation\Blender\5.1\scripts\addons\Simply-Cloth-Helper` and `...\garment_tool`.

---

## 1. Simply Cloth Helper v1.0.0 (Vjaceslav Tissen, GPL, 2020)

The installed one is the old free **Helper** (sidebar N > **Simply Cloth** tab). The paid product today is
"Simply Cloth Studio" 1.5/2.0/3.0 on superhivemarket.com/products/simply-cloth (pattern curves, XPBD sewing,
pin layers, adaptive wrinkles, Simply Tear); its English docs are a Google Doc linked from /docs. Nothing in this
section applies to Studio; this section is written from the Helper's source.

### 5.x compatibility (patched 2026-11-30; backup `customOperator.py.bak`)
- `ui_panel.py:588` `bpy.utils.user_resource('SCRIPTS', path="addons")` - path is keyword-only since 3.0 (TypeError at enable).
- `customOperator.py`: `modifier_apply(apply_as='DATA', ...)` -> `apply_as` removed in 2.90 (Apply Cloth crashed);
  `bpy.ops.ptcache.*(override)` dict overrides removed in 4.0 -> `with bpy.context.temp_override(**override):`
  (Bake from Cache / Bake all dynamics / delete bake crashed). Patched code is syntax-checked and loaded, not yet run end to end.
- Its `unregister()` leaks classes, so disable/enable fails with "already registered as a subclass". Re-enable recipe:
  unregister every Operator/Panel subclass whose `__module__` starts with `Simply-Cloth-Helper`, delete those
  `sys.modules` keys, then `addon_utils.enable("Simply-Cloth-Helper", default_set=True)`.
- Operators read `context.space_data.overlay`, so they only work from a 3D View (not headless / bare MCP context without a `temp_override(area=view3d)`).

### What "Create Cloth" builds (`object.create_cloth`)
Renames the object to `simply_cloth` and adds, in order: `BaseSub` (Subsurf SIMPLE, lvl 0), `SimplyDensity`
(Decimate, hidden), `SimplyCloth` (Cloth; collision distance 0.025, collision quality 5), `qualityView` (Subsurf,
viewport off), `simplySmooth` (Smooth, 0 iterations). Thickness = `SimplyThickness` Solidify (hidden, 0).
Everything the panel does is these named modifiers; scripts can drive the same names directly.

### Panel workflow (Object Mode)
1. Select the mesh > **Create Cloth**. Use a reasonably dense, evenly quadded mesh; **Subdivide / Un-Subdivide** changes resolution.
2. Select collider(s) > **Collision > Activate** (`object.simply_collision_manager`, adds `SimplyCollision`); **Friction** slider.
3. Pick a **Preset**, then tune **Cloth Parameter**: Self Collision, Quality Steps, Collision Quality, Weight, Stiffness, Folds, Wrinkles, Shrink, Smoothing.
4. **Advanced Parameter**: Sewing (+ max sewing force), Internal Springs (Intensity), Pressure (Intensity, Factor), Pinning.
5. Play (**Play/Pause/Reset**, Gravity, Speed = time_scale, Start/End frame). **Bake from Cache** / **Bake all dynamics** / trash = free bake.
6. **Apply Cloth** (`object.finish_cloth`, mode APPLYCLOTH): duplicate named `Simply_Cloth_Finished`, applies the cloth at the current frame plus BaseSub/Decimate/qualityView, removes shape keys. **Apply only Modifier (no Cloth)** keeps the sim.

### Edit Mode tools
- **Pins**: select verts > **Create New Pins** -> vertex group `SimplyPin` set as the cloth's `vertex_group_mass`; Select active Pins / Remove Selected / Remove Pin Group.
- **Sewing Tool**: **Select Mesh Bounds** (boundary edges), select two facing edge loops > **Create Sewing** (bridge_edge_loops then delete the faces, leaving sewing edges; turns on `use_sewing_springs` via the Sewing toggle and keys gravity 0 at frame 0 -> 1 at frame 60). **Remove** deletes wire edges. Equal vertex counts on both loops or the bridge fails.
- **Finish Editing**: Check Face Orientation, Flip Normals, **Clean Sewing Holes** (fill_holes, sides = Intensity), **Done**.
- **Density Paint**: weight-paints group `SimplyDensity`; the Decimate (ratio 0.35, inverted group) thins unpainted areas.

### Slider -> real Cloth setting (use these when scripting)
| Slider (default) | Sets |
|---|---|
| Stiffness 1-100 (50) | tension = compression = shear = 0.45 * value |
| Wrinkles 0.1-100 (50) | bending_stiffness = abs(value/100*9.99 - 10) (more wrinkles = softer bending) |
| Folds 0-100 (0) | bending_damping = 0.07 * value |
| Weight 0.01-10 (0.3) | mass (kg per vertex) |
| Shrink -1..0.5 (0) | shrink_min (negative = expand) |
| Quality Steps 1-30 (4) | settings.quality |
| Collision Quality 1-20 (2) | collision_settings.collision_quality |
| Friction 0-100 (5) | collider `cloth_friction` = 0.8 * value |
| Pressure Intensity / Factor | uniform_pressure_force / pressure_factor |
| Spring Intensity | internal_spring_max_length |
| Fold detail Rough / Regular / Accurate | bending (8, 0) / (1, 0.75) / (0.01, 1) as (stiffness, damping) |

### Presets (`presets.py`; stiffness / wrinkles / weight / folds / shrink)
Standard 50/50/0.5/0/0 - Cotton 50/95/0.3/5 - Denim 40/75/1 - Leather 100/0.1/0.4 - Rubber 34/0.1/3/0.1 -
Silk 20/100/0.1/0.1 - Heavy Silk 10/100/1/1/0 - Wool 4/85/0.1/3 - Elastic Smooth 2/70/0.5/0.1/-0.15 -
Crease 100/96/1/15/-0.15 - Stiff Smooth 100/10/0.15/5/0 - Stiff Paper 20/66/0.1/10/0 - Crumple Paper 60/2/0.25/90/0.05 -
Pressure (shrink -0.15, pressure on, intensity 2, factor 2) - Shrink Pressure (intensity -2) - Spring Standard (internal springs, 1).
Presets only set the sliders; unlisted sliders keep their current values.

### Tips
- Clipping: Self Collision on, raise Quality Steps (8-15) and Collision Quality (3-5); the 0.025 m default collision distance is big for garments - drop to ~0.005 on cloth and collider.
- Keep Subsurf/Solidify off while simulating; apply after.
- Faces must point outward (blue in face orientation) or collisions and Solidify go the wrong way.

---

## 2. Garment Tool v2.1.0 (Bartosz Styperek / JoseConseco)

Docs: https://joseconseco.github.io/GarmentToolDocs/ (quick_guide, garment_panel, pattern_tools, material_physics,
garments_library, materials_library, finalize_stitches, cloth_interaction, curve_modeling, bind_project, faq).
Support: Discord discord.gg/cxZDbqH. bl_info says Blender 3.6; it is enabled in 5.1 and uses the `gpu` module
(no `bgl`). Exercised end to end on 5.1.1 after one patch - see "5.x status" below.
Sidebar N > **Garment** tab. Updates: Preferences > Add-ons > Garment Tool > Check for update / Update addon /
Reinstall Current Version; Library tab holds the garment + 80-material library path (zip from Gumroad).

### Idea
Patterns are **cyclic 2D Bezier curves** (Fill not None, 2D) placed around the character. Sewings connect curve
segments. **Generate Mesh** triangulates each pattern (Resolution field; tris or quads), adds connecting sewing
edges, per-pattern vertex groups and flat per-pattern UVs, into collection `Generated_<garment>`. Blender's cloth sim
then pulls the seams closed.

### Quick start (T-shirt)
1. Shift+A > **Add Sewing Pattern** (Rectangle, Shirt, Sleeve, Pants) or a Bezier Circle edited flat.
2. Place front/back/sleeves around the body. Name mirrored parts `_l/_r` or `.left/.right` so **Flip Pattern** links them.
3. **[+] Add Garment** in the Garments list.
4. **Edit / Generate > Edit Sewings** (chain icon): click segment pairs; hotkeys in the popup. Sewn patterns join the active garment. **Sewings Overlay** shows segment lengths - sewn segments should match.
5. **Generate Mesh**.
6. **Edit Bend** on sleeves/legs so they wrap the limb before the sim.
7. **Initialize Simulation** (ramps gravity from 0 over "Simulation startup time" frames; sewing force and shrink peak at Warmup Factor x startup time), then play / **Simulate** / Bake (Bake has no Esc cancel).
8. **Finalize cloth**: new object with the sim applied, sewing edges collapsed (no gaps), UVs + vertex groups per pattern. **Save to shape key** freezes a part to sim another later.

Sim values from the docs: cloth Quality Steps > 15; collision distance ~0.002 m on the cloth (lower on the body too);
body ~2 m tall assumed; body needs a Collision modifier. Gaps between patterns = self-collision distance too big (or use Finalize).

### Panels and tools
- **Edit Pockets**: a 2D curve projected onto and sewn to a target pattern. **Edit Pins**: single-edge joins to any point on a pattern (buttons, tacks).
- **Patterns list**: enable toggle, Lattice toggle (breaks dimensions), physics preset per pattern. Patterns without sewings are not triangulated.
- **Vertex Groups**: groups spanning several patterns for stiffer zones or Bend/Lattice.
- **Pattern (Curve) Tools** (keep sewing data): Symmetrize (Shift-click = 2nd algorithm for complex shapes), Destructive symmetrize, Flip Pattern, Stitch Points, Connect points, Cut pattern in half, Separate / Join patterns, Duplicate Sewed, Pattern Knife Tool, Curve line cut GT, Subdivide Segments GT (W), Delete Vert GT (X). Plain curve delete/subdivide breaks sewing order - use the GT versions. Also **Patterns from Mesh UV** (UV islands -> patterns) and Simplify Garment Pattern.
- **Cloth Physics Presets**: Library Presets (load globals; Reset Global Presets if empty), Assign Cloth Preset (click patterns, Enter/RMB), Save Global Preset. Unique props can be masked by vertex groups; mass, quality and collision are shared.
- **Finalize / Stitches** (needs 4.2+): Add Garment Solidify (rim loops, per-island thickness, auto corner creases - needs non-overlapping UVs and Subsurf UV Smooth off), Add Stitches Mod (On Border / On Edge Attribute via Edit Edge Attributes / On Curve; Single, Double + round endings, Double Cross, Custom Object e.g. buttons, Array Deform = zipper), Add Indent Mod, Add Subdivision Shape Preserver (above Subsurf), Add Curvature Mod (writes `GT_CURVATURE` for GT fabric shaders, above Subsurf), **Apply Stitches** (use instead of Convert > Mesh).
- **Interact with cloth**: pull the cloth with LMB during playback (force-field based).
- **Bind Project**: snaps a mesh (pocket, badge, decal) onto the cloth and makes it follow via a grid helper; apply scale and point local Y at the cloth first. Bind / Unbind, Smooth Strength, Grid Resolution.
- **Library**: Store garment (thumbnail by dragging a rect), categories; materials library: Append (replaces active material) or drag from the Asset Browser. Materials licence CAL-NA-NRB (commercial use ok, no resale).

### Known issues
Triangulation can fail - raise Resolution. Holes need 1.0.6+. Flip / cut-half instances and Symmetrize 2nd algorithm can drop sewings.

### 5.x status [verified 5.1.1, 2026-11-30, smoke test on the constable MetaHuman body]
- **Patched**: `action.fcurves` (gone in 5.0) crashed **Initialize Simulation** (`utils/helper_functions.update_keyframe_prop`) and is also used in `mesh_cloth_functions.py` (scene gravity cleanup) and `cloth_interaction/cloth_pulling.py`. Added `gt_action_fcurves(id_data, create=True)` to `utils/helper_functions.py` (creates a slot + channelbag on 4.4+; `.find/.new/.remove` work) and routed all 4 sites through it. Originals: `*.py.bak`. Reload live without restart: `importlib.reload` `garment_tool.utils.helper_functions`, then `garment_tool.mesh_cloth_functions`, `garment_tool.cloth_interaction.cloth_pulling`. **An add-on update overwrites this patch** - re-apply.
- Verified end to end on 5.1: `curve.add_sewing_pattern`, garment + sewings via data, `garment.garment_to_mesh`, `garment.init_simulation` (keys sewing_force_max 0.4->2 by frame 20, scene gravity 0 -> -9.8 by frame 50), stepping frames, `garment.finalize_cloth_mesh` (adds Garment_Solidify / GT_Stitches / CurvatureGen GN mods; also appends stitch template objects `Button`, `Zipper_Tip/Dupli/Root` - normal).
- Harmless stderr: `name_update` AttributeError when setting `garment.name` before a mesh exists; `\S` SyntaxWarning in cloth_pulling.py.

### Scripted workflow (MCP, no clicking)
- Ops need a VIEW_3D override: `temp_override(window=, area=, region=, scene=)`.
- Patterns: `curve.add_sewing_pattern(pattern_type='SHIRT'|'SLEEVE'|'PANTS'|'PLANE')`. Keep them **2D** (rotate via object rotation, don't apply rotation); apply **scale** only. Preset SHIRT is ~1.44 m wide -> scale ~0.38 for a 1.78 m body. Place front at -Y with rot (90°,0,0), back at +Y with rot (90°,0,180°).
- SHIRT points 0..9 = neck-centre, R neck/shoulder, R shoulder end, R armpit, R hem corner, hem centre, L hem corner, L armpit, L shoulder end, L neck. Segment i = point i -> i+1. Front/back (back rotated 180°): shoulders front 1 <-> back 8, front 8 <-> back 1; sides front 3 <-> back 6, front 6 <-> back 3; `flip=True` on all four gave clean seams.
- Garment: `garment.add_garment()`, then `g = scene.cloth_garment_data[scene.garment_index]`; `g.sewing_patterns.add().pattern_obj = curve`; sewing = `g.garment_sewings.add()` with `source_obj/from_segment_idx/target_obj/to_segment_idx/flip` (spline idx default 0).
- **Generate Mesh must be called `garment.garment_to_mesh('INVOKE_DEFAULT')`** - `execute` alone crashes (`self.garment` is set in invoke). Over 15k predicted verts it opens a dialog.
- Init: select + make the garment mesh active, `garment.init_simulation()`, then set Cloth quality 15, collision/self distance 0.003, and step `scene.frame_set(0..90)` (328-vert test: 7 s). Colliders: Collision modifier on body (+ face), thickness_outer ~0.004.
- Check seams: edges between different pattern vgroups (GT_<pattern>) should shrink to ~0 (test: mean 0.22 cm, max 1.6 cm at frame 90).
- Finalize: active = garment mesh, `garment.finalize_cloth_mesh()` -> new `<garment>.001`.
- **Custom patterns in metres** (constable shirt v2, worked): build cyclic 2D Bezier curves yourself with FREE handles at 1/3 and 2/3 of each segment, offset both inner handles for curved segments (neckline, armhole, sleeve cap). Torso panels in world-height coords (local y = world z, location (0, y, 0), rot X 90°). Pair seams by nearest segment midpoint in world space and set `flip = dirA.dot(dirB) < 0` - correct for shoulders, sides, armholes and the sleeve underarm seam.
- **Sleeves in A-pose**: orient the sleeve pattern with local -Y along upperarm->lowerarm, local X across the arm, normal pointing out/up; cap top just over the shoulder joint (~3 cm off the arm), not 7+ cm away. Then set the generated mesh's `Bend Deform GT` modifier `["Input_2"]` (Factor, default 0) to ~2.0 to pre-wrap sleeves into a ~10 cm cylinder around the arm (also curves torso panels around the body).
- **Sewing strength**: after init, rescale the `sewing_force_max` F-curve (0.4->2 default) to 2->15. With weak sewing + far sleeves the armhole seams stayed 3-5 cm open (max 16); with the fixes all seams closed to 0.1-0.4 cm mean by frame 140. 3.3k verts (cloth_res 60), quality 15: ~0.45 s/frame.
- Seam metric: sewing springs are the mesh's **loose edges** (`e.is_loose`); group them by the per-pattern vertex groups and measure evaluated lengths.

---

## 3. Game-asset notes (both)
- Finish/Finalize at a rest frame, then Solidify if needed, then retopo (the triangulated sim mesh is not game topology), UV, bake folds from the sim mesh to the low.
- For a character garment that must deform, skin the retopo'd garment to the body rig (Data Transfer weights from the body), not the sim.
- Scale: both assume metres and a ~2 m human; apply scale on colliders and cloth before simming.
