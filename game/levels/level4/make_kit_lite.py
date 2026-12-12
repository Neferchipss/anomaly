"""Lite copies of the three costly base08 small pieces Level 4 uses (#858): same artists' geometry, same size and origin,
collapsed to a few hundred triangles so the level stays inside `test_perf_budget.gd`'s 400,000.

Run:  node scripts/agent-tools.mjs blender
with  .swarm/blender.json = {"file": "art-src/env/kit_base08/base08.blend", "script": "game/levels/level4/make_kit_lite.py"}
"""
import os

import bmesh
import bpy

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SRC = os.path.join(REPO, "game", "art", "env", "kit_base08")
OUT = os.path.join(REPO, "game", "levels", "level4", "kit_lite")
TARGETS = {"b08_window_frame_square": 170, "b08_pylon_post": 90}


def tris(mesh):
    mesh.calc_loop_triangles()
    return len(mesh.loop_triangles)


os.makedirs(OUT, exist_ok=True)
for name, target in TARGETS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, name + ".glb"))
    obj = next(o for o in bpy.context.scene.objects if o.type == "MESH")
    before = tris(obj.data)
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    # glTF import splits vertices on every hard edge: weld them so the collapse can cross faces
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
    bmesh.ops.dissolve_limit(bm, angle_limit=0.09, verts=bm.verts, edges=bm.edges, delimit={"UV"})
    bm.to_mesh(obj.data)
    bm.free()
    now = tris(obj.data)
    if now > target:
        mod = obj.modifiers.new("collapse", "DECIMATE")
        mod.ratio = target / now
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)
    for poly in obj.data.polygons:
        poly.use_smooth = False
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + "_lite.glb"), export_format="GLB",
                              export_materials="NONE", export_yup=True)
    print("LITE %s: %d -> %d tris" % (name, before, tris(obj.data)))
