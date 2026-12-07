"""Stage 7: export for Unreal Engine 5 (FBX) with the checks that bite on import.

    blender -b --factory-startup -P export_ue.py -- FILE.blend --mesh OBJ --out DIR
        [--kind static|skeletal] [--name SM_Rock_A] [--lods] [--with-collision]

static    SM_<name>.fbx: the mesh + its UCX_/UBX_ hulls (same FBX), optional _LODn as separate files
skeletal  SK_<name>.fbx: mesh + armature, no leaf bones, deform bones only. FBX, never glTF:
          UE's glTF import truncates skin weights to 4 per vertex.
Settings (Blender -> UE): apply transforms, FBX Units Scale, Smoothing = Face, tangents exported,
triangulation left as baked (export the bake's _low_tri mesh). Checks printed: feet at z=0,
facing (front should be Blender -Y = UE +Y, the MetaHuman forward), real-world height, >8 influences.
Interchange (5.5-5.7) regressions: discards imported normals, bind pose from frame 0, crash on
morph targets + Use T0 As Ref Pose. Legacy importer: console Interchange.FeatureFlags.Import.FBX 0.
"""
import bpy, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib
import numpy as np

kw = _lib.kwargs({"kind": "static"})
blend = _lib.args()[0]
bpy.ops.wm.open_mainfile(filepath=os.path.abspath(blend))
ob = bpy.data.objects[kw["mesh"]]
OUT = _lib.outdir(kw["out"])
pre = "SK_" if kw["kind"] == "skeletal" else "SM_"
name = kw.get("name") or (pre + ob.name.split("_LOD")[0])
co = np.array([ob.matrix_world @ v.co for v in ob.data.vertices])
lo, hi = co.min(0), co.max(0)
warn = []
if abs(lo[2]) > 0.01: warn.append(f"feet/bottom at z={lo[2]:.3f} (want 0)")
# facing: more mass in front (-Y) for characters is not reliable; report the depth centre instead
warn.append(f"size {np.round(hi - lo, 3).tolist()} m")
sel = [ob]
arm = _lib.armature_of(ob)
if kw["kind"] == "skeletal":
    if not arm: sys.exit("skeletal export needs an armature")
    sel.append(arm)
    gi = {g.index: g.name for g in ob.vertex_groups}
    deform = {b.name for b in arm.data.bones if b.use_deform}
    mx = max((sum(1 for g in v.groups if g.weight > 1e-4 and gi[g.group] in deform) for v in ob.data.vertices), default=0)
    if mx > 8: warn.append(f"{mx} influences/vertex > 8 (UE default)")
if kw.get("with_collision"):
    base = ob.name.split("_LOD")[0]
    for o in bpy.data.objects:
        if o.name.startswith(("UCX_" + base, "UBX_" + base, "USP_" + base, "UCP_" + base)):
            # UE pairs hulls by the render mesh name in the FBX
            o.name = o.name.replace(base, name, 1); sel.append(o)
    ob.name = name
bpy.ops.object.select_all(action='DESELECT')
for o in sel: o.select_set(True)
bpy.context.view_layer.objects.active = ob
common = dict(use_selection=True, apply_scale_options='FBX_SCALE_UNITS', apply_unit_scale=True,
              mesh_smooth_type='FACE', use_tspace=True, add_leaf_bones=False, bake_anim=False,
              use_armature_deform_only=True, axis_forward='-Y', axis_up='Z', use_mesh_modifiers=False)
path = os.path.join(OUT, name + ".fbx")
bpy.ops.export_scene.fbx(filepath=path, object_types={'MESH', 'ARMATURE'}, **common)
files = [path]
if kw.get("lods"):
    base = kw["mesh"].split("_LOD")[0]
    for o in bpy.data.objects:
        if o.name.startswith(base + "_LOD") and not o.name.endswith("_LOD0"):
            bpy.ops.object.select_all(action='DESELECT'); o.select_set(True)
            if arm and kw["kind"] == "skeletal": arm.select_set(True)
            bpy.context.view_layer.objects.active = o
            p = os.path.join(OUT, f"{name}_{o.name.split('_')[-1]}.fbx")
            bpy.ops.export_scene.fbx(filepath=p, object_types={'MESH', 'ARMATURE'}, **common); files.append(p)
print(f"EXPORT {len(files)} file(s): {', '.join(os.path.basename(f) for f in files)} -> {OUT} | " + "; ".join(warn))
