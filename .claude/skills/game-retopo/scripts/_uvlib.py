"""Shared Blender UV helpers: face selection, unwrap, per-face density weights, packing.

Packing rules (research): CONCAVE shape + AXIS_ALIGNED rotation (Blender's default rotate_method
is ANY = free rotation, which leaves grain/trims skewed; CONCAVE + CARDINAL packs against the
outline, bug #108335). Margin method FRACTION = pad_px / tex_px is pixel exact.
UVPackmaster (if installed) is used when packer="uvpm"; anything else falls back to Blender.
"""
import bpy, os
import numpy as np


def select_faces(ob, mask):
    bpy.ops.object.mode_set(mode='OBJECT')
    ob.data.polygons.foreach_set("select", np.asarray(mask, bool))
    bpy.ops.object.mode_set(mode='EDIT')


def unwrap(ob, mask, method="MINIMUM_STRETCH", smart_angle=66.0):
    select_faces(ob, mask)
    bpy.ops.uv.select_all(action='SELECT')
    if method == "SMART":
        import math
        bpy.ops.uv.smart_project(angle_limit=math.radians(smart_angle), island_margin=0.0, area_weight=0.0,
                                 correct_aspect=True, scale_to_bounds=False)
    else:
        bpy.ops.uv.unwrap(method=method, margin=0.0, correct_aspect=True, fill_holes=True, no_flip=True)
    bpy.ops.object.mode_set(mode='OBJECT')


def set_weights(ob, wf):
    """Write the face attribute uv_weight (linear density multiplier) the grader reads."""
    me = ob.data
    if "uv_weight" in me.attributes:
        me.attributes.remove(me.attributes["uv_weight"])
    at = me.attributes.new("uv_weight", 'FLOAT', 'FACE')
    at.data.foreach_set("value", np.asarray(wf, np.float32))


def apply_weights(ob):
    """Average island scale, then scale each face's UVs by its uv_weight around the island centre
    (islands are uniform-weight by construction: weights come from parts and parts are islands)."""
    me = ob.data
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale()
    bpy.ops.object.mode_set(mode='OBJECT')
    if "uv_weight" not in me.attributes:
        return
    wf = np.zeros(len(me.polygons)); me.attributes["uv_weight"].data.foreach_get("value", wf)
    uv = np.zeros(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
    for p in me.polygons:
        k = wf[p.index]
        if abs(k - 1) > 1e-4:
            li = list(p.loop_indices); uv[li] *= k     # scaling about the origin keeps islands intact
    me.uv_layers.active.data.foreach_set("uv", uv.ravel())


def uvpm_available():
    """True if UVPackmaster's operators exist. _lib.clear_scene() (read_factory_settings) unloads user
    add-ons, so re-enable the installed extension here; run Blender WITHOUT --factory-startup."""
    if not any("uvpackmaster" in n.lower() for n in dir(bpy.ops)):
        import addon_utils
        for m in addon_utils.modules():
            if "uvpackmaster" in m.__name__:
                try:
                    addon_utils.enable(m.__name__, default_set=True)
                except Exception as e:
                    print(f"  UVPackmaster enable failed: {e}")
                break
    ok = any("uvpackmaster" in n.lower() for n in dir(bpy.ops))
    if not ok:
        print("  UVPackmaster NOT available (not installed, or Blender ran with --factory-startup); using Blender")
    return ok


def pack(ob, tex=2048, pad=8, rotate="AXIS_ALIGNED", packer="blender", fmask=None):
    """Pack islands into 0-1 with pixel-exact padding (only faces in fmask, if given).
    Returns the packer actually used."""
    bpy.context.scene.tool_settings.use_uv_select_sync = False
    bpy.ops.object.mode_set(mode='EDIT')
    if fmask is None:
        bpy.ops.mesh.select_all(action='SELECT')
    else:
        import bmesh
        bm = bmesh.from_edit_mesh(ob.data); bm.faces.ensure_lookup_table()
        for f in bm.faces: f.select_set(bool(fmask[f.index]))
        bmesh.update_edit_mesh(ob.data)
    bpy.ops.uv.select_all(action='SELECT')
    used = "blender"
    if packer == "uvpm" and uvpm_available():
        ns = [n for n in dir(bpy.ops) if "uvpackmaster" in n.lower()][0]
        mod = getattr(bpy.ops, ns)
        try:
            sc = bpy.context.scene
            sp = getattr(sc, "uvpm4_props", None) or getattr(sc, "uvpm3_props", None)
            mp = getattr(sp, "default_main_props", sp)      # UVPM4 keeps pack settings here
            def put(name, val):
                if hasattr(mp, name): setattr(mp, name, val)
            put("pixel_margin_enable", True); put("pixel_margin", int(pad))
            put("pixel_margin_tex_size", int(tex)); put("margin", pad / tex)
            put("precision", 1000)
            put("rotation_enable", rotate != "NONE")
            put("rotation_step", 90 if rotate == "AXIS_ALIGNED" else int(os.environ.get("UVPM_ROT_STEP", "15")))
            put("heuristic_enable", True); put("heuristic_search_time", int(os.environ.get("UVPM_SEARCH_S", "10")))
            getattr(mod, "pack")(mode_id="pack.single_tile", pack_op_type='0')
            pr = bpy.context.preferences.addons.get("bl_ext.user_default.uvpackmaster4")
            rc = str(getattr(pr.preferences, "engine_retcode", "")) if pr else ""
            msg = getattr(pr.preferences, "engine_status_msg", "") if pr else ""
            print(f"  UVPackmaster retcode={rc} status={msg!r}")
            used = ns
        except Exception as e:                      # fall back, but say so
            print(f"  UVPackmaster pack failed ({e.__class__.__name__}: {e}); using Blender")
    if used == "blender":
        kw = dict(udim_source='CLOSEST_UDIM', rotate=rotate != "NONE", shape_method='CONCAVE',
                  margin_method='FRACTION', margin=pad / tex)
        if rotate != "NONE":
            kw["rotate_method"] = rotate
        bpy.ops.uv.pack_islands(**kw)
    bpy.ops.object.mode_set(mode='OBJECT')
    return used


def pack_sets(ob, fset, texs, pad=8, rotate="AXIS_ALIGNED", packer="blender"):
    """Texture sets: pack each set (face index array fset, 0..K-1) into its own UDIM tile 1001+k
    (u in [k, k+1]) at its own texture size. Sets are packed last-first, each in 0-1 while the
    others are parked far away, then moved to their tile. Returns the packer used per set."""
    me = ob.data
    bpy.ops.object.mode_set(mode='OBJECT')
    li = np.zeros(len(me.loops), np.int64)
    for p in me.polygons: li[p.loop_start:p.loop_start + p.loop_total] = fset[p.index]
    # fetch the layer on every access: edit-mode round trips (packing) reallocate it
    def get():
        uv = np.zeros(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", uv); return uv.reshape(-1, 2)
    def put(uv):
        me.uv_layers.active.data.foreach_set("uv", uv.ravel())
    def shift(mask, du):
        uv = get(); uv[mask, 0] += du; put(uv)
    shift(np.ones(len(li), bool), 20.0)
    used, done = {}, {}
    for k in sorted(set(fset.tolist()), reverse=True):
        shift(li == k, -20.0)
        used[k] = pack(ob, texs[k], pad, rotate, packer, fmask=fset == k)
        bpy.ops.object.mode_set(mode='OBJECT')
        done[k] = get()[li == k].copy()          # a later pack may move unselected islands
        shift(li == k, 20.0)                     # park it again (UVPackmaster ignores selection here)
    uv = get()
    for k, val in done.items():
        uv[li == k] = val + np.array([float(k), 0.0])
    put(uv)
    return used
