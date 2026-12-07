# Add-on / tool development craft (3.0 → 5.3)

> File map for cross-references in this doc: **01** = `python-api-versions.md`, **02** = `game-pipeline-ue5.md`, **03** = `lookdev-rendering.md`, **04** = `archviz.md` (Part A) + `addon-tooldev.md` (Part B), **05** = `modeling.md`; helper scripts (`mlib.py`, `compat.py`) live in `~/.claude/skills/blender/scripts/`. Research-time scratch paths (`scratch_py/...`) are historical; the tested scripts there are kept in `~/blender-skill-research/scratch_py/`.

**Contents:** B0. API facts by version that matter for tool authors (in addition to 01 §1) · B1. Operator design · B2. PropertyGroups · B3. UI: panels, menus, pies, lists · B4. Keymaps: registration & cleanup · B5. Add-on preferences · B6. `@persistent` handlers, timers & msgbus · B7. Drawing with the `gpu` module (bgl is gone in 5.0) · B8. Shipping node groups, materials & assets with an add-on · B9. Dev loop · B10. Testing add-ons headlessly · B11. Common crash causes (and what to do instead) · B12. Performance for tools · B13. Extension platform specifics (beyond 01 §6) · B14. Tool-dev gotchas & known issues


## PART B — ADD-ON / TOOL DEVELOPMENT CRAFT

### B0. API facts by version that matter for tool authors (in addition to 01 §1)
- **4.1**: `layout.panel()/panel_prop()` collapsible sub-sections without registering subpanels. Enum items on IntProperty. `foreach_set` raises `TypeError` on mismatch. Dynamic node sockets mean you must address sockets by identifier [V 4.1 py notes]. **FileHandler** (drag-and-drop import: `bl_import_operator`, `bl_file_extensions`, `poll_drop`) appears in the 4.1 API docs, and `ImportHelper.poll_file_object_drop` was added around 4.1/4.2 [V docs/PR #116047, #119774; exact version ?].
- **4.2**: extensions (`__package__` everywhere, relative imports, `extension_path_user`, wheels, `bpy.app.online_access`) [V manual addons page].
- **4.4**: **subclasses of Blender types defining `__init__`/`__new__` must call `super().__init__(*args, **kwargs)`** before any data access. This broke e.g. the Substance add-on [V 4.4 py notes; C Adobe forum]. In practice, don't define `__init__` on Operators at all. Initialize in `invoke`.
- **4.4**: polyline/wide-line gpu drawing requires specific attribute formats and primitive types [V].
- **5.0**: **bgl removed**. `Image.bindcode` removed → `gpu.texture.from_image`. GLSL-source shader creation removed (use `GPUShaderCreateInfo`). Image textures drawn in Python need `IMAGE_SCENE_LINEAR_TO_REC709_SRGB` or `draw_texture_2d(is_scene_linear_with_rec709_srgb_target=True)` [V 5.0 py notes]. `UILayout.emboss 'RADIAL_MENU'` → `'PIE_MENU'`. `template_asset_view` removed (use asset shelf). UIList `GRID` layout removed. Some theme props removed. **bpy.props storage split**: no more `ob["my_prop"]` access to RNA-defined props, `set` without `get` is an error, new `get_transform/set_transform` and `READ_ONLY` option. Many bundled util modules made private (`bl_ui_utils`, `rna_info`, `bpy_restrict_state`…) [V].
- **5.2**: GN modifier inputs via `mod.properties.inputs` (01). Asset-library index offset (01).
- **5.3**: `PropertyGroup`'s default **`name` property is read-only**; subclasses may define their own `name` [V 5.3 release index; impact on `coll.add().name = ...` patterns: verify ?]. `UILayout.label_multiline()`, `property_split_factor`. `auto_keymap` arg on `invoke_popup/popover/call_panel`. `WindowManager.undo_stack` (read-only), `try_activate_rna_button()`. `gpu.types.GPUStorageBuf`. `GPUBatch.draw_instanced` prefers `gpu_InstanceIndex`. `bpy.data.all_ids` order is now an internal detail, so don't rely on it [V 5.3 py notes]. **Vulkan default** on Win/Linux.

### B1. Operator design
```python
import bpy
from bpy.props import FloatProperty, EnumProperty

class ARCH_OT_add_wall(bpy.types.Operator):
    """Add a wall along the selected edges"""          # docstring = tooltip
    bl_idname = "arch.add_wall"                         # <category>.<lower_snake>; category ≤ ~ 'arch'
    bl_label = "Add Wall"
    bl_options = {'REGISTER', 'UNDO'}                   # REGISTER → redo panel (F9); UNDO → undo push

    height: FloatProperty(name="Height", default=2.7, min=0.0, unit='LENGTH', subtype='DISTANCE')
    mode: EnumProperty(items=[('CENTER', "Center", ""), ('INSIDE', "Inside", "")], default='CENTER')

    @classmethod
    def poll(cls, context):
        ob = context.active_object
        if not (ob and ob.type == 'MESH'):
            cls.poll_message_set("Active object must be a mesh")   # 3.0+: shown in disabled tooltip
            return False
        return True

    def invoke(self, context, event):
        # read prefs / scene defaults, then either run or open a dialog
        return context.window_manager.invoke_props_dialog(self)   # or: return self.execute(context)

    def execute(self, context):
        try:
            ...  # data API work only; no bpy.ops in loops
        except Exception as e:
            self.report({'ERROR'}, f"Add Wall failed: {e}")
            return {'CANCELLED'}
        self.report({'INFO'}, "Wall added")
        return {'FINISHED'}
```
- **poll** must be cheap and side-effect free. It runs on every UI redraw for each button and menu entry. Never touch files or the network there [K].
- **execute must be re-runnable** from stored properties alone. The redo panel re-runs it after undoing, so don't keep state on `self` across calls or depend on the selection changing [K].
- **invoke** gets `event` (mouse coords, modifiers), the place for `fileselect_add`, `invoke_props_dialog` (4.1+ args `title`, `confirm_text`, `cancel_default` [K/?]), `invoke_confirm`, `invoke_popup`, or modal start.
- **Undo flags** [V enum]: `UNDO` (push on finish; required when data changes), `UNDO_GROUPED` + `bl_undo_group` (merge repeats), `INTERNAL` (hide from search), `BLOCKING`, `GRAB_CURSOR(_X/_Y)`, `DEPENDS_ON_CURSOR` + `bl_cursor_pending`, `PRESET`, `MODAL_PRIORITY`, `MACRO`.
- **Data changed without an undo push → undo/redo crash** [V gotchas]. If a timer, handler, or msgbus callback must modify data, call `bpy.ops.ed.undo_push(message="...")` afterwards, or route the change through an operator [K].
- `report()`: `{'INFO'}`, `{'WARNING'}`, `{'ERROR'}` (in modal/invoke an ERROR shows a popup), `{'OPERATOR'}`. Reports also land in the Info editor, so scripts can read `wm.reports` (5.0+ unique ids, per 01).
- `description(cls, context, properties)` classmethod for dynamic tooltips. `check()` → return True to redraw dialogs. `cancel()` for modal cleanup.
- **Modal pattern**:
```python
class ARCH_OT_measure(bpy.types.Operator):
    bl_idname = "arch.measure"; bl_label = "Measure"; bl_options = {'REGISTER', 'UNDO', 'BLOCKING'}
    def invoke(self, context, event):
        if context.area.type != 'VIEW_3D':
            self.report({'WARNING'}, "View3D only"); return {'CANCELLED'}
        self._h = bpy.types.SpaceView3D.draw_handler_add(_draw, (self,), 'WINDOW', 'POST_PIXEL')
        self._timer = context.window_manager.event_timer_add(0.1, window=context.window)  # optional
        context.window_manager.modal_handler_add(self)
        return {'RUNNING_MODAL'}
    def modal(self, context, event):
        context.area.tag_redraw()
        if event.type == 'MOUSEMOVE': ...
        elif event.type in {'LEFTMOUSE', 'RET'} and event.value == 'PRESS': return self._finish(context, {'FINISHED'})
        elif event.type in {'RIGHTMOUSE', 'ESC'}: return self._finish(context, {'CANCELLED'})
        elif event.type in {'MIDDLEMOUSE', 'WHEELUPMOUSE', 'WHEELDOWNMOUSE'}: return {'PASS_THROUGH'}  # allow navigation
        return {'RUNNING_MODAL'}
    def _finish(self, context, ret):
        bpy.types.SpaceView3D.draw_handler_remove(self._h, 'WINDOW')
        context.window_manager.event_timer_remove(self._timer)
        context.area.tag_redraw(); return ret
```
Always remove draw handlers and timers on **every** exit path, including exceptions. Wrap `modal` in try/except that calls `_finish` [K].
- Running operators from scripts: `bpy.ops.arch.add_wall('INVOKE_DEFAULT')` to get invoke; default is `EXEC_DEFAULT`. Return value is a set like `{'FINISHED'}`. Use `with context.temp_override(...)` for area-specific ops (01).

### B2. PropertyGroups
```python
class ARCH_PG_wall(bpy.types.PropertyGroup):
    height: bpy.props.FloatProperty(default=2.7, unit='LENGTH', update=lambda s, c: _rebuild(s, c))
    material: bpy.props.PointerProperty(type=bpy.types.Material)       # ID pointer (2.79+)
    openings: bpy.props.CollectionProperty(type=ARCH_PG_opening)        # register ARCH_PG_opening first!
    active_index: bpy.props.IntProperty()
# register: classes in dependency order, then
bpy.types.Object.arch_wall = bpy.props.PointerProperty(type=ARCH_PG_wall)
# unregister: del bpy.types.Object.arch_wall, then unregister classes in reverse
```
- Where to attach: `Scene` (saved per file), `Object`/`Material` (travels with data and links/appends), `WindowManager` (**runtime only, not saved**: good for UI state), and AddonPreferences (per-user, saved in userpref) [K].
- **Register order**: nested PropertyGroups before the groups referencing them. Unregister in reverse (`register_classes_factory` handles the reverse) [K].
- `update=` callbacks: keep them fast, never call operators, and guard against recursion (an update that sets another prop with an update) [V gotchas "abusing RNA property callbacks"].
- 5.0 semantics: `get`/`set` now must be paired (set without get = error). Use `get_transform/set_transform` to transform the stored value. Writing `ob["arch_wall"]` no longer bypasses RNA [V].
- **Dynamic EnumProperty items callback**: Python **must keep a reference to the returned strings** (store the list in a module-level cache). Otherwise you get garbage labels or a crash [K, long-standing doc warning in bpy.props.EnumProperty].
```python
_enum_cache = []
def _items(self, context):
    _enum_cache[:] = [(m.name, m.name, "") for m in bpy.data.materials]
    return _enum_cache
```
- Library overrides: props on overridable data need `override={'LIBRARY_OVERRIDABLE'}` to be editable on overrides (for collection props, also `USE_INSERTION`) [K].
- `options={'SKIP_SAVE'}` on operator props you don't want remembered between invocations. `'HIDDEN'` to hide from the redo panel [K].
- 5.3: the default `name` on PropertyGroup is read-only, so define `name: StringProperty()` yourself if you need writeable names [V notes; behaviour ?].

### B3. UI: panels, menus, pies, lists
```python
class ARCH_PT_main(bpy.types.Panel):
    bl_space_type = 'VIEW_3D'; bl_region_type = 'UI'; bl_category = "Arch"; bl_label = "Arch Tools"
    # bl_parent_id = "ARCH_PT_main" for sub-panels; bl_options = {'DEFAULT_CLOSED'|'HIDE_HEADER'|'INSTANCED'|'HEADER_LAYOUT_EXPAND'}
    @classmethod
    def poll(cls, context): return context.mode == 'OBJECT'
    def draw(self, context):
        layout = self.layout; layout.use_property_split = True; layout.use_property_decorate = False
        ob = context.object
        if ob and hasattr(ob, "arch_wall"):
            layout.prop(ob.arch_wall, "height")
            header, body = layout.panel("arch_openings", default_closed=True)   # 4.1+
            header.label(text="Openings")
            if body:
                body.template_list("ARCH_UL_openings", "", ob.arch_wall, "openings", ob.arch_wall, "active_index")
        layout.operator("arch.add_wall", icon='MOD_BUILD')
```
- **draw() is read-only**: writing to ID data raises "Writing to ID classes in this context is not allowed" [C #89253]. Never call `bpy.ops` or create data in draw. Create missing data lazily in an operator, and draw a button to create it.
- Category: let users rename the tab via a prefs property and re-register the panel (common pattern; `bl_category` is read at registration) [K].
- **Menus**: append into existing menus and always remove on unregister:
```python
def menu_func(self, context): self.layout.operator(ARCH_OT_add_wall.bl_idname, icon='MOD_BUILD')
bpy.types.VIEW3D_MT_mesh_add.append(menu_func)      # unregister: .remove(menu_func)
```
- **Pie menus**:
```python
class ARCH_MT_pie(bpy.types.Menu):
    bl_label = "Arch"
    def draw(self, context):
        pie = self.layout.menu_pie()
        # order of adds = W, E, S, N, NW, NE, SW, SE
        pie.operator("arch.add_wall"); pie.operator("arch.add_door"); ...
# invoke: bpy.ops.wm.call_menu_pie(name="ARCH_MT_pie"); keymap item idname "wm.call_menu_pie", kmi.properties.name = "ARCH_MT_pie"
```
- **UIList** for collections: subclass `bpy.types.UIList`, `draw_item(...)`, optional `filter_items` for custom sort/filter. `layout_type` GRID removed in 5.0 [V].
- Popups: `wm.invoke_popup(self, width=300)`, `wm.popover`, `wm.call_panel(name=...)`. 5.3 `auto_keymap=True` gives accelerator keys [V]. Long help text: `layout.label_multiline()` (5.3+) [V].
- Icons: `bpy.utils.previews` collection for custom PNG icons. Remove with `bpy.utils.previews.remove(pcoll)` in unregister [K].
- Workspace tools: `bpy.utils.register_tool(MyWorkSpaceTool, after=..., separator=True, group=False)` for toolbar tools with gizmo/keymap [K].

### B4. Keymaps: registration & cleanup
```python
addon_keymaps = []
def register_keymaps():
    kc = bpy.context.window_manager.keyconfigs.addon
    if kc is None:          # None in --background → skip
        return
    km = kc.keymaps.new(name="3D View", space_type='VIEW_3D')      # name/space must match an existing keymap
    kmi = km.keymap_items.new("wm.call_menu_pie", type='A', value='PRESS', shift=True, alt=True)
    kmi.properties.name = "ARCH_MT_pie"
    addon_keymaps.append((km, kmi))
def unregister_keymaps():
    for km, kmi in addon_keymaps:
        km.keymap_items.remove(kmi)      # remove items only; the km is shared with other add-ons
    addon_keymaps.clear()
```
- Use `keyconfigs.addon`, not `.user` or `.default`. User edits are stored in the user keyconfig and merged on top [K].
- Common mistakes: calling `km.keymap_items.remove` after the keymap was already freed (double unregister), and keymap names misspelled ("3D View", "Object Mode", "Mesh", "Window", "Screen", "Node Editor") [K].
- Exposing editable keymaps in add-on prefs: `rna_keymap_ui.draw_kmi(...)`. Note `rna_keymap_ui` is still public, unlike the modules made private in 5.0 [?, check the import in 5.x].

### B5. Add-on preferences
```python
class ArchPrefs(bpy.types.AddonPreferences):
    bl_idname = __package__            # extensions: NEVER a literal string (it's bl_ext.<repo>.<id>)
    asset_dir: bpy.props.StringProperty(subtype='DIR_PATH')
    tab_name: bpy.props.StringProperty(default="Arch", update=_retab)
    def draw(self, context): self.layout.prop(self, "asset_dir")
def prefs(): return bpy.context.preferences.addons[__package__].preferences
```
- In a subpackage, `__package__` is `bl_ext.repo.id.sub`. Use `from .. import __package__ as base_package` [V manual].
- Prefs persist only when the user saves preferences (or auto-save prefs is on) [K].
- Writable data (caches, downloaded assets, logs) goes in `bpy.utils.extension_path_user(__package__, path="cache", create=True)`. It's kept across upgrades and removed on uninstall. Never write inside the add-on directory [V].
- Honor `bpy.app.online_access` before any network call; check `bpy.app.online_access_override` for better messages [V].

### B6. `@persistent` handlers, timers & msgbus
```python
from bpy.app.handlers import persistent
_owner = object()

def _on_active_change():
    ...  # light work only; no undo is recorded for changes made here

def _subscribe():
    bpy.msgbus.clear_by_owner(_owner)
    bpy.msgbus.subscribe_rna(key=(bpy.types.LayerObjects, "active"), owner=_owner, args=(), notify=_on_active_change,
                             options={'PERSISTENT'})   # PERSISTENT = survives ID remap, NOT file load

@persistent
def _load_post(filepath):           # load_pre/load_post/save_* receive the filepath ("" for startup) [V]
    _subscribe()                    # msgbus subscriptions are cleared on every file load [V]

def register():
    bpy.app.handlers.load_post.append(_load_post); _subscribe()
def unregister():
    bpy.msgbus.clear_by_owner(_owner)
    if _load_post in bpy.app.handlers.load_post: bpy.app.handlers.load_post.remove(_load_post)
```
- **msgbus fires** for Python API and UI changes. It **does not fire** for viewport transforms (G/R/S modal) or animation. Callbacks run after operators finish, at most once per update. Changes in msgbus callbacks are **not in undo** [V bpy.msgbus doc]. For transforms, use `depsgraph_update_post` and inspect `depsgraph.updates` (`is_updated_transform`, `is_updated_geometry`) [K].
- Handlers without `@persistent` are dropped on file load. Remove only your own on unregister. With reloads, check `if fn not in handlers` by **name**, because reload creates new function objects; filter `[h for h in lst if h.__name__ == fn.__name__]` [V + K].
- `depsgraph_update_post` fires a lot (every viewport change). Bail early, never modify data that re-triggers the depsgraph (infinite loop), and debounce via a timer [K].
- `frame_change_pre` has no updated depsgraph. Rendering runs handlers on other threads, so set **Render > Lock Interface** (`use_lock_interface`) when handlers touch data during render [V handlers doc].
- **Timers**: `bpy.app.timers.register(fn, first_interval=0.5, persistent=True)`. Return seconds to repeat or `None` to stop. Timers have no window/area context, so build a `temp_override(window=..., area=...)` for ops. **Timers never fire in `-b` background** (01 §7.12).

### B7. Drawing with the `gpu` module (bgl is gone in 5.0)
```python
import gpu
from gpu_extras.batch import batch_for_shader
_shader = gpu.shader.from_builtin('POLYLINE_UNIFORM_COLOR')   # 4.0+: no '3D_'/'2D_' prefixes
_batch = None
def build(coords):                                            # rebuild only when data changes
    global _batch; _batch = batch_for_shader(_shader, 'LINES', {"pos": coords})
def draw():
    if _batch is None: return
    gpu.state.blend_set('ALPHA'); gpu.state.depth_test_set('LESS_EQUAL')
    _shader.uniform_float("viewportSize", gpu.state.viewport_get()[2:])
    _shader.uniform_float("lineWidth", 2.0); _shader.uniform_float("color", (1, 0.5, 0, 1))
    _batch.draw(_shader)
    gpu.state.depth_test_set('NONE'); gpu.state.blend_set('NONE')   # always restore state
_handle = bpy.types.SpaceView3D.draw_handler_add(draw, (), 'WINDOW', 'POST_VIEW')   # 'POST_PIXEL' for 2D/HUD
# unregister: bpy.types.SpaceView3D.draw_handler_remove(_handle, 'WINDOW')
```
- Builtins in examples: `UNIFORM_COLOR`, `POLYLINE_UNIFORM_COLOR`, `POINT_UNIFORM_COLOR`, `FLAT_COLOR`, `SMOOTH_COLOR`, `POLYLINE_FLAT/SMOOTH_COLOR` [K], `IMAGE`, `IMAGE_COLOR`, `IMAGE_SCENE_LINEAR_TO_REC709_SRGB` [V gpu doc]. Polyline shaders **must set all uniforms** (viewportSize, lineWidth) or they draw garbage [C doc issue]. 4.4 tightened polyline attribute formats [V].
- Text: `blf.position/size/draw` in `POST_PIXEL`. 3D→2D via `bpy_extras.view3d_utils.location_3d_to_region_2d(region, rv3d, co)` [K].
- Custom shaders: `gpu.types.GPUShaderCreateInfo` + `GPUStageInterfaceInfo` → `gpu.shader.create_from_info`. Raw GLSL-string creation was removed in 5.0. On macOS the GLSL is translated to MSL (a subset; `vertex`, `fragment`, `kernel` reserved) [V]. **5.3 defaults to Vulkan** on Win/Linux. Test custom shaders under both `--gpu-backend vulkan` and `--gpu-backend opengl` [C].
- Draw callbacks must **only draw**: no data writes, no ops, no heavy computation. Precompute batches in operators or handlers. Call `area.tag_redraw()` from the operator, not inside draw (redraw loop) [K].
- Draw-handler removal: keep the handle. If you lose it (e.g., on module reload), it stays until restart (the docs say so) [V]. A known historical crash on `draw_handler_remove` with a stale handle is #86106 [C], so guard with try/except and null the handle.
- Headless: `gpu.init()` (5.x) enables offscreen drawing in `-b` (01). `GPUOffScreen` is freed with its context [V].

### B8. Shipping node groups, materials & assets with an add-on
- Bundle `assets/arch_nodes.blend` inside the add-on (read-only), and load on demand:
```python
import os
def ensure_node_group(name):
    ng = bpy.data.node_groups.get(name)
    if ng and not ng.library: return ng
    path = os.path.join(os.path.dirname(__file__), "assets", "arch_nodes.blend")
    with bpy.data.libraries.load(path, link=False, assets_only=False) as (src, dst):
        dst.node_groups = [n for n in src.node_groups if n == name]
    return bpy.data.node_groups.get(name)   # may be "name.001" if a local one existed → match by a custom prop/UUID instead
```
  - **Append, don't link, for user-editable GN tools.** Link if you want updates to propagate and the add-on path is stable. The extension install path changes per repo and version, so linked paths can break after updates [K].
  - Version your node groups: store `ng["arch_version"] = 3` and upgrade or replace on load_post when older [K].
  - Avoid duplicates: name collisions produce `.001`, so look up by a custom property, not by name [K].
- **Make GN modifiers/tools appear in the Add menus**: mark the node group as an asset with `is_modifier`/`is_tool` flags in the bundled file and expose the folder as an asset library. Either register it in prefs (`context.preferences.filepaths.asset_libraries.new(name=..., directory=...)`, 4.1+) — but this edits user prefs, so ask or offer a button — or (5.3+) ship it as an **asset-library extension** (B13) [V API + K].
- Node group interface: build via `ng.interface.new_socket(name, in_out='INPUT', socket_type='NodeSocketFloat')` (4.0+). Read identifiers back for modifier input setting (5.2 `mod.properties.inputs`, 01) [K].
- Size: wheels and `.blend` assets count toward the extension size. Use `[build] paths_exclude_pattern` to keep source `.blend1` and test files out [V schema].

### B9. Dev loop
- **VS Code "Blender Development"** (`JacquesLucke.blender-development`): commands *Blender: Start*, *Reload Addons*, *Run Script*, *New Addon*. Settings `blender.addon.reloadOnSave`, `blender.executables` (`isDefault`), `blender.environmentVariables` (set `BLENDER_USER_RESOURCES` to an isolated folder), `blender.addon.justMyCode`, `blender.addon.buildTaskName`. **Supports 4.2+ extensions** by linking your folder into a `vscode_development` repo, so the module becomes `bl_ext.vscode_development.<id>`. Breakpoints via debugpy. Status: **"no longer in active feature development"**, bugs still accepted. Gotcha: **uninstalling the linked add-on from Blender Preferences can delete your source**, so remove the link manually [V github README].
- **fake-bpy-module**: `pip install fake-bpy-module-5.1` (also 4.0–4.5, 5.0–5.2, `fake-bpy-module-latest` for main) into the project venv for Pylance completion [V github]. Pylance flags `prop: bpy.props.X()` annotations, so in `.vscode/settings.json` set `"python.analysis.diagnosticSeverityOverrides": {"reportInvalidTypeForm": "none"}` [V developer handbook addon_dev_vscode].
- Reload loop without VS Code: F3 > Reload Scripts (`bpy.ops.script.reload()`), or disable/enable via `bpy.ops.preferences.addon_disable/enable(module="bl_ext.user_default.my_tool")`. Old handlers, timers, and msgbus subscriptions from the previous module persist, so unregister must be thorough (B6) [K].
- Debug flags: `--debug-python`, `faulthandler.enable()` (crash line), `--python-exit-code 1` (01). Python console: `C.object.bl_rna.properties.keys()`, and hover tooltips with Preferences > Interface > **Python Tooltips** + **Developer Extras** (shows operator idnames and data paths; right-click > "Copy Data Path" / "Copy Full Data Path") [K].
- Live agent driving: official Blender Lab MCP (5.1+) covered in 01 §4.
- Reference code: `scripts/startup/bl_ui/*.py` and `scripts/startup/bl_operators/*.py` in the Blender install. These are the canonical UI and operator patterns for the exact version. Text Editor > Templates > Python [K].
- Studio-grade examples: Blender Studio Tools (Asset Pipeline, Blender Kitsu, Anim Cupboard), GPL, at https://studio.blender.org/tools/addons/overview and https://projects.blender.org/studio/blender-studio-tools [C].

### B10. Testing add-ons headlessly
```bash
# isolated user dir so tests never touch real prefs
BLENDER_USER_RESOURCES=/tmp/bl_test blender -b --factory-startup -noaudio --python-exit-code 1 \
  --python tests/run_tests.py -- -q
```
```python
# tests/run_tests.py
import sys, bpy, pytest   # pytest must be installed into Blender's Python (or vendored on sys.path)
bpy.ops.extensions.package_install_files(repo="user_default", filepath="/abs/dist/my_tool-1.0.0.zip", enable_on_install=True)  # [? exact op args; or use CLI below]
sys.exit(pytest.main(sys.argv[sys.argv.index("--")+1:] + ["tests"]))
```
- CLI alternative: `blender -c extension install-file -r user_default --enable dist/my_tool.zip` (01 §6), then run the tests in a second `blender -b` process.
- **pytest-blender** plugin: runs pytest inside Blender's Python (`--blender-executable`), with a GitHub Actions matrix example (download Blender per version, cache it). The docs' examples are old (2.93/3.1), so verify against 5.x [C pypi]. `blender-addon-tester` appears stale (3.4/3.5) [C].
- Design for testability: keep geometry and math in pure-Python or numpy modules (testable without Blender). Write operator tests as `bpy.ops.x.y()` in `-b` with explicit `temp_override` contexts. Panels can't be "drawn" headless, but you can call `Panel.poll` [K + C dev.to].
- Things that don't work headless: timers, `keyconfigs.addon` (None), undo (`ed.undo` poll fails), UI regions unless a startup file with a screen is loaded (01). GPU drawing needs `gpu.init()` (5.x).
- Smoke-test matrix: min supported version (manifest `blender_version_min`), current LTS (4.5, 5.2), latest (5.3). Run `blender -c extension validate` in CI [K].

### B11. Common crash causes (and what to do instead)
| Cause | Why | Fix | Src |
|---|---|---|---|
| Holding `bpy` objects/sub-data across undo, mode switch, file load, collection add/remove | Pointers freed or reallocated (`mode_set` reallocates mesh data; adding items reallocates arrays) | Store names, indices, or a custom-prop UUID; re-fetch each time an operator runs | [V] info_gotchas_crashes |
| Module-level caches of `bpy.types.Object` | Same, plus survive file load | Clear caches in `load_pre`; key by name / `session_uid` [?] | [K] |
| Writing data in `Panel.draw` / gpu draw callbacks / `poll` | Not allowed (error) or redraw loops / crashes | Move writes to operators/handlers | [C] #89253 |
| Modifying data from timers/msgbus/handlers without undo push | Broken undo stack → crash on Ctrl+Z | `bpy.ops.ed.undo_push()` or use an operator | [V] gotchas |
| **Threads calling bpy** | bpy is not thread-safe | Worker thread does I/O and math only, pushes results to `queue.Queue`; a `bpy.app.timers` callback applies them on the main thread | [V] gotchas "Python threads not supported" |
| Dynamic enum strings garbage-collected | C holds pointers to Python strings | Module-level list cache (B2) | [K] |
| Renaming or hiding while iterating `bpy.data.*` / `all_objects` | Re-sort / cache rebuild | Iterate `list(...)` / `[:]` copies | [V] |
| Pointing library data at local data | Undo removes local data | Avoid | [V] |
| `__init__` without `super().__init__` on Blender subclasses | Hard requirement since 4.4 | Don't define `__init__`; or forward args | [V] 4.4 notes |
| `sys.exit()` (argparse) | Exits Blender | Catch `SystemExit` | [V] |
| Stale draw handler after reload | Handle lost | Keep handle in a module that survives, remove in unregister, guard | [V/C] |
| Operators from update callbacks | Undo/loop issues | Don't | [V] |
```python
# thread-safe pattern
import threading, queue
_q = queue.Queue()
def _worker(url):                      # NO bpy here
    data = download(url); _q.put(data)
def _pump():
    while not _q.empty():
        apply_to_scene(_q.get())        # bpy OK: main thread
    return 0.2 if _busy() else None
threading.Thread(target=_worker, args=(u,), daemon=True).start(); bpy.app.timers.register(_pump)
```

### B12. Performance for tools
- Data API over `bpy.ops`. foreach_get/set + numpy (01 §2). `bpy.data.batch_remove(ids)` for mass deletes [K].
- **bmesh** for topology edits; `bmesh.ops.*` are C-fast. Avoid Python loops over `bm.verts` for >100k elements and vectorize via the mesh attribute arrays instead [K].
- Prefer generating **GN node trees** (evaluated in C++, multithreaded) over Python mesh generation for anything parametric that updates interactively. Python only sets inputs (01 §7.25 for 5.2 input API) [K].
- Keep `poll`, `draw`, and `depsgraph_update_post` O(1). Cache expensive lookups and invalidate on msgbus or handlers [K].
- Avoid `view_layer.update()` inside loops; batch then update once. Avoid `context.evaluated_depsgraph_get()` per object; get it once [K].
- Undo memory: huge Python-created meshes in one operator get a big undo step. For importers, `bl_options={'UNDO'}` is still right, but don't create intermediate throwaway meshes (`bpy.data.meshes.remove` them) [K].
- Profile with `cProfile` inside Blender: `import cProfile; cProfile.run("fn()", sort="cumtime")`. Timing with `time.perf_counter()` [K].

### B13. Extension platform specifics (beyond 01 §6)
- **Manifest schema 1.0.0** [V https://developer.blender.org/docs/features/extensions/schema/1.0.0/]:
  - `type`: `"add-on" | "theme" | "asset-library"`.
  - `platforms` from `windows-x64, windows-arm64, macos-x64, macos-arm64, linux-x64` (omit = all).
  - Optional `website`, `copyright` ("2026 Name"), `tags` (approved list).
  - Permissions: add-ons get `files, network, clipboard, camera, microphone`; **asset libraries get `scripts`** (for drivers etc.); themes get none. The value is a short reason with no trailing period.
  - Any key present must be non-empty (omit instead).
  - `[build.generated]` is added by `--split-platforms` and must not appear in source manifests.
- **Wheels** [V manual python_wheels]:
  - Bundle under `./wheels/`, **unmodified from PyPI, including their dependencies**.
  - Binary wheels need one per platform: `pip download pillow --dest ./wheels --only-binary=:all: --python-version=3.13 --platform=win_amd64` (also `manylinux…x86_64`, `macosx_11_0_arm64`). Pure Python: `pip wheel jsmin -w ./wheels`.
  - `blender -c extension build --split-platforms` creates one zip per listed platform, and only for platforms listed in `platforms`, so check every listed platform has a wheel.
  - **Python ABI**: 4.2–5.0 = cp311, **5.1+ = cp313** [per 01]. An extension supporting 4.2–5.3 needs both cp311 and cp313 binary wheels, or separate builds with `blender_version_min/max` (Bonsai does exactly this: `-py311` builds for ≤5.0) [V Bonsai versions].
  - **Conflict policy**: wheels share Python's module namespace, so two extensions that bundle *different versions* of the same package conflict. Only one can be installed and load fails with an error [C projects.blender.org #119681, #106254]. Mitigation: vendor pure-Python deps as a subpackage (`from .vendor import x`).
- **Rules recap** [V manual addons]: relative imports only. Don't touch `__package__`. Don't write into the add-on dir. Self-contained (no runtime pip). Check `bpy.app.online_access`. Prefs `bl_idname = __package__`.
- **Asset-library extensions (5.3+)** [V schema + 5.3 assets notes + manual remote libraries]:
```toml
schema_version = "1.0.0"
id = "arch_furniture_lib"
version = "1.0.0"
name = "Arch Furniture Library"
tagline = "CC0 archviz furniture"
maintainer = "Name <mail@example.com>"
type = "asset-library"
blender_version_min = "5.3.0"          # required minimum for this type
license = ["SPDX:CC0-1.0"]
[asset_library]
remote_url = "https://assets.example.com/arch/"
# [asset_library.auth]
# required = true
# auth_method = "TOKEN"                # only TOKEN supported; can share the extension repo's token
# [permissions]
# scripts = "Assets contain drivers"
```
  - The library itself is a **static-hosted remote asset library**. Put self-contained `.blend` files in a folder (pack textures) and run Blender's `asset_listing generate` command in background (exact invocation per manual, [?] `blender -b -c asset_listing generate .`). This writes `_asset-library-meta.json` (edit name/contact once), `_v1/asset-index.json`, `_v1/assets-NNNNN.json` (≤ ~250 assets/page), and WebP previews. Re-run after any change.
  - Server must send `Content-Length` and ignore query strings (`?hash=`). ETag/Last-Modified are recommended. For a local test: `python -m http.server`.
  - Blender has **no asset version concept**: it only detects "differs from local copy". Per-Blender-version replacements use `asset@b5_3.blend` [V].
  - API: `asset_libraries.new(remote_url=, extension_id=)`, `UserAssetLibrary.extension_id / is_available()`, `AssetLibrary.user_library`, `UserExtensionRepo.use_access_token_for_asset_libraries` [V 5.3 py notes].
  - Multi-file assets are in the schema but not yet supported. Each asset must be one standalone `.blend` [V dev docs].
- Private studio repos: `blender -c extension server-generate --repo-dir=...` produces an index for a self-hosted repo (01 §6). Users add it as a remote repository (optionally with an access token, which 5.3 can share with asset libraries).
- Platform review (extensions.blender.org): GPL-compatible license for add-ons, no obfuscated code, permissions declared, no network without `online_access` check, no self-updaters, no bundled binaries outside wheels [K, per moderation guidelines].

### B14. Tool-dev gotchas & known issues
| # | Symptom | Cause / fix | Ver | Src |
|---|---|---|---|---|
| 1 | `ImportError` / add-on not found after converting to extension | Absolute imports; module is `bl_ext.<repo>.<id>` → relative imports | 4.2+ | [V] |
| 2 | Prefs `KeyError` | `bl_idname` hard-coded instead of `__package__` | 4.2+ | [V] |
| 3 | Add-on crashes on 4.4+ only | `__init__` without `super().__init__(*args, **kwargs)` | 4.4+ | [V] |
| 4 | `ModuleNotFoundError: bgl` | Removed | 5.0 | [V] |
| 5 | `gpu.shader.from_builtin('3D_UNIFORM_COLOR')` fails | Prefix removed → `'UNIFORM_COLOR'` | 4.0 | [C] #114359 |
| 6 | Polyline draws nothing or garbage | Missing `viewportSize`/`lineWidth` uniforms; 4.4 attribute-format rules | 3.x+/4.4 | [V/C] |
| 7 | Drawn images look washed out or too dark | Need scene-linear→sRGB shader | 5.0 | [V] |
| 8 | `scene["myprop"]` returns nothing | bpy.props storage split from IDProperties | 5.0 | [V] |
| 9 | `set=` without `get=` raises | New 5.0 rule; use `set_transform` | 5.0 | [V] |
| 10 | Old custom-prop values duplicated in files | 4.5 files copy IDProps into system props on load; clean old paths carefully (breaks backward compat) | 5.0 | [V] |
| 11 | `import bl_ui_utils` / `rna_info` fails | Made private | 5.0 | [V] |
| 12 | `layout.emboss = 'RADIAL_MENU'` error | Renamed `'PIE_MENU'` | 5.0 | [V] |
| 13 | `template_asset_view` missing | Removed; use asset shelf | 5.0 | [V] |
| 14 | `context.active_file` None in asset shelf | Use `context.asset`; `AssetHandle` removed → `AssetRepresentation` | 5.0 | [V] |
| 15 | GN modifier input setting silently fails | `mod.properties.inputs` | 5.2 | 01 |
| 16 | Wrong asset library selected by index | Index offset ("All", "Essentials") | 5.2 | 01 |
| 17 | `item.name = ...` on PropertyGroup errors | Default `name` read-only; define own `name` | 5.3 | [V notes; ?] |
| 18 | Code relying on `bpy.data.all_ids` order breaks | Order is internal | 5.3 | [V] |
| 19 | Custom shader issues only on some machines | Vulkan default (Win/Linux); test `--gpu-backend opengl` | 5.3 | [C] |
| 20 | Wheel install fails "conflict" | Another extension has a different version of the same wheel → vendor or align | 4.2+ | [C] #119681 |
| 21 | Binary wheel won't import on 5.1+ | cp311 wheel; 5.1 is Python 3.13 | 5.1 | [V Bonsai, 01] |
| 22 | Handler or msgbus duplicates after F3 Reload | Old functions still registered; dedupe by `__name__` | any | [K] |
| 23 | msgbus never fires on G/R/S | By design; use `depsgraph_update_post` | any | [V] |
| 24 | Subscriptions vanish after opening a file | Cleared on load; resubscribe in `@persistent load_post` | any | [V] |
| 25 | Keymaps fail in CI | `keyconfigs.addon is None` in `-b` | any | [K] |
| 26 | VS Code dev link deleted the source | Uninstalling the linked add-on from Prefs | — | [V README] |
| 27 | "Writing to ID classes in this context is not allowed" | Writing in draw/poll/some callbacks | any | [C] #89253 |
| 28 | Pylance red squiggles on props | `reportInvalidTypeForm: none` | — | [V] |
| 29 | `register_class` "can't run in readonly state" from Text Editor | Historical regression | 4.0-era | [C] #112461 |

---


## Primary sources
- Release notes: 5.0 [rendering](https://developer.blender.org/docs/release_notes/5.0/rendering/), [cycles](https://developer.blender.org/docs/release_notes/5.0/cycles/), [python](https://developer.blender.org/docs/release_notes/5.0/python_api/) · 5.1 [cycles](https://developer.blender.org/docs/release_notes/5.1/cycles/) · 5.2 [cycles](https://developer.blender.org/docs/release_notes/5.2/cycles/), [rendering](https://developer.blender.org/docs/release_notes/5.2/rendering/), [assets](https://developer.blender.org/docs/release_notes/5.2/assets/) · 5.3 [index](https://developer.blender.org/docs/release_notes/5.3/), [assets](https://developer.blender.org/docs/release_notes/5.3/assets/), [python](https://developer.blender.org/docs/release_notes/5.3/python_api/), [cycles](https://developer.blender.org/docs/release_notes/5.3/cycles/), [core](https://developer.blender.org/docs/release_notes/5.3/core/) · [4.1 python](https://developer.blender.org/docs/release_notes/4.1/python_api/) · [4.4 python](https://developer.blender.org/docs/release_notes/4.4/python_api/)
- Extensions: [manifest schema 1.0.0](https://developer.blender.org/docs/features/extensions/schema/1.0.0/) · [add-on rules](https://docs.blender.org/manual/en/latest/advanced/extensions/addons.html) · [wheels](https://docs.blender.org/manual/en/latest/advanced/extensions/python_wheels.html) · [remote asset libraries (dev)](https://developer.blender.org/docs/features/asset_system/remote_asset_libraries/) · [remote asset libraries (manual)](https://docs.blender.org/manual/en/5.3/files/asset_libraries/remote_asset_libraries.html) · [wheel conflicts #119681](https://projects.blender.org/blender/blender/issues/119681)
- API: [gotchas/crashes](https://docs.blender.org/api/current/info_gotchas_crashes.html) · [gpu](https://docs.blender.org/api/current/gpu.html) · [msgbus](https://docs.blender.org/api/current/bpy.msgbus.html) · [handlers](https://docs.blender.org/api/current/bpy.app.handlers.html) · [Operator](https://docs.blender.org/api/current/bpy.types.Operator.html) · [operator flags](https://docs.blender.org/api/current/bpy_types_enum_items/operator_type_flag_items.html) · [FileHandler](https://docs.blender.org/api/current/bpy.types.FileHandler.html)
- Manual: [light objects/power table](https://docs.blender.org/manual/en/latest/render/lights/light_object.html) · [light settings/portals](https://docs.blender.org/manual/en/latest/render/cycles/light_settings.html) · [library overrides](https://docs.blender.org/manual/en/latest/files/linked_libraries/library_overrides.html)
- Dev loop: [blender_vscode](https://github.com/JacquesLucke/blender_vscode) · [fake-bpy-module](https://github.com/nutti/fake-bpy-module) · [VS Code handbook](https://developer.blender.org/docs/handbook/extensions/addon_dev_vscode/) · [pytest-blender](https://pypi.org/project/pytest-blender) · [Blender Studio tools](https://studio.blender.org/tools/addons/overview)
- Archviz tools: [Bonsai versions](https://extensions.blender.org/add-ons/bonsai/versions/) · [Archimesh](https://extensions.blender.org/add-ons/archimesh/) · [Archipack setup](https://blender-archipack.gitlab.io/setup.html) · [BagaPie](https://extensions.blender.org/add-ons/bagapie/) · [sketchup_importer](https://github.com/martijnberger/sketchup_importer) · [skppy thread](https://blenderartists.org/t/skppy-and-sketchup-skp-import-export/1649961) · [COLLADA I/O extension thread](https://forum.blender.org/t/collada-i-o-extension/42779) · [Poly Haven plugin](https://polyhaven.com/plugins/blender) · [SketchUp glTF help](https://help.sketchup.com/en/sketchup/working-gltf-files)
- Engines: [Twinmotion geometry formats](https://dev.epicgames.com/documentation/en-us/twinmotion/overview-of-geometry-in-twinmotion) · [Epic: no Blender Datasmith](https://forums.unrealengine.com/t/datasmith-for-blender/258888) · [UE archviz prep tutorial](https://dev.epicgames.com/community/learning/tutorials/YaYm/things-to-consider-when-preparing-archviz-models-for-unreal-engine-5) · Lumen thin-wall leaks: [forum](https://forums.unrealengine.com/t/how-to-get-rid-of-light-leaking-through-the-walls/794248)
