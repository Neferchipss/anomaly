"""Stage 4: bake the high-poly onto the low (Cycles, GPU): normal (tangent, MikkT), AO, optional colour.

    blender -b --factory-startup -P bake.py -- LOW[::OBJ] HIGH[::OBJ] --out DIR [--name asset]
        [--res 2048] [--maps normal,ao] [--cage 0.006] [--ray 0.012] [--colour]

--cage/--ray are fractions of the low's bbox diagonal (extrusion / max ray distance); the bear
body baked clean at cage 0.012 m / ray 0.03 m on a 2.2 m model.
--colour bakes the high's base colour (texture re-projection after a voxel rebuild lost the UVs).
MikkT sync rule: the low is TRIANGULATED here (beauty quads) and saved as DIR/<name>_low_tri.blend:
export THAT mesh, never re-triangulate after baking. Normal maps are OpenGL (Y+), as glTF/our
engine want; UE wants DirectX: flip green on import (or the texture's Flip Green Channel).
Prints the % of normal-map texels tilted > 70 degrees (missed / wrong-side rays) as the bake check.
Texture sets (face attr uv_set from uv_seams_parts): one image per set and map, DIR/<name>_<set>_<map>.png,
each at the set's own size (object prop uv_set_tex; --res overrides all). Every set is shifted from
its UDIM tile into 0-1 only for the bake (one material + image per set, so one bake call writes all),
then put back; the per-set material slots are restored for export (M_<name>_<Set>).
"""
import bpy, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib
import numpy as np

kw = _lib.kwargs({"res": "2048", "maps": "normal,ao", "cage": "0.006", "ray": "0.012", "name": "asset"})
a = _lib.args()
OUT = _lib.outdir(kw["out"]); RES = int(kw["res"]); NAME = kw["name"]
_lib.clear_scene()
low = _lib.load(a[0]); high = _lib.load(a[1])
for m in list(low.modifiers):
    if m.type == 'ARMATURE': low.modifiers.remove(m)
if not low.data.uv_layers:
    sys.exit("low has no UVs: run uv_unwrap.py first")
sc = bpy.context.scene; sc.render.engine = 'CYCLES'; sc.cycles.samples = 64
prefs = bpy.context.preferences.addons["cycles"].preferences
for kind in ("OPTIX", "CUDA"):
    try:
        prefs.compute_device_type = kind; prefs.get_devices()
        if any(d.type == kind for d in prefs.devices):
            for d in prefs.devices: d.use = d.type == kind
            sc.cycles.device = 'GPU'; break
    except TypeError:
        pass
_lib.select_only(low)
t = low.modifiers.new("tri", 'TRIANGULATE'); t.quad_method = 'BEAUTY'; t.keep_custom_normals = True
bpy.ops.object.modifier_apply(modifier=t.name)
co = np.array([low.matrix_world @ v.co for v in low.data.vertices])
diag = float(np.linalg.norm(co.max(0) - co.min(0)))
me = low.data
SETS = [x for x in str(low.get("uv_sets", "")).split(",") if x] if "uv_set" in me.attributes else []
if SETS:
    fset = np.zeros(len(me.polygons), np.int32); me.attributes["uv_set"].data.foreach_get("value", fset)
    STEX = [int(x) for x in str(low.get("uv_set_tex", "")).split(",") if x] or [RES] * len(SETS)
    if kw.get("res_all"): STEX = [RES] * len(SETS)
    keep_mats = [m.name for m in me.materials]
    lset = np.zeros(len(me.loops), np.int32)
    for p in me.polygons: lset[p.loop_start:p.loop_start + p.loop_total] = fset[p.index]
    def uv_shift(sign):
        uv = np.zeros(len(me.loops) * 2); me.uv_layers.active.data.foreach_get("uv", uv); uv = uv.reshape(-1, 2)
        uv[:, 0] -= sign * lset; me.uv_layers.active.data.foreach_set("uv", uv.ravel())
    uv_shift(+1)                                         # every set into 0-1 for the bake
else:
    SETS, STEX, keep_mats = ["" ], [RES], []
me.materials.clear()
img_nodes = []
for k, st in enumerate(SETS):
    mat = bpy.data.materials.new("bake_" + (st or "all")); mat.use_nodes = True; me.materials.append(mat)
    n_ = mat.node_tree.nodes.new("ShaderNodeTexImage"); mat.node_tree.nodes.active = n_; img_nodes.append(n_)
if keep_mats:   # after the slots exist: clearing materials resets every face to slot 0
    me.polygons.foreach_set("material_index", fset)
bpy.ops.object.select_all(action='DESELECT'); high.select_set(True); low.select_set(True)
bpy.context.view_layer.objects.active = low
bk = sc.render.bake
bk.use_selected_to_active = True; bk.cage_extrusion = float(kw["cage"]) * diag
bk.max_ray_distance = float(kw["ray"]) * diag; bk.margin = max(4, RES // 256); bk.margin_type = 'EXTEND'
done = []
maps = kw["maps"].split(",") + (["colour"] if kw.get("colour") else [])
for mp in maps:
    imgs = []
    for k, st in enumerate(SETS):
        img = bpy.data.images.new(f"{NAME}{'_' + st if st else ''}_{mp}", STEX[k], STEX[k], float_buffer=(mp == "normal"))
        img.colorspace_settings.name = "sRGB" if mp == "colour" else "Non-Color"
        img_nodes[k].image = img; imgs.append(img)
    if mp == "normal":
        bk.normal_space = 'TANGENT'
        bpy.ops.object.bake(type='NORMAL')
    elif mp == "ao":
        bpy.ops.object.bake(type='AO')
    elif mp == "colour":
        bk.use_pass_direct = bk.use_pass_indirect = False; bk.use_pass_color = True
        bpy.ops.object.bake(type='DIFFUSE')
    sc.render.image_settings.color_depth = '16' if mp == "normal" else '8'
    bads = []
    for img in imgs:
        path = os.path.join(OUT, img.name + ".png")
        img.filepath_raw = path; img.file_format = 'PNG'
        img.save_render(path, scene=sc)
        if mp == "normal":
            px = np.array(img.pixels[:]).reshape(-1, 4)
            cov = px[:, 3] > 0
            z = px[cov, 2] * 2 - 1
            bads.append(float(100 * np.mean(z < np.cos(np.radians(70)))) if cov.any() else 0)
    if mp == "normal": normal_bad = max(bads)
    done.append(mp)
low.data.materials.clear()
if keep_mats:                                            # back to UDIM tiles + the per-set slots
    uv_shift(-1)
    for nm_ in keep_mats: low.data.materials.append(bpy.data.materials.get(nm_) or bpy.data.materials.new(nm_))
    low.data.polygons.foreach_set("material_index", fset)
_lib.select_only(low)
bpy.data.objects.remove(high)
_lib.save_blend(os.path.join(OUT, f"{NAME}_low_tri.blend"))
print(f"BAKE {', '.join(done)} @ " + ("/".join(f"{st}:{t}" for st, t in zip(SETS, STEX)) if SETS[0] else str(RES)) + f" -> {OUT}" + (f" | normal texels tilted >70deg: {normal_bad:.3f}%" if "normal" in done else "")
      + f" | export {NAME}_low_tri.blend (baked triangulation)")
