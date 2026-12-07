# 02 — Game Asset Pipeline: Blender (4.2/4.5 LTS, 5.0, 5.1, 5.2 LTS) → Unreal Engine 5.5–5.8 / glTF / FBX / USD

> File map for cross-references in this doc: **01** = `python-api-versions.md`, **02** = `game-pipeline-ue5.md`, **03** = `lookdev-rendering.md`, **04** = `archviz.md` (Part A) + `addon-tooldev.md` (Part B), **05** = `modeling.md`; helper scripts (`mlib.py`, `compat.py`) live in `~/.claude/skills/blender/scripts/`. Research-time scratch paths (`scratch_py/...`) are historical; the tested scripts there are kept in `~/blender-skill-research/scratch_py/`.

**Contents:** 0. Blender 5.2 LTS and 5.3: what changed for game export vs 5.1 · 1. Modeling for games · 2. UVs · 3. Baking (Cycles) · 4. Rigging and animation for UE · 5. Export · 6. Geometry Nodes, texture paint, Grease Pencil · 7. GOTCHAS and KNOWN BUGS (Blender ↔ UE pipeline) · 8. Quick recipes (for the skill) · Key sources

Research date: 2026-11-24. Confidence tags: **[DOC]** = official doc or release notes; **[CODE]** = read from the Blender exporter source; **[COMMUNITY]** = forum or tutorial consensus; **[UNCERTAIN]** = single report, conflicting sources, or from memory without a fresh source. Verify anything tagged [UNCERTAIN] in the user's actual versions before stating it as fact.

> **Version landscape (important for the skill):** Blender **5.2 is LTS** (released 2026-07-14, supported to 2028-07) [DOC: https://developer.blender.org/docs/release_notes/5.2/]. 5.3 release notes exist and 5.4 is in alpha, so 5.3 is probably released or about to be [UNCERTAIN]. The previous LTS releases are 4.2 and 4.5. UE: Interchange has been the default FBX importer since **5.4**, and UE 5.8 changed the glTF defaults (see Gotchas).

---

## 0. Blender 5.2 LTS and 5.3: what changed for game export vs 5.1
Bottom line: **the FBX exporter is unchanged in both 5.2 and 5.3** (neither pipeline page has an FBX section). It is still the Python add-on, FBX 7.4 binary, and has the same slot logic as §4.4. The C++ (ufbx) **importer** has been the default since 5.0. UE-relevant changes are mostly in glTF/USD, the GN Python API, and keying defaults.

**5.2 LTS (released 2026-07-14, supported to 2028-07)** [DOC: https://developer.blender.org/docs/release_notes/5.2/]
- FBX: no changes.
- glTF exporter: point clouds, **`EXT_meshopt_compression` / `KHR_meshopt_compression`**, `KHR_materials_iridescence`, `KHR_materials_dispersion`, official KHR primitive attributes, and hooks can abort the export. Faster animation export (the viewport is disabled during export), nodes sorted by name, and a UI filter for glTF Collections (action/variant/animation). Fixes: node-group traversal, vertex colors on a material subset, and many animation-pointer fixes. Importer: point clouds, iridescence/dispersion. → **UE impact:** keep meshopt compression **off** for UE editor import (UE support for it is unverified [UNCERTAIN]). Node sorting changes output order. Name-dependent scripts should be checked. [DOC: https://developer.blender.org/docs/release_notes/5.2/pipeline_io/]
- USD: color-space conversion on import and tagging on export, an export option for flush frequency (lower peak memory), and NURBS surfaces exported as mesh.
- Animation: the **"Only Insert Available" preference is now ON by default**, so keying only updates existing F-curves. This catches people when blocking a new action for export: channels that were never keyed won't get keys. Also new: "Duplicate and Rename" bones (search/replace, avoids `.001` names that break UE bone-name matching), Space/Align/Length/**Deform** options in the redo panel when adding bones, Copy Constraints in Ctrl+L, and pose-library rotation-mode fixes. [DOC: https://developer.blender.org/docs/release_notes/5.2/animation_rigging/]
- Modeling/UV: Loop Tools Circle/Space/Flatten built in, vertex custom data interpolated on merge, select through back-face-culled faces. UV: Select Linked delimit by seam/sharp/material, **Select by Winding** (finds flipped UV islands), island-aware Select Overlap, an **"Original bounding box"** unwrap option, UV snapping, mirrored-UV axis options. [DOC: https://developer.blender.org/docs/release_notes/5.2/modeling/]
- **Breaking (Python/GN):** GN modifier inputs moved from `mod["Socket_2"]` / `mod["Socket_2_attribute_name"]` to **`mod.properties.inputs` / `.outputs`**. Compare and Random Value socket identifiers changed. GN tool assets must be re-saved. Evaluated meshes created from scratch no longer share the original mesh name, so exporters/scripts that key on `evaluated_mesh.name` may produce different mesh/data names in the FBX. Asset library index offset changed. [DOC: https://developer.blender.org/docs/release_notes/5.2/python_api/]
- Grease Pencil: frame "duration" is disabled (5.2.4+).

**5.3 (released 2026-11-10)** [DOC: https://developer.blender.org/docs/release_notes/5.3/]
- FBX: no changes.
- glTF exporter: animation pointer for int/float/bool custom properties (all animation modes), **KTX2 export (KHR_texture_basisu)**, new **Collection Exporter "center" options** (useful for per-asset pivots in batch exports), instance collections lose one fewer hierarchy level (**changes the node hierarchy vs 5.2**), faster material export, operator presets at import. Fixes: point clouds, instance collection filtering, light strength, non-mesh/loose-edge export, active collection in full-tree export, **bone parenting to skinned meshes**, image name suffixes/path normalization, vertex color and custom property export. Importer: Gaussian splats, KTX2. → **UE impact:** don't use KTX2 for UE editor import (UE imports PNG/JPG textures from glTF; KTX2 support unverified [UNCERTAIN]). [DOC: https://developer.blender.org/docs/release_notes/5.3/pipeline_io/]
- USD: USD importer usable as a Collection importer, Gaussian splat import, **mesh export writes normals in Blender's original representation** (custom normals are preserved more faithfully, so check UE USD import shading), Matrix4d primvars.
- Animation: **world-space copy/paste of animation** (objects and bones, preview range), **`anim.rotation_mode_convert`** (Ctrl+R in pose mode; also `Object/PoseBone.convert_rotation_mode()`), which replaces the deprecated Rigify `pose.convert_rotation` (Euler→Quaternion before export is now a native op), "Replace with Duplicate Action", Paste Pose influence, Spline IK capped at 255 bones on read. Rigify Spine/Head expose a **B-Bone Segment Count** setting (set it to 1 on game deform rigs, because B-bones don't export). Shape keys: Duplicate works on all selected. [DOC: https://developer.blender.org/docs/release_notes/5.3/animation_rigging/]
- Modeling: Quad-Sphere primitive, all of **Loop Tools now core** (Relax Edge Loops, Curve Edge Loops, Fit Edge Loops To Annotation), the Edit-mode Transform panel shows and edits selection dimensions, origin snapping. [DOC: https://developer.blender.org/docs/release_notes/5.3/modeling/]
- Python: `PropertyGroup.name` default is read-only, and **`bpy.data.all_ids` order changed** (don't rely on it in batch exporters). `constraints.new(name=…)`. No breaking action/F-curve/mesh/import-export API changes listed. [DOC: https://developer.blender.org/docs/release_notes/5.3/python_api/]

**Net effect on UE export vs 5.1:** FBX output should be identical. glTF output hierarchy and ordering may differ (node sort in 5.2, instance-collection level in 5.3). Scripted GN parameter setting breaks in 5.2. The new keying default in 5.2 changes how actions get populated. Add-ons need 5.x versions (the legacy `Action.fcurves` API was already removed in 5.0). [Statement that the FBX output is identical = inference from the absence of FBX notes, UNCERTAIN]

---

## 1. Modeling for games

### 1.1 Normals after the Auto Smooth removal (4.1+)
- **4.1 removed `Mesh.use_auto_smooth` and the auto smooth angle.** Meshes now behave like the old Auto Smooth at 180°. Sharp edges and faces always split normals, and **custom normals are always used when present, with no toggle** [DOC: https://developer.blender.org/docs/release_notes/4.1/modeling/].
- The replacement is the **"Smooth by Angle"** node-group modifier (an Essentials asset). Use *Object > Shade Auto Smooth* (4.2+), which adds the modifier and **pins it to the bottom of the stack** [DOC: https://developer.blender.org/docs/release_notes/4.2/modeling/]. *Shade Smooth by Angle* (object mode) and *Set Sharpness by Angle* (edit mode) write the `sharp_edge` attribute destructively.
- In 4.2+ **any modifier can be pinned last**. Normal Edit and Weighted Normal live in the new *Normals* menu [DOC 4.2].
- Compatibility: files saved in 4.1+ with Smooth by Angle lose that smoothing in ≤4.0. Old files opened in 4.1 get an auto-added "Auto Smooth" modifier. That modifier sits **at the end of the stack**, while the old setting applied before modifiers, and this can change bevel/WN results [COMMUNITY: https://projects.blender.org/blender/blender/issues/116922, https://projects.blender.org/blender/blender/issues/116395].
- Python: `use_auto_smooth`, `auto_smooth_angle`, `calc_normals_split()` were removed. Use `mesh.corner_normals`, `mesh.normals_domain` ('POINT'/'FACE'/'CORNER'), and `bpy.ops.object.shade_auto_smooth(angle=…)` [DOC 4.1 Python API]. Old import add-ons that set `use_auto_smooth` break (e.g. https://www.github.com/lasa01/Plumber/issues/184).
- 4.5 added a "free" custom normal storage mode (3D vector attribute, faster than tangent-space storage) [DOC: https://developer.blender.org/docs/release_notes/4.5/modeling/]. In 5.3, USD export writes normals in "Blender's original representation" [DOC 5.3 pipeline].
- 5.1: *Apply Object Transform* has a new **flip normals option (on by default)**. Applying a negative scale no longer leaves inverted faces [DOC: https://developer.blender.org/docs/release_notes/5.1/modeling/].

### 1.2 Hard surface: Bevel + Weighted Normal (mid-poly, no-bake workflow)
Recommended stack (top→bottom). This is community consensus for the post-4.1 order [COMMUNITY/UNCERTAIN on exact order]:
1. Booleans (5.0 renamed "Fast" to **"Float"**; 4.5 added the **Manifold** solver, which is robust and fast but needs a manifold input) [DOC 5.0/4.5 modeling].
2. **Bevel modifier**: Limit Method **Angle 30°** (or Weight; 4.3+ can read any custom attribute as bevel weight [DOC 4.3]), **Segments 2–3** for mid-poly or 1 (chamfer) for distant props, Profile 0.5, **Clamp Overlap on**, **Harden Normals on** (since 4.1 there is no auto smooth prerequisite). Miter Outer: Arc for cleaner shading. Width is in scene units, so at Unit Scale 0.01 the values become cm.
3. **Smooth by Angle** (≈30°) **or** rely on bevel-marked sharps.
4. **Weighted Normal**: Mode **Face Area**, Weight **50**, Threshold **0.01**, **Keep Sharp ON**, optionally Face Influence. Put it **last** and unpin Smooth by Angle if WN must come after it. WN must come after every topology-changing modifier.
5. **Triangulate** (optional, before export or bake): Quad Method Beauty or Fixed, N-gon Beauty, **Keep Normals ON** (otherwise custom normals are lost).
- In UE, mid-poly + WN needs the normals to **survive import**. Under Interchange (5.4+) that means turning off *Recompute Normals* (see §7). Use **Use High Precision Tangent Basis** and **Full Precision UVs** in Static Mesh Build Settings for hard-surface with baked normals [COMMUNITY].
- References: Josh Gambrell (hard-surface/mid-poly), Polycount "Face weighted normals" wiki (http://wiki.polycount.com/wiki/Face_weighted_normals) [COMMUNITY].

### 1.3 Topology and triangulation
- Engines render triangles. **Triangulate the low-poly before baking, or export already triangulated**, so the in-engine triangulation (and so the MikkTSpace tangent basis) matches the bake. If UE re-triangulates quads differently, you get shading seams and "X" artifacts [COMMUNITY: Polycount; Epic skeletal doc warns smoothing "can become random" when the FBX exporter triangulates with *Split Non-Matching Triangles*; https://dev.epicgames.com/documentation/en-us/unreal-engine/fbx-skeletal-mesh-pipeline-in-unreal-engine].
- N-gons: the FBX exporter's **Tangent Space** option fails on n-gons ("Tangent space can only be computed for tris/quads") [COMMUNITY/UNCERTAIN exact text]. Triangulate n-gons or the whole mesh first. 5.1 made n-gon triangulation about 5× faster for concave n-gons [DOC 5.1 modeling].
- Deforming meshes: keep quads with loops at joints (elbows/knees need 3 loops). Avoid long thin triangles in skinned regions.
- Nanite (UE5) removes the need for manual LODs on static meshes, and from 5.5 skinned meshes too (experimental). It does **not** remove the need for clean UVs and hard edges at UV seams [COMMUNITY/UNCERTAIN on 5.5+ skinned status].

### 1.4 Mesh cleanup checklist
- *Mesh > Clean Up*: **Merge by Distance** (0.0001 m; 5.0 picks the center-most target deterministically and adds a Centroid option [DOC 5.0 modeling]), Delete Loose, Degenerate Dissolve, Fill Holes.
- *Select > Select All by Trait*: Non-Manifold, Loose Geometry, Interior Faces, **Faces by Sides (>4 = n-gons)**.
- Normals: Overlay **Face Orientation** (blue = out). Use *Shift+N Recalculate Outside*. Watch for negative scale.
- Overlay *Statistics* for tri counts. The 3D-Print Toolbox (an Extension since 4.2) checks intersections and thin faces.
- Delete unused UV maps and color attributes, and leftover shape keys on static meshes.

### 1.5 Scale and units (UE: 1 uu = 1 cm; Blender default: 1 BU = 1 m)
Two schools, both valid [COMMUNITY: https://sarahhyperdense.substack.com/p/blender-to-ue5-the-complete-export, https://forums.unrealengine.com/t/tutorial-skeletal-mesh-blender-to-unreal-engine-scale-and-bone-rotation/1414234, https://developer.blender.org/T51704]:

| Approach | Blender scene | FBX export | Good for | Downsides |
|---|---|---|---|---|
| **A: Metric 1.0** | Unit System Metric, Unit Scale **1.0**, model in meters | Scale 1.0, **Apply Scalings: FBX Units Scale**, Apply Unit on | Static meshes. glTF (meters natively) | Skeletal meshes can import with **root bone ×100 / bones ×0.01 locals**, physics-asset extents read in meters, socket offsets off |
| **B: Unit Scale 0.01** | Unit Scale **0.01**, Length = Centimeters. Rebuild or scale content ×100 and **apply** | Scale 1.0, FBX Units Scale | Skeletal meshes and animation. Exact cm parity with UE | Viewport clip start/end, grid, Merge-by-Distance, bevel widths, bake extrusion, physics, and some add-ons/Rigify assume meters. Retune them |
| B' (legacy trick) | Scale rig+mesh ×100, apply, then scale ×0.01 **without applying** | default | old UE4 tutorials | Fragile. Avoid unless reproducing a known pipeline |

- "Length: Centimeters" alone is **display only** and changes nothing on export.
- Apply Scalings modes: *All Local* (default) bakes the conversion into the root objects' scale, which can show up as ×100 scale on armatures. *FBX Units Scale* writes the unit into the FBX header, and UE converts it with *Convert Scene Unit*. *FBX All* is generally avoided [COMMUNITY; mechanism described from memory, UNCERTAIN in the details].
- Symptom check: the actor in UE shows **Scale 100,100,100**, or the root bone shows 100 while its children show 0.01. Collision, sockets, and physics break [COMMUNITY Hyperdense].
- UE 5.5.2 reportedly fixed an Interchange skeletal unit-conversion bug [COMMUNITY/UNCERTAIN: https://forums.unrealengine.com/t/unreal-engine-fbx-animations-import-with-wrong-names-after-update-from-5-4-4-to-5-5-reimporting-completely-broken/2132890].

### 1.6 Transforms, origins, pivots
- **Ctrl+A → All Transforms** on static meshes before export. Unapplied non-uniform scale breaks collision primitives (UBX/USP do not support non-uniform scale [DOC Epic]) and normals.
- **Pivot = object origin.** Props: base center (Origin to 3D cursor at the floor). Modular kits: a corner on the grid (UE grid 10/50/100 cm; kits on 100/200/400 cm modules). Epic: "build meshes at the origin, ideally with the origin at one corner" [DOC: https://dev.epicgames.com/documentation/en-us/unreal-engine/fbx-static-mesh-pipeline-in-unreal-engine].
- Skeletal: armature object at world origin with identity transform. The skeletal mesh pivot is always the root bone [DOC Epic skeletal pipeline].
- FBX *Apply Transform* (experimental) bakes object transforms into vertices. **Do not use it for skeletal meshes**, because it breaks armatures and skinning [COMMUNITY Hyperdense].

---

## 2. UVs

- **Unwrap methods:** Angle Based (default), Conformal, **Minimum Stretch (SLIM, 4.3+)**, which is iterative and has the lowest distortion and also works in Live Unwrap [DOC: https://developer.blender.org/docs/release_notes/4.3/modeling/]. Smart UV Project (angle ~66°, island margin) for quick props and lightmaps. **Follow Active Quads** for trim-sheet strips. Project from View for decals. 5.2 adds an "Original bounding box" unwrap option, seam/sharp/material delimiters for Select Linked, Select by Winding, and island-aware Select Overlap [DOC 5.2 modeling].
- **Seams rule:** every hard edge (sharp/split normal) must be a UV seam, so the bake has no gradient bleed. Not every seam needs to be hard. Hide seams in cavities and under geometry. Straighten islands for trims.
- **Texel density:** common starting points are **10.24 px/cm (1024 px/m) for first person, 5.12 px/cm for third person, ≤2.56 px/cm for top-down**. Polycount practitioners report that modern AAA uses 10.24–20.48 px/cm [COMMUNITY: https://help.maxon.net/c4d/en-us/Content/html/Texel_Density.html, https://polycount.com/discussion/comment/2755312]. Tools: **Texel Density Checker** (free add-on), UVPackmaster 3.4+/4 (per-island px/m and density tiers) [https://digitalproduction.com/2026/01/23/uvpackmaster-4-unwraps-a-smarter-way-to-pack/]. Built in: *UV > Average Islands Scale* (Ctrl+A) equalizes relative density.
- **Packing (built-in, rewritten in 3.6):** Shape Method **Exact / Concave / Convex Hull / Bounding Box**, **Merge Overlapped**, Pack To **Original Bounding Box / closest UDIM / active UDIM**, rotation options, margin methods (Scaled / Add / Fraction), and pin [DOC: https://developer.blender.org/docs/release_notes/3.6/modeling/, details partly from memory]. 5.0: Pack Islands can pack into a **custom region**, plus a new Arrange/Align islands operator [DOC: https://developer.blender.org/docs/release_notes/5.0/modeling/]. Paid alternatives: **UVPackmaster 3/4** (GPU, much denser, lock groups, density control), UV RectiPack (vendor claims +10–20% density vs built-in [https://superhivemarket.com/products/uv-rectipack]).
- **Padding/margin rule of thumb:** 4 px @512, 8 px @1K, **16 px @2K**, 32 px @4K (Fraction margin ≈ px/res, e.g. 16/2048 ≈ 0.008) [COMMUNITY Polycount, UNCERTAIN as a strict rule].
- **Lightmap UV channel (UE):** only needed for **baked static lighting**, not for Lumen. Options: (a) let UE generate it (*Generate Lightmap UVs*, Src index 0 → Dst index 1), or (b) author **a second UV map in Blender** (UVMap index 1): *Lightmap Pack* or a manual unique non-overlapping layout with generous margin. Then in UE set *Light Map Coordinate Index = 1* and turn off Generate [COMMUNITY Hyperdense; UE behavior from memory]. 5.0 Blender: a single shared UV selection across all maps, so beware edits leaking between maps in sync mode [DOC 5.0].
- One UE forum report: smoothing broke with **more than one UV map**. The fix was to export smoothing and turn off recompute in UE [COMMUNITY: https://forums.unrealengine.com/t/smoothing-breaks-if-there-is-more-than-one-uv-map/2706270].
- **UDIMs:** Blender supports UDIM tiles (paint, bake, pack to UDIM). glTF export supports UDIM for merged channel textures (4.2) [DOC 4.2]. UE supports UDIM only through **virtual textures** (`name.1001.png` sequence imports as a UDIM VT). For real-time game assets, UDIMs are uncommon. Prefer texture sets, trims, and atlases [COMMUNITY/UNCERTAIN on UE specifics].

---

## 3. Baking (Cycles)

**Setup** [DOC: https://docs.blender.org/manual/en/latest/render/cycles/baking.html]:
- Cycles only. The **active + selected Image Texture node** in *each material* of the low poly is the target. A material without one bakes **nothing** (the classic cause of a black or empty bake). The target can also be the *Active Color Attribute* (vertex-color bake).
- Bake types: Combined, **AO**, Shadow, **Position**, **Normal**, UV, Roughness, Emit, Environment, Diffuse, Glossy, Transmission. **Bake from Multires** (Normals/Displacement/Vector Displacement) for sculpt workflows.
- **Selected to Active:** select the high poly(s), then the low poly last (active).
  - **Extrusion** (cage extrusion) inflates the low poly outward and casts rays inward. Start around **1–5% of object size** (e.g. 0.01–0.05 m on a 1 m prop).
  - **Max Ray Distance** caps the ray length (0 = unlimited). Set it slightly above the extrusion to avoid picking up distant geometry [manual wording is terse; behavior UNCERTAIN in edge cases].
  - **Cage** checkbox + **Cage Object**: a duplicate of the low poly with **identical topology**, pushed out (Displace/Push). Use it for averaged projection, which kills seam gaps on hard edges.
- **Normal:** Space Tangent, Swizzle **+X +Y +Z = OpenGL**. For UE/DirectX, either bake with **G = −Y** or tick **Flip Green Channel** on the UE texture asset [COMMUNITY: https://forums.unrealengine.com/t/normal-maps-baked-in-blender-are-incorrectly-rendered/291743]. Unity and Godot are OpenGL (Y+). **UE is DirectX (Y−).**
- **Tangent basis:** Blender bakes with **MikkTSpace** on the triangulated low poly. UE uses MikkTSpace by default (*Use MikkTSpace Tangent Space* in Build Settings). Keep it on and export tangents (FBX *Tangent Space*) or let UE compute MikkTSpace. Mismatch = seams [COMMUNITY].
- **Margin:** Type **Adjacent Faces** (better across seams) or Extend. Size **16 px @2K**.
- **Color/format:** Normal/roughness/AO/ORM images are **Non-Color**. Base color is sRGB. Save normals as 16-bit PNG/TGA/EXR, or 8-bit for final. UE: normal → compression *Normalmap* (BC5). Packed ORM → **uncheck sRGB**, compression *Masks* [COMMUNITY; one report had a 16-bit Blender normal display oddly in UE: https://forums.unrealengine.com/t/normal-maps-from-blender-not-working-correct/305072/6]. Do **not** "Save as Render" for data maps, because it applies the view transform (AgX/Filmic) [UNCERTAIN; safe practice].
- Samples: Normal/Position/UV need ~1–16 samples. AO needs 64–256 plus denoise off for bakes (denoising is not applied to bakes anyway [UNCERTAIN]). GPU bake works.
- **Low-poly prep:** smooth shaded, triangulated, hard edges only at UV seams, applied transforms, the same object origin space as the high poly (Selected-to-Active works in world space, so the objects need not share origins).

**Maps Blender lacks or does poorly:**
- **Curvature**: no native bake type. Workarounds: generate it in Substance Painter or Designer from the normal map, bake the *Pointiness* attribute (vertex-resolution only) or a Geometry Nodes edge-angle → color attribute, or use the Bevel shader node AO trick [COMMUNITY].
- **ID maps:** bake Emit or Diffuse (Color only) from per-material flat colors.
- **Thickness:** bake AO on inverted normals [COMMUNITY].
- No native **bake groups / name matching** (`_high`/`_low`), no skew or offset painting, no live preview. Add-ons: SimpleBake, Bake Wrangler, EZ Baker [COMMUNITY/UNCERTAIN on current versions].

**Common bake failures:**
- Black bake: no active image node, image node not selected in one of the materials, the low-poly material uses an image that is also being sampled (circular), extrusion too small so rays start inside the high poly, the high poly has flipped normals, or Max Ray Distance is too small. Also check that the bake is not from hidden/disabled objects.
- Skew (wavy details on flat areas): add support loops on the low poly, use a cage, or move to Marmoset for skew painting.
- Seam lines: the hard edge is not split in UV, the margin is too small, tangent or triangulation mismatches the engine, or the normal map is set to sRGB.
- Back-face hits when Selected-to-Active: a long-standing Cycles behavior [https://developer.blender.org/T74553].

**When to use Blender vs. others:**
- **Blender is fine** for single props, mid-poly or WN assets that only need AO/ID, prototypes, vertex-color AO, and Multires sculpt → normal.
- **Marmoset Toolbag**: many-part assets (bake groups, auto name matching), skew/offset painting, fast iteration, MikkTSpace/UE presets.
- **Substance 3D Painter**: when texturing happens there anyway. It bakes curvature, thickness, position, and ID in one pass and has UE presets ("DirectX" normal format).
- xNormal: legacy only.

---

## 4. Rigging and animation for UE

### 4.1 Armature setup rules
- **Single root bone** at the top of the hierarchy, at the world origin, marked **Deform** (or having deform children: *Only Deform Bones* also keeps non-deform parents of deform bones [tooltip, COMMUNITY]). Otherwise UE errors with "Multiple roots are found in the bone hierarchy".
- **Bendy bones (B-Bone segments) do not export to FBX or game engines.** Set segments to 1 on the deform skeleton, or bake to a chain of real bones. Constraints, drivers, and IK export only as **baked keys** (Bake Animation) [DOC FBX notes: constraints exported as keyframes].
- **Armature object name**: UE's FBX importer special-cases a root node named exactly **"Armature"** and **strips it** (no extra root bone). With any other name, the armature object becomes an **extra root bone** above your root [COMMUNITY: https://forums.unrealengine.com/t/how-to-import-rigged-model-from-blender-to-unreal-engine-with-armature-root-bone/742089, https://forums.unrealengine.com/t/fix-for-blender-exported-fbx-skeletal-mesh-with-extra-root-bone/78467]. Two strategies:
  1. Name the object `Armature` and keep a real `root` bone. This is the classic setup. Known side effects: bone-local translations ×0.01 under Unit Scale 1.0 in UE 5.4, and "Imported bone transform is different" warnings, so pair it with Unit Scale 0.01.
  2. Name the object `root`, have **no** root bone, and let the armature node become the root (some ARP/custom setups).
  - **Note:** some guides, such as Hyperdense, say "rename it from Armature". That contradicts the mechanism above, so test in the target UE version [UNCERTAIN; conflicting sources].
- Object-level animation on the armature object is **lost** when the node is stripped, so root motion must live on the root **bone** [COMMUNITY].
- **Bone axes:** Blender bones point along local +Y, while FBX/Maya convention is +X. The FBX exporter's *Primary/Secondary Bone Axis* (default **Y / X**) only changes the bone orientation written to the file. Skinning and animation still match [DOC FBX notes].
  - For UE IK Retargeter workflows the default is fine.
  - To **match UE Mannequin bone orientations** (sharing the Epic skeleton, reusing Epic anims without retargeting), use an add-on that rebuilds rolls ("UE Rolls" in Uefy, ARP's Mannequin mode).
  - One report: Primary **Z**, Secondary **X**, -Y Forward, Z Up → zero-rotation root in UE (default gives a 90° X rotation on the root) [COMMUNITY single report: https://forums.unrealengine.com/t/tutorial-skeletal-mesh-blender-to-unreal-engine-scale-and-bone-rotation/1414234].
  - **Keep the bone axis identical between mesh and animation exports.**
- **Round-tripping the UE mannequin:** import the FBX **without** *Automatic Bone Orientation* (the new 4.5/5.0 C++ importer drops that option [DOC 4.5 pipeline]). Reorienting rest bones changes the skeleton, and the anims then don't fit Epic's skeleton.

### 4.2 Rig generators → UE

| Tool | Cost | Approach | Notes |
|---|---|---|---|
| **Rigify** (built in) | free | Control rig + DEF bones | The DEF hierarchy is **not** a clean single-root chain (DEF bones parented through ORG/MCH, B-Bone segments, `root` is non-deform). Needs extraction or baking to a game skeleton [COMMUNITY] |
| **Game Rig Tools** (CGDive / BlenderBoi) | pay-what-you-want | Generates a clean deform rig from a control rig and bakes actions ("Action Bakery") | itch.io lists builds up to Blender **4.1**. Check 4.2+/5.x support [COMMUNITY: https://cgdive.itch.io/game-rig-tools, https://game-rig-tools-documentation.readthedocs.io/en/latest/pages/Addon_Overview.html] |
| **Uefy** | free / paid Pro | Rigify metarig with UE Mannequin names and rolls | "UE Rolls" export matches the UE5 Mannequin. Mostly UE4-era threads, so check 5.x [COMMUNITY: https://forums.unrealengine.com/t/uefy-2-0-pro-edition-make-blenders-rigify-rigs-compatible-with-ue5-also-has-a-free-version/120782] |
| **Auto-Rig Pro** | ~$25–50 | Own rig + **Game Engine Export** (Mannequin hierarchy and axes, A-pose match, Humanoid/Universal) + Remap (retarget) | The most turnkey for UE. Its own FBX exporter handles scale, root, and leaf bones [COMMUNITY: https://superhivemarket.com/products/auto-rig-pro] |
| **Send to Unreal + UE to Rigify** (Epic BlenderTools, community fork) | free | Send2UE: one-click export over UE Remote Execution. UE2Rigify: drive Mannequin anims with Rigify controls | Epic no longer maintains it. Maintained by JoshQuake/poly-hammer. Releases confirmed **through Blender 4.4** [https://www.github.com/EpicGamesExt/BlenderTools/releases, https://github.com/poly-hammer/BlenderTools]. A community **Blender 5 repair of UE to Rigify** exists [https://blenderartists.org/t/free-open-source-ue-to-rigify-blender-5-compatibility-repair/1655689] |

- **Blender 5.0 removed the legacy `Action.fcurves` API.** F-curves are now accessed via layers → strips → channelbags per slot, which **breaks older rigging and export add-ons** (UE to Rigify needed a repair for exactly this) [COMMUNITY + DOC 4.4 slotted actions: https://developer.blender.org/docs/release_notes/4.4/animation_rigging/]. Verify every add-on's 5.x support.

### 4.3 Root motion
- Animate the **root bone** (in a Rigify control-rig workflow, key the root control and bake it to DEF/root). Don't animate the armature object.
- In UE: Anim Sequence → **Enable Root Motion**, and the Anim BP Root Motion Mode. The root must be the top bone [COMMUNITY: https://forums.unrealengine.com/t/need-help-ue5-root-motion-not-working-when-importing-fbx/2120678].
- Watch for **duplicated root motion** when both control and deform mechanisms are baked (the fix in the UE to Rigify Blender-5 repair).

### 4.4 Slotted actions (4.4+) and the 5.0 impact on export
- 4.4 introduced **slotted Actions**: one Action can animate several IDs (e.g. armature object + shape keys), with one slot per ID. 4.3 and older see only the first slot. The legacy F-curve API acts on the first slot ("Legacy Slot") [DOC: https://developer.blender.org/docs/release_notes/4.4/animation_rigging/].
- **FBX exporter (5.x source)** [CODE: `scripts/addons_core/io_scene_fbx/export_fbx_bin.py`]:
  - With **All Actions** on, for each object it loops over *all* `bpy.data.actions`. For each one, `find_validate_action_slot` picks the **first non-empty channelbag whose F-curves all resolve on that object**. *All* paths must be valid or the action is skipped. The object's currently assigned action keeps its assigned slot.
  - **NLA Strips** mode ignores slots, removes the active action temporarily ("it overwrites strips actions otherwise"), and exports each unmuted strip as its own take.
  - The global "scene" take is written **only when both NLA Strips and All Actions are off**.
  - Practical consequences: (1) stray actions from other rigs or props are filtered only by path validity. Actions with identical bone names (e.g. two rigs sharing names) **leak across objects**. (2) Actions that contain a single invalid F-curve (deleted bone) are **silently skipped**. Clean them with *Clean Channels* / delete orphan F-curves.
  - A Blender dev in the 4.4 feedback thread suspected the FBX add-on "still only uses the first slot". Multi-slot actions (armature + shape-key slot) may not export both [UNCERTAIN: https://devtalk.blender.org/t/blender-4-4-slotted-actions-feedback/38906?page=3].
- **FBX importer (5.0 default C++/ufbx):** each FBX take → one layered Action with animated objects on slots. The legacy Python importer names every slot "Slot" (5.0) [DOC: https://developer.blender.org/docs/release_notes/5.0/pipeline_io/, https://developer.blender.org/docs/release_notes/4.5/pipeline_assets_io/].
- **glTF exporter** fully manages slotted actions since 4.4 and no longer needs the NLA-track-name merge hack [DOC 4.4 pipeline].
- 5.1: "Apply to Basis" for shape keys, faster action and shape-key evaluation, and `ANIM_OT_convert_legacy_action` removed [DOC: https://developer.blender.org/docs/release_notes/5.1/animation_rigging/]. 5.2: "Only Insert Available" keying is **on by default**, so new channels won't get keyed unless they already exist. This bites when blocking anims for export [DOC: https://developer.blender.org/docs/release_notes/5.2/animation_rigging/].

### 4.5 Recommended animation export practice
- **Separate files**: the mesh with armature (no animation), then **one FBX per action** (armature only, Bake Animation on, **NLA Strips off, All Actions off**, the action active, the scene frame range = action range). In UE, import each with *Skeleton = existing* [COMMUNITY Hyperdense, https://forums.unrealengine.com/t/exporting-fbx-from-blender-and-simple-animation-issues/2509921].
- Or All Actions in one FBX (take names become `ObjectName|ActionName`, so UE names include them [UNCERTAIN exact UE naming]). UE 5.5 changed Interchange anim naming, which **broke reimport of anims imported in 5.4** [COMMUNITY: https://forums.unrealengine.com/t/unreal-engine-fbx-animations-import-with-wrong-names-after-update-from-5-4-4-to-5-5-reimporting-completely-broken/2132890].
- Bake settings: **Key All Bones on**, **Force Start/End Keying on**, Sampling Rate 1.0, **Simplify 0.0** (default 1.0 reduces keys and can cause foot sliding or jitter [UNCERTAIN default; check the UI]). Match scene FPS to the UE project.
- If anims don't update on reimport, delete and reimport (UE-71260 class of issues) [COMMUNITY].

### 4.6 Shape keys → morph targets
- FBX exports shape keys as blend shapes. UE: *Import Morph Targets* on. **5.1 FBX also writes shape-key normals** when normals export, which helps engines that otherwise recompute (Unity especially) [DOC: https://developer.blender.org/docs/release_notes/5.1/pipeline_io/]. The exporter has explicit Unity workarounds for zero-normal shapes [CODE].
- **Shape keys and Apply Modifiers conflict:** with *Apply Modifiers* on and topology-changing modifiers in the stack, shape keys are dropped. Apply modifiers manually first (add-ons such as SKkeeper or "Apply modifier with shape keys"), or disable non-Armature modifiers [COMMUNITY Hyperdense: "applied modifiers and shape keys can't coexist"; exact exporter behavior UNCERTAIN].
- The FBX manual page claims "the exporter doesn't write vertex shape keys yet". That is **stale**, because shape keys do export [DOC page outdated vs CODE].
- Morph normals on LOD0 vs imported LODs: an open UE 5.5 issue [COMMUNITY: https://forums.unrealengine.com/t/morph-target-normal-tangent-deformation-works-on-imported-lods-but-not-on-lod0/2688688].

---

## 5. Export

### 5.1 FBX exporter settings (Blender → UE). The FBX exporter is still the Python add-on and writes **FBX 7.4 binary**. UE's SDK is 2020.2.
Sources: [DOC: https://docs.blender.org/manual/en/5.0/addons/import_export/scene_fbx.html, https://docs.blender.org/manual/en/dev/files/import_export/fbx_legacy.html], [COMMUNITY Hyperdense]

| Section | Static mesh | Skeletal mesh | Animation-only |
|---|---|---|---|
| Include | Selected Objects ✓, Object Types: **Mesh** (+Empty for SOCKET_/LOD group) | Armature + Mesh | Armature |
| Custom Properties | off (on if you use LodGroup/metadata) | off | off |
| Transform: Scale | 1.0 | 1.0 | 1.0 |
| Apply Scalings | **FBX Units Scale** | **FBX Units Scale** | same as mesh |
| Forward / Up | defaults **-Z / Y** or **-Y / Z**. Both work, but **be consistent per project** | same | same |
| Apply Unit | ✓ | ✓ | ✓ |
| Use Space Transform | ✓ | ✓ | ✓ |
| Apply Transform (experimental) | optional | **✗** | ✗ |
| Smoothing | **Face** (UE-friendly) or **Normals Only** with custom normals (see §7) | Face | — |
| Export Subdivision Surface | ✗ | ✗ | — |
| Apply Modifiers | ✓ (Armature excluded) | ✓, but ✗ if you need shape keys | — |
| Loose Edges | ✗ | ✗ | — |
| Triangulate Faces | ✓ if baked normals (match bake) or leave to UE | same | — |
| Tangent Space | ✓ (needs tris/quads, no n-gons) | ✓ | — |
| Vertex Colors | sRGB or Linear (match the UE material) | | |
| Primary/Secondary Bone Axis | — | **Y / X** (default), or Z/X (see §4.1) | same as mesh |
| Armature FBXNode Type | — | Null | Null |
| Only Deform Bones | — | ✓ | ✓ |
| **Add Leaf Bones** | — | **✗ (default is ✓!)** | ✗ |
| Bake Animation | ✗ | ✗ (mesh file) | ✓ |
| Key All Bones / NLA / All Actions / Force Start-End | — | — | ✓ / ✗ / ✗ / ✓ |
| Path Mode | Copy + Embed (optional) | | |

- **Save operator presets** (e.g. `UE_Static`, `UE_Skeletal`, `UE_Anim`).
- 4.2+ **Collection Exporters** store per-collection export settings in the .blend, allow multiple exporters per collection, and *File > Export All Collections* [DOC: https://developer.blender.org/docs/release_notes/4.2/pipeline_assets_io/]. This is ideal for game asset batches.
- 4.5 added a smoothing mode that writes **bit-flag smoothgroups alongside normals and sharps** [DOC 4.5 pipeline].
- 4.1: normals are exported as vertex normals when the domain is POINT and use the `IndexToDirect` reference mode. Old FBX importers don't read those custom normals [DOC: https://developer.blender.org/docs/release_notes/4.1/pipeline_assets_io/]. **FACE-domain normals are exported as corner normals** (fix for UE broken shading, PR #105150, Feb 2024) [COMMUNITY: https://projects.blender.org/blender/blender-addons/pulls/105150, issue #117470].
- 5.1: shape-key normals are exported [DOC].
- FBX limitations [DOC]: **no armature instancing**, instanced objects are written with their own copied data, constraints are baked, and NURBS/text/metaballs are converted to mesh.

### 5.2 Collision, sockets, LODs (UE naming) [DOC Epic static pipeline]
- `UBX_<RenderMesh>_##` box (don't deform verts), `UCP_` capsule (~8 segments), `USP_` sphere (~8 segments), **`UCX_` any closed convex hull** (preferred). Extra pieces get `_00`, `_01`… The name **must match the render mesh name exactly**, so watch Blender's `.001` suffixes. Leave gaps between hulls. **UBX/USP fail on non-uniformly scaled meshes.**
- Legacy importer: **only the first mesh's custom collision is imported** when several meshes in one FBX have collision. **One asset per FBX.** UE import: *Import Collisions* (and "One Convex Hull per UCX" to stop splitting). UE 5.5 Interchange bug: UCX renamed or broken (reported for Maya, UE-248981) [https://issues.unrealengine.com/issue/UE-248981]. Objects not detected → parent UCX to the render mesh [COMMUNITY].
- **Sockets:** an Empty named `SOCKET_<RenderMesh>_##`. **Only one render mesh with sockets per FBX** [DOC Epic]. Interchange support for this convention: UNCERTAIN, so test.
- **LODs:** an Empty named `LOD_<Name>` with custom property **`fbx_type = "LodGroup"`** (enable FBX *Custom Properties*). Parent LOD meshes in order, LOD0 parented **last** (parent order matters). Then UE *Import Mesh LODs* [COMMUNITY/UNCERTAIN, with reports of LOD0/LOD1 order swapped: https://blenderartists.org/t/fbx-lod-ue4-export-is-it-possible-at-all/1220047, https://forums.unrealengine.com/t/blender-2-80-and-exporting-static-mesh-with-lods-how/130391]. Alternatives: import LODs one by one in the Static Mesh Editor, use UE auto-LOD / Nanite, or Send2UE's LOD naming. All LODs must share the pivot and be aligned [DOC Epic].

### 5.3 glTF 2.0 exporter (Blender core since 4.2)
- Use **.glb**, +Y Up ✓, Apply Modifiers ✓, UVs/Normals ✓, Tangents optional, Materials Export, Images Automatic. Leave **Draco/meshopt compression off** for the UE editor import [UNCERTAIN whether UE Interchange decodes them]. 5.2 added `EXT/KHR_meshopt_compression`, iridescence, dispersion, point clouds, and KTX2 (5.3) [DOC 5.2/5.3 pipeline].
- Animation mode: Actions (slot-aware since 4.4), Active Actions merged, or NLA Tracks. Options: "Deformation bones only", skinning, shape keys.
- Pros: **split normals preserved exactly** (no smoothing-group ambiguity; one UE user fixed normals and tangents by switching to GLB [COMMUNITY: https://forums.unrealengine.com/t/how-to-preserve-normals-and-tangents-in-ue5-from-blender/2337520]), meters with automatic conversion, PBR metal/rough materials map, no "Armature node" hack.
- Cons: **no UCX/SOCKET/LOD conventions**, and materials only cover Principled BSDF → metal/rough (+unlit and KHR extensions). The UE material is rebuilt anyway.
- UE 5.8 skinned glTF changes, see Gotchas. glTF "Import Materials" bug UE-273001 was fixed in 5.6 [COMMUNITY Epic staff].

### 5.4 USD
- Blender USD export: armatures and shape keys (4.1), triangulate, up axis, xform op convention, rename active UV → `st` (4.2), Units / **Meters Per Unit** (4.4), MaterialX as OpenPBR (4.5), indexed UVs + `get_prim_map` hook (5.1), color-space tagging (5.2), and USD importer as a Collection importer (5.3) [DOC release notes 4.1–5.3].
- UE: enable the **USD Importer** plugin, then the **USD Stage** window → *Actions > Import* converts to native assets [COMMUNITY: https://jsabbott.artstation.com/blog/PQeVO/tutorial-blender-to-ue5-workflow-using-usd]. Materials can go missing if the material prim isn't under the default prim [COMMUNITY Omniverse].
- Best for layout or set dressing and scene interchange. FBX is still more battle-tested for skeletal assets [UNCERTAIN/opinion].

### 5.5 Datasmith / Send to Unreal / bridges
- **No official Epic Datasmith exporter for Blender.** There is a community `blender-datasmith-export` (0xafbf), status unclear. Epic suggests FBX/glTF/USD [COMMUNITY: https://forums.unrealengine.com/t/datasmith-for-blender/258888].
- **Send to Unreal** (send2ue) needs UE plugins *Python Editor Script Plugin* + **Remote Execution** enabled in Project Settings. It uses collections (Export collection), applies UE naming for collision and LODs, and handles scale automatically [COMMUNITY; details of 5.x support UNCERTAIN].
- Paid alternatives: "Unreal Engine Bridge" / "Game Engine Bridges" (Superhive), Blender To Unreal Live Link, PROTO Game Asset Tools (5.0-ready, expects armature-named action slots) [https://blenderartists.org/t/proto-game-asset-tools-optimized-for-unreal-unity-and-godot/1562703].
- **Epic's Fab Blender plugin** v0.2.15 fails to install on Blender 4.0–5.0 (bug report) [https://forums.unrealengine.com/t/bug-fab-blender-plugin-v0-2-15-fails-to-install-on-blender-4-0-5-0/2698776].

### 5.6 Materials don't transfer (expect to rebuild in UE)
- FBX carries only a legacy Phong/Lambert-ish material. UE reads **Base Color and Normal** reliably, Specular is imported but not connected, and AO etc. are often dropped [DOC Epic static pipeline].
- Blender's FBX writer reads **Principled BSDF** inputs only: base color/roughness/metal/alpha **when a texture or value is plugged directly**. A normal map must go through a Normal Map node. Procedurals, Math/Mix/ColorRamp, Emission, SSS, and coat are lost. A Value node feeding Roughness may export as 1.0 [COMMUNITY Hyperdense].
- Practice: bake to textures. Use one UE **master material + Material Instances** (ORM packed: R=AO, G=Roughness, B=Metallic). Interchange *Material Search Location* lets FBX material slots bind to existing materials by name. Keep the material slot order stable (character body = slot 0) [DOC Epic].

---

## 6. Geometry Nodes, texture paint, Grease Pencil

- **Uses for game art:** procedural props (cables/pipes via Curve to Mesh, 5.0 **Curve to Tube** modifier with UVs), fences/railings/stairs kits, rock and debris variation, trim-sheet UV assignment (UV Unwrap node, Store Named Attribute "UVMap"), vertex-color masks (AO/edge wear via edge angle → color attribute), and scattering for **baked** set dressing [COMMUNITY]. 5.0 ships GN-based modifiers: **Array (new), Scatter on Surface, Instance on Elements, Randomize Instances, Curve to Tube, Geometry Input** [DOC: https://developer.blender.org/docs/release_notes/5.0/modeling/].
- **Before export:** instances must become real geometry. Use the *Realize Instances* node at the end of the tree, then *Object > Apply > Visual Geometry to Mesh* / *Convert > Mesh*. Or *Make Instances Real* (Ctrl+A), but delete the GN modifier on the result, or the geometry doubles [COMMUNITY: https://developer.blender.org/T93903].
  - Known issues: materials on GN instances missing in FBX ([#95102](https://projects.blender.org/blender/blender-addons/issues/95102)), UV loss after realizing in older versions, and the realize step dropping autosmooth normal data ([#107376](https://projects.blender.org/blender/blender/issues/107376), pre-4.1). glTF exports instances as full geometry ([#96517](https://projects.blender.org/blender/blender-addons/issues/96517)).
  - UV maps created in GN must be stored as **2D Vector on Face Corner**, or exporters won't treat them as UV [COMMUNITY/UNCERTAIN].
- **Bake node (4.1+)** and simulation bake freeze expensive GN results inside the .blend (a non-destructive cache). Export still needs the evaluated mesh (Apply Modifiers does this).
- 5.2 compat: GN tool assets must be re-saved, Compare/Random Value socket IDs changed, and the Python access to GN modifier props changed. **Scripts that set GN inputs (e.g. `mod["Input_2"]`) need review** [DOC 5.2].
- **For engine-side scattering**, prefer exporting the hero meshes only and scattering with **UE PCG/Foliage**. Export transforms via script or CSV if you need Blender-authored layouts [COMMUNITY/opinion].
- **Texture painting:** fine for masks, vertex colors (Color Attributes), touch-ups, and hand-painted stylized assets. Production PBR texturing is usually Substance 3D Painter, Mari, or ArmorPaint.
- **Grease Pencil (v3 since 4.3):** low relevance to engine assets. Uses: concept/paintover, annotations, 2D VFX flipbook rendering, and storyboards.

---

## 7. GOTCHAS and KNOWN BUGS (Blender ↔ UE pipeline)

| # | Symptom | Cause / Fix | Version notes / source |
|---|---|---|---|
| 1 | Mesh imports **×100 or ×0.01**, actor Scale 100 | Apply Scalings mismatch. Use FBX Units Scale + Apply Unit. Skeletal: Unit Scale 0.01. Check Interchange *Offset Uniform Scale* | [COMMUNITY Hyperdense], [T51704](https://developer.blender.org/T51704) |
| 2 | **Root bone scale 100**, child bones 0.01, physics asset extents in meters | Unit Scale 1.0 with a skeletal mesh. Switch to Unit Scale 0.01 (applied) | [Forum](https://forums.unrealengine.com/t/root-bone-is-scaled-by-x100/484622), [physics asset](https://forums.unrealengine.com/t/physics-asset-blender-scale-issue/2737647). UE 5.5.2 fix claimed [UNCERTAIN] |
| 3 | **Extra root bone** named after the armature object | UE strips the node only if it is named "Armature". Rename it, or adopt the object-as-root strategy | [Forum](https://forums.unrealengine.com/t/fix-for-blender-exported-fbx-skeletal-mesh-with-extra-root-bone/78467) |
| 4 | **`_end` bones** in the UE skeleton | *Add Leaf Bones* is on by default. Turn it off | [CODE: `fbx_generate_leaf_bones`] |
| 5 | Bones look rotated 90°, Mannequin anims don't fit | Blender Y-bone vs FBX X-bone. Primary/Secondary axis, or ARP/Uefy UE rolls. Don't use Automatic Bone Orientation on import | [DOC FBX notes], [forum](https://forums.unrealengine.com/t/tutorial-skeletal-mesh-blender-to-unreal-engine-scale-and-bone-rotation/1414234) |
| 6 | "Multiple roots found" | Two top-level bones, or the root not exported (non-deform with *Only Deform*) | [Forum](https://forums.unrealengine.com/t/multiple-roots-are-found-in-the-bone-hierarchy-we-only-support-single-root-bone-blender/295475) |
| 7 | **Wrong shading in UE 5.4+ but fine in Blender** | Interchange static mesh default **Recompute Normals = on** (Epic reused the skeletal default). Duplicate the pipeline asset (Show Engine Content), turn Recompute Normals off, and set it as the Custom Default Assets Pipeline. Reimport keeps the old pipeline per asset | [Forum + Epic reply](https://forums.unrealengine.com/t/ue-5-5-interchange-throws-away-imported-mesh-normals-really-bad-default/2313203) (still in 5.5.4). 5.6+ status [UNCERTAIN] |
| 8 | "**No smoothing group information**" warning | Smoothing = Normals Only (no SG). Set Smoothing = **Face** (UE-friendly), or ignore it if importing normals. 4.5+ bit-flag smoothgroup option | [#104434](https://projects.blender.org/blender/blender-addons/issues/104434), [DOC 4.5] |
| 9 | Faceted or broken normals in UE from **4.1** FBX | Face-domain normals written as face normals, which UE doesn't support. Fixed: exported as corner normals (Feb 2024, 4.1 release) | [#117470](https://projects.blender.org/blender/blender/issues/117470), [PR #105150](https://projects.blender.org/blender/blender-addons/pulls/105150) |
| 10 | Normal map looks inverted (dents pop out) | Blender = OpenGL Y+, UE = DirectX Y−. **Flip Green Channel** on the UE texture, or bake with G = −Y | [Forum](https://forums.unrealengine.com/t/normal-maps-baked-in-blender-are-incorrectly-rendered/291743) |
| 11 | Seams or "X" shading with baked normals | Triangulation or tangent mismatch. Triangulate before baking, export tangents, MikkTSpace on in UE, and import normals+tangents | [Forum](https://forums.unrealengine.com/t/fbx-importer-tangents-import-problem/1280666) |
| 12 | Export error with Tangent Space | N-gons. Triangulate or remove n-gons | [COMMUNITY] |
| 13 | Animation missing or blank | NLA/All Actions combos. For a single action: both off, action active. All Actions skips actions with *any* unresolved F-curve path. Binary FBX historically dropped actions | [CODE], [#40040](https://projects.blender.org/blender/blender-addons/issues/40040), [#56624](https://projects.blender.org/blender/blender/issues/56624), [#72995](https://projects.blender.org/blender/blender-addons/issues/72995) |
| 14 | Actions from other characters appear in the export | All Actions tests every action in the file against each object by path validity | [CODE] |
| 15 | Multi-slot action (armature + shape keys) exports only part | FBX likely uses one slot per object/action. Use separate actions or the glTF exporter | [UNCERTAIN devtalk 4.4](https://devtalk.blender.org/t/blender-4-4-slotted-actions-feedback/38906?page=3) |
| 16 | Add-on errors in Blender 5.0+ (`Action.fcurves`) | The legacy Action API was removed in 5.0. Update add-ons (Send2UE, UE to Rigify, Game Rig Tools, old ARP) | [BA thread](https://blenderartists.org/t/free-open-source-ue-to-rigify-blender-5-compatibility-repair/1655689) |
| 17 | Shape keys missing | Apply Modifiers with non-armature modifiers. Apply modifiers first or disable them | [COMMUNITY] |
| 18 | Modifiers not applied (bevel, mirror, WN missing in UE) | *Apply Modifiers* off, or a modifier disabled in viewport/render. The exporter uses viewport-evaluated state [UNCERTAIN viewport vs render] | |
| 19 | Root motion lost | Object-level animation on the armature (stripped node) or root not top bone. Animate the root **bone** | [Forum](https://forums.unrealengine.com/t/need-help-ue5-root-motion-not-working-when-importing-fbx/2120678) |
| 20 | Bendy bones deform in Blender, stiff in UE | B-Bones are not exported. Use real bone chains | [COMMUNITY] |
| 21 | UCX not recognized | Name mismatch (`.001`), not convex/closed, multiple meshes in one file (only the first gets collision), UE 5.5 Interchange UCX bug UE-248981 | [Epic doc], [UE-248981](https://issues.unrealengine.com/issue/UE-248981) |
| 22 | LOD order swapped or LODs imported as separate meshes | Blender has no native LOD group. Use the `fbx_type=LodGroup` empty with parenting order. UEFN bug splitting LODs | [BA](https://blenderartists.org/t/fbx-lod-ue4-export-is-it-possible-at-all/1220047), [UEFN bug](https://forums.unrealengine.com/t/bug-uefn-importing-fbx-mesh-with-its-containing-lods-causes-them-to-be-split-as-individual-meshes-lods-not-assigned-and-cant-be-added-to-sm/2842602) |
| 23 | **UE 5.8**: skinned glTF splits into several Skeletal Meshes | The new glTF pipeline presets default to *Do Not Combine* (intentional). Set *Combine Skeletal Meshes = Combine All That Use Same Skeleton*. `bCombineSkeletalMeshes` was removed in 5.8 | [Forum + Epic reply](https://forums.unrealengine.com/t/ue-5-8-gltf-skinned-gltf-splits-into-several-skeletal-meshes-the-shipped-gltf-pipeline-preset-ships-do-not-combine-regression-from-5-7/2740512) |
| 24 | UE 5.5 anim reimport names changed | Interchange naming change between 5.4.4 and 5.5. Reimport is broken, so reimport fresh | [Forum](https://forums.unrealengine.com/t/unreal-engine-fbx-animations-import-with-wrong-names-after-update-from-5-4-4-to-5-5-reimporting-completely-broken/2132890) |
| 25 | Need the old FBX importer behavior (timecode, custom root attrs) | CVar `Interchange.FeatureFlags.Import.FBX=false` reverts to the legacy importer | [Forum 5.6](https://forums.unrealengine.com/t/fbx-timecode-import-path-changed-in-ue5-6/2597780/3) [COMMUNITY] |
| 26 | Material values default to 1.0 in UE | A Value/Math node feeds Principled. Plug values directly, or bake | [COMMUNITY Hyperdense] |
| 27 | Mesh dark or inside-out | Negative scale applied (5.1 auto-flips on apply), flipped faces. Use Recalculate Outside | [DOC 5.1] |
| 28 | Old .blend shading changed after opening in 4.1+ | The auto-added "Auto Smooth" modifier at the end of the stack. Reorder or delete it, or use Smooth by Angle | [#116922](https://projects.blender.org/blender/blender/issues/116922) |
| 29 | FBX importer options vanished (bone axis, auto bone orientation, manual orientation) | 5.0 made the C++ ufbx importer the default. The legacy Python importer is still in the menu. Operator `bpy.ops.wm.fbx_import` | [DOC 4.5/5.0 pipeline] |
| 30 | Collada pipeline broken | **COLLADA removed in 5.0** (legacy in 4.2) | [DOC 5.0 pipeline] |
| 31 | Animations missing keys in UE (skipped keyframes) | Key reduction (Simplify) plus UE import resampling. Simplify 0, Force Start/End, match FPS | [Forum](https://forums.unrealengine.com/t/unreal-engine-5-skips-some-bone-animation-keyframes-fbx-file-exported-from-blender/2681716) [UNCERTAIN cause] |
| 32 | glTF Import Materials ignored in UE 5.5 | UE-273001, fixed in 5.6 | [Epic reply](https://forums.unrealengine.com/t/ue-5-5-interchange-throws-away-imported-mesh-normals-really-bad-default/2313203) |
| 33 | 5.0 Python FBX export error `'ExportFBX' object has no attribute 'use_space_transform'` | Seen in a distro-packaged Blender 5.0 (Fedora). Duplicate or packaging issue. Use official builds | [Red Hat bug](https://bugzilla.redhat.com/show_bug.cgi?id=2452307) [UNCERTAIN] |
| 34 | 2.49-era animation data no longer loads | 5.0 dropped it. Open and save in 4.5 first | [DOC 5.0 anim] |
| 35 | Hidden bones/selection differ per instance (5.0) | Bone hide/select moved to pose bones. F-curves on hide need `anim.version_bone_hide_property` | [DOC 5.0 anim] |

---

## 8. Quick recipes (for the skill)

**Static prop → UE 5.5+ (FBX):** apply transforms, origin at base, triangulate (Keep Normals), UV0 textures + UV1 lightmap (optional), `UCX_<name>_00` children, FBX preset (Face smoothing, FBX Units Scale, Tangent Space, Apply Modifiers), one asset per file. In UE: a custom Interchange pipeline with Recompute Normals OFF, Import Collisions ON, normal texture Flip Green.

**Character → UE:** Unit Scale 0.01 (or a tested 1.0 workflow), single deform root at the origin, armature object named per the chosen strategy, no B-Bones on the deform rig, FBX (Add Leaf Bones OFF, Only Deform ON, Y/X axes or UE rolls via ARP/Uefy), mesh FBX without anim, then one FBX per action (Bake, NLA/All Actions OFF, Simplify 0). In UE: import the mesh, then anims onto the existing Skeleton, and IK Retargeter to Manny if needed.

**Engine-agnostic (Godot/Unity/web):** glTF .glb (+Y up, Apply Modifiers, Actions mode). Normal maps stay OpenGL for Unity/Godot.

**Python one-liners (5.x):**
```python
bpy.ops.object.shade_auto_smooth(angle=math.radians(30))           # 4.2+
bpy.ops.export_scene.fbx(filepath=p, use_selection=True, apply_scale_options='FBX_SCALE_UNITS',
    mesh_smooth_type='FACE', use_tspace=True, add_leaf_bones=False, use_armature_deform_only=True,
    bake_anim=True, bake_anim_use_nla_strips=False, bake_anim_use_all_actions=False,
    bake_anim_force_startend_keying=True, bake_anim_simplify_factor=0.0)
bpy.ops.export_scene.gltf(filepath=p, export_format='GLB', use_selection=True, export_apply=True)
bpy.ops.wm.fbx_import(filepath=p)   # new C++ importer (5.0 default); legacy: bpy.ops.import_scene.fbx
```
(Parameter names are from the long-standing FBX operator API. Verify them against the installed version with `bpy.ops.export_scene.fbx.get_rna_type().properties.keys()`.)

---

## Key sources
- Blender release notes: 4.1 modeling/IO, 4.2 modeling/IO, 4.3 modeling, 4.4 anim/IO, 4.5 modeling/IO, 5.0 IO/anim/modeling, 5.1 IO/modeling/anim, 5.2 IO/modeling/anim, 5.3 IO: https://developer.blender.org/docs/release_notes/
- Blender manual: FBX https://docs.blender.org/manual/en/5.0/addons/import_export/scene_fbx.html, baking https://docs.blender.org/manual/en/latest/render/cycles/baking.html, glTF https://docs.blender.org/manual/en/5.1/addons/import_export/scene_gltf2.html
- FBX exporter source: https://projects.blender.org/blender/blender/src/branch/main/scripts/addons_core/io_scene_fbx/export_fbx_bin.py
- Epic: static pipeline https://dev.epicgames.com/documentation/en-us/unreal-engine/fbx-static-mesh-pipeline-in-unreal-engine, skeletal pipeline https://dev.epicgames.com/documentation/en-us/unreal-engine/fbx-skeletal-mesh-pipeline-in-unreal-engine, LODs https://dev.epicgames.com/documentation/en-us/unreal-engine/importing-static-mesh-lods-using-fbx-in-unreal-engine, glTF import https://dev.epicgames.com/documentation/en-us/unreal-engine/importing-gltf-files-into-unreal-engine, FBX options https://dev.epicgames.com/documentation/unreal-engine/fbx-import-options-reference-in-unreal-engine
- Community guide (UE 5.6 + Blender 4.x): https://sarahhyperdense.substack.com/p/blender-to-ue5-the-complete-export
