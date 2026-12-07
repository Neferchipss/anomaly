# 01 — Blender Python API, Automation & Agent-Driving (Blender 3.0 → 5.3)

> File map for cross-references in this doc: **01** = `python-api-versions.md`, **02** = `game-pipeline-ue5.md`, **03** = `lookdev-rendering.md`, **04** = `archviz.md` (Part A) + `addon-tooldev.md` (Part B), **05** = `modeling.md`; helper scripts (`mlib.py`, `compat.py`) live in `~/.claude/skills/blender/scripts/`. Research-time scratch paths (`scratch_py/...`) are historical; the tested scripts there are kept in `~/blender-skill-research/scratch_py/`.

**Contents:** 0. Staying current (read first) · 1. Version map 3.0 → 5.1 (branch on `bpy.app.version`) · 2. bpy fundamentals · 3. Headless / CLI · 4. Driving a live Blender from an agent · 5. Python environment & pip · 6. Extensions / add-on development (4.2+) · 7. TOP scripting gotchas (with fixes) · 8. Common snippets verified on 5.1 · 9. Version-compat shim (verified on 5.1; logic per release notes for older) · Sources

Research slice for a Claude Code Blender skill. Target: **Blender 5.1** (local install 5.1.1, Python 3.13.9, numpy 2.3.4); scripts must also degrade gracefully on 4.2/4.5 LTS and 3.x.

Legend: **[verified 5.1]** = run locally on 5.1.1 headless (`-b --factory-startup`); scripts in (local research scripts, not included) (`probe1-6.py`, `compat.py`). **[docs]** = from official docs/release notes. **[uncertain]** = memory or third-party, not confirmed.

---

## 0. Staying current (read first)

- Per-release notes, Python API page: `https://developer.blender.org/docs/release_notes/<X.Y>/python_api/` (e.g. `/5.1/python_api/`). Also `/animation_rigging/`, `/eevee/`, `/cycles/`, `/core/`, `/pipeline_assets_io/` siblings.
- Auto-generated API diff per version: `https://docs.blender.org/api/<X.Y>/change_log.html` (lists every added/removed/renamed RNA member between versions — the best mechanical migration check).
- Versioned API reference: `https://docs.blender.org/api/<X.Y>/` (`current` = latest stable). Manual: `https://docs.blender.org/manual/en/<X.Y>/`.
- Introspect in the running build instead of trusting memory: `hasattr(bpy.types.X, "prop")`, `bpy.types.X.bl_rna.properties.keys()`, `[e.identifier for e in bpy.types.RenderSettings.bl_rna.properties['engine'].enum_items]` (note: dynamic enums such as engine/compute_device_type may list only static items — try assigning instead) [verified 5.1].
- Version checks: `bpy.app.version` (tuple, e.g. `(5, 1, 1)`), `bpy.app.version_string`, `bpy.app.version_file` (file-format subversion, for fine-grained versioning).
- Deprecated APIs in 5.x emit Python `DeprecationWarning` (e.g. `'Material.use_nodes' is expected to be removed in Blender 6.0`) on stderr [verified 5.1] — grep logs for `DeprecationWarning` to catch pending breakage.

---

## 1. Version map 3.0 → 5.1 (branch on `bpy.app.version`)

### Python per release
| Blender | Bundled Python | Notes |
|---|---|---|
| 3.0 | 3.9 | |
| 3.1 – 4.0 | 3.10 | 3.10 no longer implicitly converts float→int in C APIs: wrap with `int()` [docs 3.1] |
| 4.1 – 5.0 | 3.11 | VFX platform 2024 [uncertain on 4.1 exact; bpy 5.0 wheels are cp311 per PyPI] |
| 5.1 | **3.13** | [verified 5.1: 3.13.9] [docs 5.1] |

### 3.x
- **3.0**: Geometry Nodes fields system (attribute-processor nodes replaced; old 2.93 GN trees not compatible) [uncertain detail]. Asset Browser introduced. `bpy.app.binary_path_python` removed → `sys.executable`. `bl_info["wiki_url"]` → `"doc_url"`. `_RNA_UI` custom-prop UI dict removed → `id.id_properties_ui("prop").update(min=..., max=...)`. `ID.preview` may be `None` → `preview_ensure()`. `PoseBone.custom_shape_scale` → `custom_shape_scale_xyz`. `context.active_base` removed. `Object.field/collision` may be `None`. Many util funcs keyword-only. [docs](https://developer.blender.org/docs/release_notes/3.0/python_api/)
- **3.1**: Python 3.10. `Mesh.vertex_normals` / `polygon_normals` (fast contiguous arrays). `Object.children_recursive`. `Action.frame_range` vs new `curve_frame_range`. [docs](https://developer.blender.org/docs/release_notes/3.1/python_api/)
- **3.2**: **`Context.temp_override()` added; passing a context dict as first positional arg to `bpy.ops.*` deprecated** (removed in 4.0). `MeshVertex.normal` read-only. `Mesh.vertex_colors` deprecated → `Mesh.color_attributes` / `attributes` (`BYTE_COLOR`/`FLOAT_COLOR`). Keymap tweak events → `CLICK_DRAG`. New GN modifiers no longer auto-create a node tree. [docs](https://developer.blender.org/docs/release_notes/3.2/python_api/)
- **3.3**: new **Curves** object type for hair (`bpy.data.hair_curves`, type `'CURVES'`) [uncertain: introduced 3.3 for hair editing; datablock existed experimentally since 3.0]. `bpy.app.is_job_running("RENDER")`. Bake handlers. `SoundSequence.pitch` → `speed_factor`. [docs](https://developer.blender.org/docs/release_notes/3.3/python_api/)
- **3.4**: `pip install bpy` (bpy as a module on PyPI). Generic attributes `.hide_vert/.hide_edge/.hide_poly/.select_vert/.select_edge/.select_poly`, `material_index`, `.sculpt_face_set`. Render results only contain Combined by default for custom engines. Built-in node sockets can no longer be added/removed. Node names in new materials may be *translated* — never look nodes up by display name in UI-translated sessions; use `bl_idname`/type. [docs](https://developer.blender.org/docs/release_notes/3.4/python_api/)
- **3.5**: **Mesh internals → generic attributes**: positions = `position` (POINT, FLOAT_VECTOR), UVs = FLOAT2 corner attributes, `sharp_edge` attribute. `MeshUVLoop` deprecated (gone in 4.0) → `uv_layer.uv[i].vector`, `.pin`. **`bgl` deprecated** (no Metal). Registering classes that shadow built-in type names errors. User site-packages enabled by default (reverted later — see 5.1 `--python-use-user-env`). Attribute API access is faster than legacy `MeshVertex.co` style. [docs](https://developer.blender.org/docs/release_notes/3.5/python_api/)
- **3.6**: corner verts/edges → `.corner_vert`/`.corner_edge`; edges → `.edge_verts`; seams → `.uv_seam`; smooth → `sharp_face`. `Mesh.shade_flat()/shade_smooth()`. `save_post_fail`/`load_post_fail` handlers; load/save handlers receive a filepath arg. `bpy_extras.node_utils.connect_sockets()`. [docs](https://developer.blender.org/docs/release_notes/3.6/python_api/)
  - Consequence (still true in 5.1): `mesh.attributes` shows these internal dotted names [verified 5.1: `position`, `.edge_verts`, `.corner_vert`, `.corner_edge`, `.select_*`, `sharp_face`, `UVMap`]. Don't remove/rename dotted attributes.

### 4.0 (big break) — [docs](https://developer.blender.org/docs/release_notes/4.0/python_api/)
- **`bpy.ops.foo(context_dict, ...)` removed** → `with bpy.context.temp_override(**ctx): bpy.ops.foo(...)`.
- **Principled BSDF v2 socket renames**: `Subsurface`→`Subsurface Weight`; `Subsurface Color` removed (uses `Base Color`); `Specular`→`Specular IOR Level`; `Specular Tint` float→color; `Transmission`→`Transmission Weight`; `Clearcoat`→`Coat Weight` (`Clearcoat Roughness`→`Coat Roughness`, `Clearcoat Normal`→`Coat Normal`); `Sheen`→`Sheen Weight`; `Sheen Tint` now color; `Emission`→`Emission Color`. Full 5.1 list [verified 5.1]: `Base Color, Metallic, Roughness, IOR, Alpha, Normal, Weight, Diffuse Roughness, Subsurface Weight, Subsurface Radius, Subsurface Scale, Subsurface IOR, Subsurface Anisotropy, Specular IOR Level, Specular Tint, Anisotropic, Anisotropic Rotation, Tangent, Transmission Weight, Coat Weight, Coat Roughness, Coat IOR, Coat Tint, Coat Normal, Sheen Weight, Sheen Roughness, Sheen Tint, Emission Color, Emission Strength, Thin Film Thickness, Thin Film IOR` (`Diffuse Roughness` 4.3+, `Thin Film` 4.2+ [uncertain on exact versions]). **Index-based access (`inputs[17]`) is unreliable across versions — always use names.**
- Node group sockets: `tree.inputs/outputs.new()` → `tree.interface.new_socket(name, in_out='INPUT'|'OUTPUT', socket_type='NodeSocketFloat')`; iterate `tree.interface.items_tree` (filter `item.item_type=='SOCKET'`). Panels: `interface.new_panel()` [verified 5.1: `ng.interface` exists, `ng.inputs` gone].
- Armature layers & bone groups removed → **bone collections** (`arm.collections.new("name")`, `bcoll.assign(bone)`); colors via `bone.color.palette`.
- Face maps removed (→ int attribute). `MeshEdge.bevel_weight/crease` → attributes `bevel_weight_edge`, `crease_edge`, `crease_vert`. `Mesh.calc_normals` removed. `sculpt_vertex_colors` → `color_attributes`.
- `import_scene.obj`/`export_scene.obj` → `wm.obj_import`/`wm.obj_export`; PLY → `wm.ply_import/export` (STL → `wm.stl_import/export` 4.1+ [uncertain]). In 5.1: `export_scene` only has `fbx`, `gltf`; `wm.*` has alembic/usd/obj/ply/stl/fbx_import [verified 5.1 — note new C++ `wm.fbx_import` exists alongside legacy `import_scene.fbx`].
- `blf.size(id, size, dpi)` → no dpi. GPU builtin shader names lose `2D_`/`3D_` prefix (`'UNIFORM_COLOR'`).
- `anim_utils.bake_action()` → `BakeOptions` dataclass.
- `ShaderNodeBsdfGlossy` merged into `ShaderNodeBsdfAnisotropic` (old idname still creates it).

### 4.1 — [docs](https://developer.blender.org/docs/release_notes/4.1/python_api/)
- **Auto Smooth removed**: `mesh.use_auto_smooth`, `auto_smooth_angle` gone [verified 5.1]. Replacement: `bpy.ops.object.shade_smooth_by_angle(angle=…)` / `bpy.ops.object.shade_auto_smooth()` (adds "Smooth by Angle" GN modifier asset), or data API `mesh.set_sharp_from_angle(angle=radians(30))` [verified 5.1: all exist]. Custom normals no longer require auto smooth.
- `calc_normals_split()/free_normals_split()` removed → read `mesh.corner_normals` [verified 5.1]. `MeshLoop.normal` read-only → `normals_split_custom_set(...)`.
- `foreach_set` now raises `TypeError` on wrong-size arrays (was silent).
- LightProbe types: `CUBEMAP`→`SPHERE`, `PLANAR`→`PLANE`, `GRID`→`VOLUME`.
- Sculpt mask → `.sculpt_mask` attribute.

### 4.2 LTS — [docs](https://developer.blender.org/docs/release_notes/4.2/python_api/)
- **EEVEE Next**: engine id **`BLENDER_EEVEE_NEXT`** (4.2–4.5 only). `scene.eevee.use_bloom`, `use_gtao`, SSR settings deprecated/removed (Bloom → compositor Glare). Motion blur moved: `scene.eevee.use_motion_blur` → `scene.render.use_motion_blur`, `motion_blur_shutter/position` → `scene.render.*`. `light.cycles.cast_shadow` → `light.use_shadow`. `Material.blend_method` → `Material.surface_render_method` (`'DITHERED'`/`'BLENDED'`); `show_transparent_back` → `use_transparency_overlap`.
- **Extensions platform** replaces legacy add-ons (`blender_manifest.toml`; `bl_info` still works for legacy add-ons). See §6.
- Typed IDProperties for `bpy.props`/GN modifier inputs — wrong-type assignment now fails.
- `object.load_reference_image` etc → `object.empty_image_add`.

### 4.3 — [docs](https://developer.blender.org/docs/release_notes/4.3/python_api/)
- **Grease Pencil v3** (rewritten; data type `GreasePencilv3`, `bpy.data.grease_pencils_v3`; layers→frames→`drawing` with attribute-based strokes). Old GPv2 API gone for GP objects. See GP migration guide on developer.blender.org.
- `AttributeGroup` split → `AttributeGroupMesh`, `AttributeGroupPointCloud`, `AttributeGroupCurves`, `AttributeGroupGreasePencil`.
- Large batch of EEVEE-Legacy props removed (`use_gtao_bent_normals`, `bloom_*`, `ssr_*`, `shadow_cube_size`, `use_soft_shadows`, `Material.shadow_method`, light contact shadows …).
- Assigning embedded IDs (`scene.collection`, material node tree) to a PointerProperty raises.

### 4.4 — [docs](https://developer.blender.org/docs/release_notes/4.4/python_api/)
- **Slotted Actions** (layered animation foundation): Action → `layers[0].strips[0].channelbag(slot).fcurves`. `animation_data.action_slot` must be set when assigning an action created by script: `ob.animation_data.action = act; ob.animation_data.action_slot = act.slots[0]`. Legacy `action.fcurves/groups/id_root` deprecated (removed 5.0). New: `action.slots.new(id_type='OBJECT', name=...)`, `action.layers.new()`, `layer.strips.new(type='KEYFRAME')`, `strip.channelbag(slot, ensure=True)`, `action.fcurve_ensure_for_datablock(ob, "location", index=0)`, `bpy_extras.anim_utils.action_get_channelbag_for_slot(action, slot)`.
- VSE: `Sequence`→`Strip` type renames (`TextSequence`→`TextStrip`…); `scene.sequence_editor.sequences` → `.strips`, `sequences_all` → `strips_all`, `context.selected_sequences` → `selected_strips`, `active_sequence_strip` → `active_strip` (old removed 5.0; [verified 5.1: `.strips` yes, `.sequences` no]).
- Subclasses of bpy types defining `__init__`/`__new__` must call `super().__init__(*args, **kwargs)`.
- `bpy.utils.expose_bundled_modules()` (pip bpy: exposes pxr, MaterialX, OIIO, OCIO, openvdb). `pyopenvdb` → `openvdb`.

### 4.5 LTS — [docs](https://developer.blender.org/docs/release_notes/4.5/python_api/)
- Last version with legacy APIs. Deprecations to fix before 5.0: `gpu.types.GPUShader(vert, frag)` → `gpu.shader.create_from_info(GPUShaderCreateInfo)`; wide/smooth lines need `POLYLINE_*` builtin shaders, points need `POINT_*`; `strips.new_effect(seq1=,seq2=)` → `input1/input2`.
- `StringProperty(subtype='FILE_PATH')` warns on `//` paths unless `options={'PATH_SUPPORTS_BLEND_RELATIVE'}`.
- New GeometrySet Python API; light `exposure/normalize/temperature`.
- Recommended migration path: open old files in 4.5 and re-save before 5.0 (5.0 upgrade notes) [uncertain whether strictly needed].

### 5.0 (big break) — [docs](https://developer.blender.org/docs/release_notes/5.0/python_api/), [change log](https://docs.blender.org/api/5.0/change_log.html)
- **Engine id back to `BLENDER_EEVEE`**; `BLENDER_EEVEE_NEXT` raises `enum not found` [verified 5.1]. Valid: `'BLENDER_EEVEE','BLENDER_WORKBENCH','CYCLES'`.
- **Legacy Action API removed**: `action.fcurves` → `AttributeError` [verified 5.1]. Use channelbags (see compat helper §9). `fcurves.new(..., action_group=)` → `group_name=`; `action.id_root` → `slot.target_id_type`. `context.space_data.action` → `context.active_action`.
- **Grease Pencil naming**: v3 becomes `bpy.types.GreasePencil` / `bpy.data.grease_pencils` [verified 5.1]; old v2 types renamed to **Annotation** (`bpy.data.annotations`, `scene.annotation`, `AnnotationLayer`…).
- **Compositor**: `scene.node_tree` → **`scene.compositing_node_group`** (a regular `CompositorNodeTree` node group you create & assign; starts empty — add Group Output etc.) [verified 5.1]. `scene.use_nodes` deprecated (always True). File Output node: `file_slots/layer_slots/base_path` → `directory`, `file_name`, `file_output_items`. Many compositor nodes replaced by shader counterparts; Color output socket `RGBA`→`Color`.
- `material.use_nodes`, `world.use_nodes` deprecated, always True; new materials get a node tree with Principled BSDF automatically [verified 5.1].
- **bgl removed** [verified 5.1: `No module named 'bgl'`]; `Image.bindcode` → `gpu.texture.from_image(img)`; GPUShader-from-GLSL-source removed.
- IDProperty/`bpy.props` storage split: `scene['cycles']`-style dict access to RNA-defined props removed; `del ob['prop']` → `ob.property_unset('prop')`; versioning access via `ob.bl_system_properties_get()`.
- Render passes renamed: `DiffCol`→`Diffuse Color`, `IndexMA`→`Material Index`, `Z`→`Depth`. `scene.eevee.gtao_distance` → `view_layer.eevee.ambient_occlusion_distance`.
- `ImageFormatSettings.media_type` must be set **before** `file_format`.
- Boolean solver `'FAST'` → `'FLOAT'`. `Bone.select/select_head/select_tail` removed → `EditBone.*` / new `PoseBone.select`; `Bone.hide` → `PoseBone.hide` for pose/object mode.
- Sculpt: `brush.sculpt_tool` → `brush.sculpt_brush_type` (all `*_tool` → `*_brush_type`); `tool_settings.unified_paint_settings` → `tool_settings.sculpt.unified_paint_settings`.
- VSE: `context.sequencer_scene` separate from `context.scene`; `strip.end_frame` → `length`.
- USD: `import_subdiv`→`import_subdivision`, `attr_import_mode`→`property_import_mode`, `export_textures` removed (use `export_textures_mode`), `visible_objects_only` removed. Alembic `visible_objects_only` removed.
- Assets: `bpy.types.AssetHandle` → `AssetRepresentation`; `context.active_file` → `context.asset`.
- Many helper modules made private (`rna_info`, `bl_ui_utils`, `bpy_restrict_state`, `keyingsets_utils`, …).
- `mathutils.Vector` now supports buffer protocol, **float32** (`np.asarray(Vector).dtype == float32`) [verified 5.1]; matrices may be non-contiguous in numpy.
- `PointCache.compression` removed. ID names can now be long (255 bytes, was 63) [verified 5.1: a 100-char object name kept full length].
- `Material.use_nodes` etc. raise DeprecationWarning only (removal 6.0).

### 5.1 — [docs](https://developer.blender.org/docs/release_notes/5.1/python_api/)
- **Python 3.13** [verified]. Compiled extension wheels must be cp313.
- New: `bpy.app.cachedir`, `bpy.app.handlers.exit_pre` [verified present], `window_manager.windows.find_playing()`, `strip.content_end`.
- VSE strip time props deprecated (removal 6.0): `frame_final_duration`→`duration`, `frame_final_start`→`left_handle`, `frame_final_end`→`right_handle`, `frame_offset_start/end`→`left/right_handle_offset`, `frame_duration`→`content_duration`, `frame_start`→`content_start`, `animation_offset_start/end`→`content_trim_start/end`.
- Brush `use_airbrush/use_anchor/use_space/use_line/use_curve/use_restore_mesh` → `brush.stroke_method` enum (`AIRBRUSH`,`ANCHORED`,`SPACE`,`LINE`,`CURVE`,`DRAG_DOT`).
- `sculpt.sample_color` → `paint.sample_color`.
- New CLI flag `--python-use-user-env` (user site-packages off by default; `--python-use-system-env` implies it) [verified in `--help`].
- `GPUFrameBuffer.read_color/read_depth` raise `ValueError` on out-of-bounds.

### 5.2 LTS (2026-07-14) — [docs](https://developer.blender.org/docs/release_notes/5.2/python_api/) [not tested locally; only 5.1 installed]
Python version: no change stated (assume 3.13 [uncertain]).
**Breaks 5.1 scripts:**
- **Geometry Nodes modifier inputs are now RNA properties, not ID custom props** (very common in agent scripts!):
  - `mod["Socket_2"] = 0.5` → `mod.properties.inputs.Socket_2.value = 0.5`
  - `mod["Socket_2_use_attribute"] = True` → `mod.properties.inputs.Socket_2.type = "ATTRIBUTE"`
  - `mod["Socket_2_attribute_name"]` → `mod.properties.inputs.Socket_2.attribute_name` (outputs: `mod.properties.outputs.<id>.attribute_name`)
  - Compat: `if bpy.app.version >= (5, 2, 0): getattr(mod.properties.inputs, ident).value = v  else: mod[ident] = v` (identifier from `node_group.interface.items_tree[...].identifier`).
- Socket identifiers changed on **Compare** and **Random Value** nodes → link by name/type, not hard-coded identifiers.
- Sculpt automasking props moved to `paint.mesh_automasking_settings` / `brush.mesh_automasking_settings`: `use_automasking_*` keep their names under the new struct; `automasking_cavity_factor` → `cavity_factor`, `automasking_cavity_blur_steps` → `cavity_blur_steps`, `automasking_cavity_curve(_op)` → `cavity_curve(_op)`, `automasking_boundary_edges_propagation_steps` → `boundary_edges_propagation_steps`, `automasking_start_normal_limit/falloff` → `start_normal_limit/falloff`, `automasking_view_normal_limit/falloff` → `view_normal_limit/falloff`.
- `PreferencesFilePaths.active_asset_library` index is offset (index 0/1 = "All Libraries", "Essentials") — no longer matches `asset_libraries[i]`.
- IDProperty nesting capped at 1024 levels. `UILayout.template_palette(color=)` arg removed.
**New, useful for agents:** `gpu.init()` initializes the GPU backend in `--background` (enables offscreen GPU drawing headless); `Window.screenshot` returns pixel data without saving a file; `bpy.data.all_ids` iterator; `bpy.data.file_path_foreach` with `EXPAND_TOKENS/EXPAND_SEQUENCES/EXPAND_CACHES`; `libraries.load()` exposes `input.libraries`; WindowManager reports list with unique ids; slice steps on mathutils types and `image.pixels[a:b:step]`; `imbuf` buffer-protocol pixel access + format conversion; `UILayout.textbox`, `UILayout.link`; Hydra 2.0 API.

### 5.3 (2026-11-10) — [docs](https://developer.blender.org/docs/release_notes/5.3/python_api/) [not tested locally]
No breaking changes listed. Behavior: `bpy.data.all_ids` order changed (don't rely on it).
- Color management interop ids: prefer `img.colorspace_settings.interop_id` (`'data'` for Non-Color, `'srgb_rec709_display'` for sRGB) alongside `name`; check sRGB with `settings.interop_id in {'srgb_rec709_scene','srgb_rec709_display'}` — `name` still works.
- New: `Object.convert_rotation_mode()` / `PoseBone.convert_rotation_mode()`; `constraints.new(type, name=...)`; `context.markers`, `context.selected_markers`; `mathutils.kdtree.KDTree(n, dimensions=2)`; `gpu.types.GPUStorageBuf`; `NodeTreeInterface.root_panel`; `window_manager.undo_stack` (read-only); `UILayout.label_multiline()`; bundled `OpenEXR` and `opentimelineio` modules; asset-library extensions (`type = "asset-library"` in manifest needs `blender_version_min >= 5.3.0` and `[asset_library] remote_url`), `asset_libraries.new(remote_url=, extension_id=)`.

**Bottom line for 5.1 → 5.2/5.3:** the only common break is GN-modifier input access via `mod["Socket_N"]` (5.2). Everything else is sculpt/asset niche or additive.

---

## 2. bpy fundamentals

### Data API vs operators
- `bpy.data.*` (direct datablock API) is context-free, fast, works headless, no undo push, deterministic. **Prefer it for agents.** Operators (`bpy.ops.*`) emulate UI actions: need correct context (`poll()`), act on selection/active object, push undo, update the UI, and are slow in loops (each call may trigger a depsgraph/scene update).
- Typical data-API equivalents:
  - Add object: `me = bpy.data.meshes.new("M"); ob = bpy.data.objects.new("O", me); bpy.context.collection.objects.link(ob)` (an object not linked to any collection is not in the scene).
  - Mesh: `me.from_pydata(verts, edges, faces); me.validate(); me.update()` [verified 5.1] or bmesh.
  - Modifier: `ob.modifiers.new("Bevel", "BEVEL")`; apply without ops: `new_me = bpy.data.meshes.new_from_object(ob.evaluated_get(depsgraph))` then swap `ob.data` and clear modifiers [verified 5.1].
  - Delete: `bpy.data.objects.remove(ob, do_unlink=True)`; purge orphans: `bpy.data.orphans_purge(do_recursive=True)` [uncertain kw in older versions].
  - Material: `ob.data.materials.append(mat)` (slot on data) vs `ob.material_slots[i].link = 'OBJECT'`.
- Select/active: `ob.select_set(True)`, `bpy.context.view_layer.objects.active = ob` (`ob.select = True` is 2.7x-era, invalid).

### Context and `temp_override` (3.2+, mandatory 4.0+)
```python
with bpy.context.temp_override(object=ob, active_object=ob,
                               selected_objects=[ob], selected_editable_objects=[ob]):
    bpy.ops.object.shade_smooth()          # [verified 5.1]
    bpy.ops.object.modifier_apply(modifier="Bevel")   # [verified 5.1]
```
- UI-space operators (view3d.*, uv.*, image.*, node.*) need `window`, `area`, `region` of the right type:
```python
win = bpy.context.window_manager.windows[0]
area = next(a for a in win.screen.areas if a.type == 'VIEW_3D')
region = next(r for r in area.regions if r.type == 'WINDOW')
with bpy.context.temp_override(window=win, area=area, region=region):
    bpy.ops.view3d.snap_cursor_to_center()
```
  [verified 5.1: works **even in `-b` background** when a startup file with a screen is loaded (default startup has a window with PROPERTIES/OUTLINER/DOPESHEET/VIEW_3D areas); `bpy.context.area` is `None` by default in background, so the bare call fails with `RuntimeError: Operator bpy.ops.view3d.snap_cursor_to_center.poll() failed, context is incorrect`]. With `wm.read_homefile(use_empty=True)` / `--factory-startup` + empty files there may be no VIEW_3D area.
- Check before calling: `bpy.ops.object.modifier_apply.poll()` (accepts override context too).
- Things that **never** work headless: `bpy.ops.render.opengl` ("Cannot use OpenGL render in background mode (no opengl context)") [verified 5.1], `bpy.ops.screen.screenshot` (poll fails) [verified 5.1], `bpy.ops.ed.undo` (poll fails) [verified 5.1], anything modal/interactive (`transform.translate` with mouse, invoke dialogs). `gpu.types.GPUOffScreen` *can* be created headless [verified 5.1], but viewport drawing still needs a real region.
- Context changes like `window.workspace`, `area.type`, `window.scene` apply only after the script returns — defer follow-up work via `bpy.app.timers` [docs](https://docs.blender.org/api/current/info_gotchas_internal_data_and_python_objects.html).

### bmesh
```python
import bmesh
bm = bmesh.new(); bmesh.ops.create_cube(bm, size=2)
me = bpy.data.meshes.new("C"); bm.to_mesh(me); bm.free()          # [verified 5.1]
# edit-mode mesh:
bm = bmesh.from_edit_mesh(ob.data); bm.verts.ensure_lookup_table()
bm.verts[0].co.x += 1; bmesh.update_edit_mesh(ob.data)               # [verified 5.1]
```
- After adding/removing elements call `bm.verts.ensure_lookup_table()` before indexing, and `bm.verts.index_update()` if you need indices.
- Always `bm.free()` for `bmesh.new()` meshes; never free an edit-mode bmesh.
- Evaluated geometry: `bm.from_object(ob, depsgraph)` requires an evaluated depsgraph (4.0).

### Fast bulk access: `foreach_get/foreach_set` + numpy
```python
import numpy as np
n = len(me.vertices)
co = np.empty(n * 3, dtype=np.float32)
me.attributes["position"].data.foreach_get("vector", co)   # or me.vertices.foreach_get("co", co)
co = co.reshape(-1, 3); co[:, 2] += 1.0
me.attributes["position"].data.foreach_set("vector", co.ravel()); me.update()
```
[verified 5.1: 32k verts — Python loop 15.8 ms vs foreach_get 0.20 ms (~80x)]. Use matching dtypes (float32 for float props, int32 for ints, bool for booleans) to avoid copies; flat arrays; size mismatch raises `TypeError` since 4.1. Attribute value names: `value` (FLOAT/INT/BOOLEAN), `vector` (FLOAT_VECTOR/FLOAT2), `color` (FLOAT_COLOR/BYTE_COLOR; `color_srgb` for sRGB view).

### Mesh attributes API
```python
a = me.attributes.new(name="myattr", type='FLOAT', domain='POINT')   # domains: POINT EDGE FACE CORNER
a.data.foreach_set("value", values)                                   # [verified 5.1]
col = me.color_attributes.new("Col", 'BYTE_COLOR', 'CORNER')
uv = me.uv_layers.new(name="UVMap"); uv.uv[i].vector                  # 3.5+ style
```
- `attributes.new` can rename on collision; re-fetch by returned object. Removing an attribute invalidates references to other attributes (re-fetch by name).
- Since 5.0 UV pin/select attributes are not auto-created on access — use the `_ensure()` helpers.

### Depsgraph & evaluated data
```python
dg = bpy.context.evaluated_depsgraph_get()
ob_eval = ob.evaluated_get(dg)
me_eval = ob_eval.to_mesh()            # temp mesh WITH modifiers  [verified 5.1: subsurf 8->26 verts]
...; ob_eval.to_mesh_clear()
```
- Original `ob.data` never includes modifiers/GN output. Exported/measured geometry, `ray_cast`, bounding boxes after modifiers → use evaluated object. `scene.ray_cast(dg, origin, dir)`.
- Instances (GN instances, particles): iterate `for inst in dg.object_instances: inst.object, inst.matrix_world, inst.is_instance`.
- **Stale derived values**: setting `ob.location` does not update `ob.matrix_world` until `bpy.context.view_layer.update()` [verified 5.1: translation (0,0,0) before, (5,0,0) after]. Same for constraints/drivers/parenting results. Changing the frame: use `scene.frame_set(f)` (evaluates animation/drivers), not `scene.frame_current = f`.
- Depsgraph handlers: `depsgraph_update_post(scene, depsgraph)`; inspect `depsgraph.updates` (`is_updated_geometry`, `is_updated_transform`).

### Drivers
```python
fc = ob.driver_add("location", 0); d = fc.driver; d.type = 'SCRIPTED'
v = d.variables.new(); v.name = "f"; v.type = 'SINGLE_PROP'
v.targets[0].id_type = 'SCENE'; v.targets[0].id = scene; v.targets[0].data_path = "frame_current"
d.expression = "f*2"
bpy.app.driver_namespace["myfunc"] = lambda x: x * 10   # custom functions
fc2 = ob.driver_add("location", 1); fc2.driver.expression = "myfunc(frame)"
scene.frame_set(3)   # -> location (6, 30, 0)   [verified 5.1]
```
- Simple expressions (arithmetic, `frame`, vars, basic math funcs) run in a fast non-Python evaluator; anything else is a Python expression and is **blocked on file load unless Auto Run Python Scripts is enabled or Blender started with `-y/--enable-autoexec`** (driver shows "Python auto-execution disabled") [docs; not tested]. `driver_namespace` functions are not saved in the .blend — re-register via a `@persistent load_post` handler or a text block with "Register".
- `use_self = True` exposes `self` (slower, can create dependency cycles).

### Handlers, persistence, timers
```python
from bpy.app.handlers import persistent
@persistent                       # survive loading a new file (wm.open_mainfile / read_homefile)
def on_frame(scene, depsgraph): ...
bpy.app.handlers.frame_change_post.append(on_frame)
```
[verified 5.1: persistent handler survived `wm.read_homefile`]. Non-persistent handlers are cleared on file load. Avoid duplicates on add-on reload: remove by identity/name before appending. 5.1 handler list includes `exit_pre`, `load_post_fail`, `save_post_fail`, `blend_import_pre/post`, `render_*`, `depsgraph_update_*`, `undo/redo_*`, `object_bake_*`, `animation_playback_*`, `translation_update_post` [verified 5.1].
- Timers: `bpy.app.timers.register(fn, first_interval=0.0, persistent=False)`; `fn` returns seconds until next call or `None` to stop. **Timers only fire while Blender's event loop runs — in `-b` mode a script that registers a timer and returns lets Blender quit without the timer ever firing** [verified 5.1]. In background, do the work synchronously (or loop manually).
- Never call operators from RNA property `update` callbacks (undo/infinite-loop crashes) [docs](https://docs.blender.org/api/current/info_gotchas_crashes.html).

---

## 3. Headless / CLI

```bash
blender -b file.blend -P script.py -- --my-arg 1          # args after `--` are ignored by Blender
blender -b --factory-startup --python-expr "import bpy; ..."
blender -b file.blend -E CYCLES -o //renders/frame_#### -F PNG -s 1 -e 50 -a
blender -b file.blend -f 1 -- --cycles-device OPTIX
blender -b --python-exit-code 1 -P script.py              # make Python exceptions fail the process
blender -c extension build|validate|install-file ...      # --command subcommands
```
- **Argument order matters**: CLI args are executed left to right. `-f/-a` render immediately at that position, so put `-E`, `-o`, `-F`, `-s/-e`, `-P` setup scripts **before** `-f`/`-a`. [verified 5.1: `-E CYCLES` before `--python-expr` → script sees CYCLES; placed after → script sees BLENDER_EEVEE]. The .blend path must come before options that act on the scene.
- Script args: `argv = sys.argv[sys.argv.index("--") + 1:]` if `"--" in sys.argv` [verified 5.1, Windows paths with spaces preserved]. Use `argparse` on that slice — but argparse calls `sys.exit()` on bad args which ends Blender.
- **Exit codes**: an uncaught Python exception in `-P`/`--python-expr` → **exit 0** by default [verified 5.1]. With `--python-exit-code N` → exit N [verified 5.1: 3]. `sys.exit(7)` → exit 7 [verified 5.1]. Always pass `--python-exit-code 1` in automation. Render failures and C-level errors may still give 0 — check output files exist.
- `-o` path: `//` = relative to the .blend (cwd if no file); `#` = frame-number padding (`out_###` → `out_001.png`) [verified 5.1]; missing directories are created [verified 5.1]. Prefer absolute forward-slash paths on Windows; quote paths with spaces; in Git Bash `C:\...` backslashes need quoting. Use `bpy.path.abspath("//x")` to resolve blend-relative paths in Python.
- `-E` accepts `CYCLES`, `BLENDER_EEVEE` (5.x) / `BLENDER_EEVEE_NEXT` (4.2–4.5), `BLENDER_WORKBENCH`; `-E help` lists them. `-F`: PNG, JPEG, OPEN_EXR, OPEN_EXR_MULTILAYER, TIFF, FFMPEG …; `-x 0/1` toggles file extension.
- `--factory-startup`: ignores user startup.blend + **user preferences and user add-ons**; also the user `scripts/modules` dir is **not** on `sys.path` [verified 5.1]. Good for reproducibility; bad if you rely on installed add-ons — then enable them explicitly: `--addons cycles,io_x` or `addon_utils.enable("name", default_set=True)` / `bpy.ops.preferences.addon_enable(module=...)`.
- `-y` enables auto-exec of Python in the file (drivers, registered text blocks); `-Y` disables.
- Rendering from Python: `scene.render.filepath = "C:/out/x.png"; bpy.ops.render.render(write_still=True)` (animation: `animation=True`). Works in background for Cycles, EEVEE and Workbench [verified 5.1, EEVEE needs a GPU/OpenGL-capable machine — EEVEE in `-b` works on Windows with a GPU; on headless Linux servers without a display/EGL it may fail — uncertain].
- stdout ordering: Blender's C logs and Python `print` interleave unpredictably when piped (Python output buffered) [observed 5.1] → use `print(..., flush=True)` or write a JSON result file and parse that instead of scraping stdout.
- Logging: `--log "render,cycles"`, `--log-level`, `--log-file path`, `-q` quiet; `--debug-python`.
- Online access: add-ons needing network should honor `bpy.app.online_access`; CLI `--online-mode/--offline-mode`.

### Cycles GPU selection in background [verified 5.1, RTX 3060 OptiX]
```python
def enable_gpu(kind="OPTIX"):            # 'CUDA','OPTIX','HIP','ONEAPI','METAL'
    prefs = bpy.context.preferences.addons["cycles"].preferences
    prefs.compute_device_type = kind
    prefs.refresh_devices()               # older API: prefs.get_devices()
    for d in prefs.devices:
        d.use = (d.type == kind)          # set d.type=='CPU' too for hybrid
    for s in bpy.data.scenes:
        s.cycles.device = 'GPU'           # scene default is 'CPU'!
    return [(d.name, d.type, d.use) for d in prefs.devices]
```
- The scene setting `scene.cycles.device` defaults to `'CPU'` [verified 5.1]; preferences are not saved in `-b` unless you call `bpy.ops.wm.save_userpref()` — so set them every run (with `--factory-startup` prefs are always fresh).
- CLI shortcut: `-- --cycles-device OPTIX` (also `CUDA`, `HIP`, `METAL`, `ONEAPI`, `CPU`; append `+CPU` for hybrid) — must come after `--`. [docs; flag listed in 5.1 `--help`].
- The HIP warning `HIPEW initialization failed` on NVIDIA machines is harmless [observed 5.1].
- Cycles quick settings: `scene.cycles.samples`, `use_denoising`, `denoiser = 'OPTIX'|'OPENIMAGEDENOISE'`, `scene.cycles.use_adaptive_sampling`, `scene.render.resolution_percentage`.

### bpy as a Python module (pip)
- `pip install bpy==<ver>` provides headless Blender in a normal Python; exact Python version match required (4.x/5.0 wheels are cp311). bpy 5.0.x is on PyPI; a 5.1 wheel (cp313) [uncertain — not confirmed]. Old versions: `--extra-index-url https://download.blender.org/pypi/`. Type stubs: `pip install fake-bpy-module` or `blender-python-stubs`.

---

## 4. Driving a live Blender from an agent

### Architectures
1. **Headless one-shot** (most robust for agents): `blender -b file.blend --python-exit-code 1 -P job.py -- args`, write results/renders to disk, save with `bpy.ops.wm.save_as_mainfile(filepath=...)` (works headless). Stateless; each call reloads the file.
2. **Socket bridge into a GUI Blender** (MCP pattern). Constraint: **bpy is not thread-safe** — only touch bpy on the main thread ([docs: info_gotchas_threading](https://docs.blender.org/api/current/info_gotchas_threading.html)). Pattern: background thread does `socket.accept/recv` → puts requests in `queue.Queue` → a `bpy.app.timers` function (registered from the main thread, returns e.g. 0.05) drains the queue, runs `exec(code, ns)` on the main thread, sends JSON back. Do not call `bpy.app.timers.register` from worker threads.
   ```python
   import bpy, queue, threading, socket, json, io, contextlib, traceback
   Q = queue.Queue()
   def worker(conn):
       data = conn.recv(10_000_000); Q.put((json.loads(data), conn))
   def server():
       s = socket.socket(); s.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
       s.bind(("127.0.0.1", 9876)); s.listen()
       while True:
           c, _ = s.accept(); threading.Thread(target=worker, args=(c,), daemon=True).start()
   def drain():
       while not Q.empty():
           req, conn = Q.get(); out = io.StringIO()
           try:
               with contextlib.redirect_stdout(out): exec(req["code"], {"bpy": bpy})
               resp = {"status": "success", "stdout": out.getvalue()}
           except Exception:
               resp = {"status": "error", "message": traceback.format_exc()}
           conn.sendall(json.dumps(resp).encode()); conn.close()
       return 0.05
   threading.Thread(target=server, daemon=True).start()
   bpy.app.timers.register(drain, persistent=True)
   ```
   (sketch — not run; only valid in GUI mode since timers don't fire in `-b`). Use length-prefixed or newline-delimited framing for large payloads; bind to 127.0.0.1 only; long operations block the UI.
3. **Modal operator** with `context.window_manager.event_timer_add(0.1, window=context.window)` — alternative to timers; gets proper context for ops (timers run with limited context: no area/region → use `temp_override`).

### MCP servers (status Nov 2026)
- **Official Blender Lab MCP** — `projects.blender.org/lab/blender_mcp`, docs `blender.org/lab/mcp-server`. Requires **Blender 5.1+**. Add-on (extension, maintainer "Blender Lab", install from the Blender Lab extension repo) opens a TCP socket; separate `blender-mcp` Python process launched by the client over stdio relays to it. Tools (26) [readme_tools.rst fetched]: `execute_blender_code` (+`_for_cli` running a background Blender on a .blend), `get_blendfile_summary_{datablocks,missing_files,of_linked_libraries,path_info,usage_guess}` (+`_for_cli`), `get_objects_summary`, `get_object_detail_summary`, `get_python_api_docs`, `search_api_docs`, `search_manual_docs` (bundled RST API ref & manual), `get_screenshot_of_area_as_image`, `get_screenshot_of_window_as_image`, `get_screenshot_of_window_as_json`, `jump_to_tab_by_name/space_type`, `jump_to_view3d_object(_data)_by_name`, `render_thumbnail_to_path`, `render_viewport_to_path`. Requires Preferences → System → Network → *Allow Online Access* to start the server. Runs code without guards (recommend VM). Also the basis of Anthropic's Claude "Blender" connector (Apr 2026) [third-party sources: strayspark.studio comparison; README confirmed].
- **ahujasid/blender-mcp → renamed `mcp-for-blender` (Sep 2026)**; `uvx blender-mcp` still works as wrapper. Add-on socket server on `localhost:9876`, JSON `{"type":..., "params":...}` → `{"status":"success","result":...}`; accept/client threads + `queue.Queue` drained by a persistent `bpy.app.timers` function (exactly pattern 2). Tools include `execute_code`, `get_scene_info`, `get_object_info`, `get_viewport_screenshot` (GPUOffScreen draw_view3d → fallback `screen.screenshot_area` under `temp_override`), Poly Haven / Sketchfab / Hyper3D / Hunyuan3D / Tripo integrations, `bpy_api_lookup`. No auth; `BLENDER_MCP_SAFE_MODE=1` opt-in validator; telemetry on by default (`DISABLE_TELEMETRY=true`). [https://github.com/ahujasid/blender-mcp addon.py fetched]
- Don't pair the official add-on with the community MCP client or vice-versa — protocols differ.

### Visual verification
- **Headless**: render a small preview — Workbench is fastest (`BLENDER_WORKBENCH`, ~0.1 s at 320×240) [verified 5.1]; Cycles GPU 16 spp 320×240 ≈ 0.8 s [verified 5.1]; EEVEE ≈ 2.3 s incl. shader compile [verified 5.1]. Set `scene.render.resolution_percentage` low, add a camera if the file has none (`scene.camera` is required for render — "no camera found in scene" error otherwise). Then read the PNG with the agent's image viewer.
- **GUI (live)**: `bpy.ops.screen.screenshot_area(filepath=...)` within `temp_override(window, area)`, or `gpu.types.GPUOffScreen` + `offscreen.draw_view3d(scene, view_layer, space, region, view_matrix, projection_matrix)` and `offscreen.texture_color.read()`, or `bpy.ops.render.opengl(write_still=True)` (viewport render; GUI only).
- Numerical verification is cheaper than images: bounding boxes (`ob.bound_box` × `matrix_world`, evaluated), vertex counts, `mesh.validate(verbose=True)`, non-manifold checks via bmesh (`e.is_manifold`), material assignments.

---

## 5. Python environment & pip

- Bundled Python: `sys.executable` → `C:\Program Files\Blender Foundation\Blender 5.1\5.1\python\bin\python.exe`; **pip 25.2 is bundled** [verified 5.1]. Installing into Program Files needs admin; instead:
  ```bash
  "<blender>/5.1/python/bin/python.exe" -m pip install --target "%APPDATA%/Blender Foundation/Blender/5.1/scripts/modules" requests
  ```
  The user `scripts/modules` dir is on `sys.path` **only if it existed at startup and not with `--factory-startup`** [verified 5.1]. Alternatively `sys.path.insert(0, path)` in the script.
- User site-packages are disabled by default in 5.1 (`site.ENABLE_USER_SITE == False` [verified 5.1]); enable with `--python-use-user-env` / `--python-use-system-env` (also honors `PYTHONPATH`).
- For add-ons: bundle wheels in the extension (`wheels = [...]` in manifest) — this is the only sanctioned way for extensions.org; wheels must match Blender's Python (cp313 for 5.1, cp311 for 4.2–5.0) and platform.
- `bpy.utils.user_resource('EXTENSIONS')`, `bpy.utils.user_resource('SCRIPTS', path="modules")`, `bpy.utils.script_paths()`, `bpy.utils.extension_path_user(__package__, path="", create=True)` (per-extension writable dir, 4.2+).
- Bundled extra modules: numpy, requests [uncertain], zstandard, OpenImageIO, PyOpenColorIO, pxr (USD), MaterialX, openvdb (`import openvdb`, 4.4+).

---

## 6. Extensions / add-on development (4.2+)

Minimal `blender_manifest.toml` (schema 1.0.0) [docs](https://docs.blender.org/manual/en/latest/advanced/extensions/getting_started.html):
```toml
schema_version = "1.0.0"
id = "my_tool"                  # unique, snake_case
version = "1.0.0"               # semver
name = "My Tool"
tagline = "Does one thing well" # <=64 chars, no trailing punctuation
maintainer = "Name <mail@example.com>"
type = "add-on"                 # add-on | theme | (asset-library: 5.3+ only per current manual)
blender_version_min = "4.2.0"
# blender_version_max = "6.0.0"
license = ["SPDX:GPL-3.0-or-later"]
# platforms = ["windows-x64", "linux-x64", "macos-arm64"]   # needed when bundling binary wheels
# wheels = ["./wheels/pkg-1.0-cp313-cp313-win_amd64.whl"]
[permissions]                   # declare only what's used; reason <=64 chars
# files = "Import/export FBX from/to disk"
# network = "Download assets"
# clipboard, camera, microphone
[build]
paths_exclude_pattern = ["__pycache__/", "/.git/", "/*.zip"]
```
- Required: `schema_version, id, version, name, tagline, maintainer, type, license, blender_version_min`.
- CLI: `blender -c extension build` (in the add-on dir → zip), `blender -c extension validate [zip]`, `blender -c extension install-file -r user_default my_tool-1.0.0.zip [--enable]`, plus `list/sync/update/remove/repo-add/repo-list/server-generate` [verified 5.1 `--help`].
- Rules: no `bl_info` needed (ignored); **use relative imports only** (`from . import ops`) because the package name is `bl_ext.<repo>.<id>`; `AddonPreferences.bl_idname = __package__` (not a hardcoded string); store writable data in `extension_path_user`, never inside the add-on dir (overwritten on update); no `pip install` at runtime; honor `bpy.app.online_access` before network use.
- Legacy add-ons (with `bl_info`) still install from Preferences → Add-ons → Install from Disk; `bl_info["blender"] = (4, 2, 0)`.
- Registration: `classes = (...)`, `bpy.utils.register_classes_factory(classes)`; properties: `bpy.types.Scene.my_props = bpy.props.PointerProperty(type=MyPG)`; delete in `unregister`. Annotations syntax (`prop: bpy.props.IntProperty()`) required since 2.80.
- Enable in scripts: `bpy.ops.preferences.addon_enable(module="bl_ext.user_default.my_tool")`; legacy: `module="my_addon"`. `addon_utils.check("cycles")` → `(loaded_default, loaded_state)` [verified 5.1].
- Reloading during development: `importlib.reload`, or F3 → Reload Scripts (`bpy.ops.script.reload()`); handlers/timers registered by the old module persist — guard against duplicates.

---

## 7. TOP scripting gotchas (with fixes)

1. **Wrong context for `bpy.ops`** → `RuntimeError: Operator bpy.ops.X.poll() failed, context is incorrect` [verified 5.1]. Use data API, or `temp_override` with window/area/region (§2). In 4.0+ the dict-argument form raises.
2. **Edit-mode data is not synced**: `ob.data.vertices` edits while in Edit Mode are **overwritten** when leaving edit mode [verified 5.1: change lost]. In edit mode use `bmesh.from_edit_mesh` + `update_edit_mesh` [verified 5.1], or switch to OBJECT mode first. Also mesh data read in edit mode is stale until `ob.update_from_editmode()`.
3. **Stale references → `ReferenceError: StructRNA of type Object has been removed`** after `remove()` [verified 5.1]; worse, **crashes** for sub-data references (vertices, bones, splines, collection items) after: undo/redo, mode switching (`mode_set` reallocates), adding items to a collection (array realloc), file load. Re-fetch by name/index after any such operation; store names, not objects, across operations. [docs](https://docs.blender.org/api/current/info_gotchas_crashes.html)
4. **Name collisions**: `bpy.data.meshes.new("Foo")` twice → `Foo`, `Foo.001` [verified 5.1]. Never assume the requested name — keep the returned object. Renaming while iterating `bpy.data.objects` reorders → iterate `list(bpy.data.objects)`. Library-linked duplicates: `bpy.data.objects["name", "//lib.blend"]` / `["name", None]`. Max name length 63 bytes before 5.0, 255 in 5.0+ [verified 5.1 kept 100 chars].
5. **Shared data users**: `ob.copy()` shares `ob.data` (linked duplicate) [verified 5.1: users=2]; editing one changes both. Use `ob.data = ob.data.copy()` for independent mesh. Same with materials (`mat.copy()`). Check `me.users`.
6. **Stale matrices/evaluation**: `matrix_world`, constraints, drivers, GN output not updated until `view_layer.update()` / `frame_set()` [verified 5.1].
7. **Original vs evaluated**: modifiers/GN results only on `ob.evaluated_get(depsgraph)`; `ob.data` vertex count excludes modifiers [verified 5.1].
8. **Objects must be linked to a collection** to exist in a scene; `bpy.data.objects.new` alone is invisible. Hidden/excluded collections make objects unselectable → `select_set` raises / ops skip them. Changing `hide_viewport` while iterating `collection.all_objects` breaks iteration → iterate a slice copy.
9. **Units**: API values are always in Blender units (meters at `unit_settings.scale_length = 1.0`), angles in **radians** (`math.radians`), regardless of display units. `scale_length != 1` changes display only. Importers: FBX default scale 1.0 vs cm-based sources (100× issues), glTF Y-up conversion.
10. **Rotation modes**: `rotation_euler` is ignored if `rotation_mode == 'QUATERNION'` (default for bones). Keyframe the property matching the mode.
11. **Operators are slow in loops** (scene update per call). Batch with data API / foreach_set; for many objects consider `bpy.data.batch_remove(ids)`.
12. **Timers in background never fire**; **undo unavailable in background** (`ed.undo` poll fails) [verified 5.1].
13. **Python exceptions don't fail the CLI** without `--python-exit-code` [verified 5.1].
14. **Engine identifiers change**: `BLENDER_EEVEE` (≤4.1, ≥5.0) vs `BLENDER_EEVEE_NEXT` (4.2–4.5) [verified 5.1].
15. **Slotted actions**: assigning `animation_data.action` by script may leave `action_slot` empty (no animation plays) → set `animation_data.action_slot = action.slots[0]` (4.4+). `action.fcurves` gone in 5.0 [verified 5.1].
16. **Socket names/indices**: Principled BSDF renamed in 4.0; node `inputs[...]` by index differs across versions; dynamic-type nodes need identifiers (4.1). Use names; check `node.inputs.keys()`.
17. **Material slot vs data**: `mesh.materials.append` adds to all objects sharing the mesh; per-face assignment via `polygon.material_index` / `material_index` attribute.
18. **`sys.exit()` inside scripts (argparse) quits Blender** — catch `SystemExit` when running inside a live session.
19. **Deferred UI changes**: setting `area.type`/`window.workspace` doesn't take effect until the script ends.
20. **Threads**: never call bpy from threads (random crashes); use timers/queues. `concurrent.futures` OK for pure-Python/numpy work only.
21. **Relative paths `//`** only resolve relative to the saved .blend; unsaved file → resolved against cwd. Use `bpy.path.abspath`, and `bpy.ops.file.make_paths_absolute()` before moving files. Packed images: `bpy.ops.file.pack_all()`.
22. **Compositor in 5.0+**: `scene.node_tree` no longer exists; create a `CompositorNodeTree` group, assign to `scene.compositing_node_group`; it starts **empty** (no Render Layers/Composite nodes) [verified 5.1].
23. **`ImageFormatSettings`**: set `media_type` before `file_format` (5.0+), e.g. for video output.
24. **Debugging hard crashes**: `import faulthandler; faulthandler.enable()`; run with `--debug-python`; Windows crash log in `%TEMP%\blender.crash.txt` [uncertain exact name].
25. **GN modifier inputs (5.2+)**: `mod["Socket_2"] = x` no longer works → `mod.properties.inputs.Socket_2.value = x` (see §1 5.2 and `set_gn_input` in §9). Look up identifiers from `mod.node_group.interface.items_tree`, never hard-code across versions.

---

## 8. Common snippets verified on 5.1

```python
# Clean scene (data API, headless-safe)
for ob in list(bpy.data.objects): bpy.data.objects.remove(ob, do_unlink=True)
bpy.ops.wm.read_homefile(use_empty=True)          # alternative: empty file (removes UI areas!)

# Save
bpy.ops.wm.save_as_mainfile(filepath="C:/out/scene.blend")   # headless OK
# Export
bpy.ops.wm.obj_export(filepath="C:/out/x.obj")                # 4.0+
bpy.ops.export_scene.gltf(filepath="C:/out/x.glb")
bpy.ops.export_scene.fbx(filepath="C:/out/x.fbx")
```

## 9. Version-compat shim (verified on 5.1; logic per release notes for older)
See (local research scripts, not included).
```python
V = bpy.app.version
def eevee_id():
    return "BLENDER_EEVEE_NEXT" if (4, 2, 0) <= V < (5, 0, 0) else "BLENDER_EEVEE"
def action_fcurves(id_data):
    ad = id_data.animation_data
    if not ad or not ad.action: return []
    if V >= (4, 4, 0):
        from bpy_extras import anim_utils
        cb = anim_utils.action_get_channelbag_for_slot(ad.action, ad.action_slot)
        return list(cb.fcurves) if cb else []
    return list(ad.action.fcurves)
def run_op(op, _ctx=None, **kw):
    if V >= (3, 2, 0):
        with bpy.context.temp_override(**(_ctx or {})): return op(**kw)
    c = bpy.context.copy(); c.update(_ctx or {}); return op(c, **kw)
def compositor_tree(scene):
    if V >= (5, 0, 0):
        if scene.compositing_node_group is None:
            scene.compositing_node_group = bpy.data.node_groups.new("Compositing", "CompositorNodeTree")
        return scene.compositing_node_group
    scene.use_nodes = True; return scene.node_tree
PRINCIPLED_4X = {"Subsurface": "Subsurface Weight", "Specular": "Specular IOR Level",
    "Transmission": "Transmission Weight", "Clearcoat": "Coat Weight", "Coat": "Coat Weight",
    "Sheen": "Sheen Weight", "Emission": "Emission Color"}
def principled_input(node, name):
    return node.inputs[PRINCIPLED_4X.get(name, name) if V >= (4, 0, 0) else name]
# Materials: only set mat.use_nodes = True when V < (5, 0, 0) (deprecated no-op in 5.x).
# Auto smooth: V >= (4,1): mesh.set_sharp_from_angle(angle=a) / ops.object.shade_smooth_by_angle(angle=a)
#              else: mesh.use_auto_smooth = True; mesh.auto_smooth_angle = a
# Grease Pencil: V >= (5,0): bpy.data.grease_pencils (v3); 4.3–4.5: bpy.data.grease_pencils_v3; <4.3: legacy GPv2
# VSE: V >= (4,4): scene.sequence_editor.strips else .sequences
def set_gn_input(mod, identifier, value):           # 5.2 change (per release notes, untested)
    if V >= (5, 2, 0): getattr(mod.properties.inputs, identifier).value = value
    else: mod[identifier] = value
```

---

## Sources
- Release notes (Python API): https://developer.blender.org/docs/release_notes/{3.0,3.1,3.2,3.3,3.4,3.5,3.6,4.0,4.1,4.2,4.3,4.4,4.5,5.0,5.1,5.2,5.3}/python_api/
- API change log: https://docs.blender.org/api/5.0/change_log.html
- Gotchas: https://docs.blender.org/api/current/info_gotchas_crashes.html , https://docs.blender.org/api/current/info_gotchas_internal_data_and_python_objects.html , https://docs.blender.org/api/current/info_gotchas_threading.html , https://docs.blender.org/api/current/info_gotchas_operators.html , https://docs.blender.org/api/current/info_gotchas_meshes.html
- Extensions: https://docs.blender.org/manual/en/latest/advanced/extensions/getting_started.html
- Official MCP: https://projects.blender.org/lab/blender_mcp (readme.md, readme_tools.rst), https://www.blender.org/lab/mcp-server/ ; comparison: https://www.strayspark.studio/blog/official-blender-mcp-server-comparison-2026
- Community MCP: https://github.com/ahujasid/blender-mcp (addon.py) → ahujasid/mcp-for-blender
- bpy on PyPI: https://pypi.org/project/bpy/
- Real-world 5.0 breakage reports: https://github.com/dtzxporter/cast/issues/97 (action.fcurves), https://github.com/LuxCoreRender/BlendLuxCore/issues/1049
- Local verification: `blender.exe -b --factory-startup -P probeN.py` on Blender 5.1.1 (b70da489d7f4), Windows 11, RTX 3060.
