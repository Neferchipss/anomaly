"""Game-budget pass for the Brute (#848): opens the full-detail art-src/enemies/brute/brute.blend (~21k tris, NOT saved
back), decimates each rigid part to a per-part triangle budget so the visible model is <= 8,000 tris, and exports
game/art/enemies/brute/brute.glb, with the textures downscaled to 1024 px (the enemy texture budget). Pivots,
names, parents, materials and UVs are untouched. The
stump and the burst variants are already tiny and stay as they are.

Run:  node scripts/agent-tools.mjs blender  with .swarm/blender.json (write it first, the tool reuses the last one)
      { "file": "art-src/enemies/brute/brute.blend", "script": "game/enemies/brute/art_tools/optimise_brute.py" }
"""
import os
import sys
import traceback

import bmesh
import bpy

# The repo root is found from the opened .blend (art-src/enemies/brute/brute.blend).
HERE = os.path.dirname(os.path.abspath(bpy.data.filepath)) if bpy.data.filepath else os.getcwd()
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
GLB = os.path.join(ROOT, "game", "art", "enemies", "brute", "brute.glb")

# Target triangles per part. Silhouette parts (torso, legs, gatling, drum, tank) keep the most.
BUDGET = {
    "body": 900, "torso": 1500, "head": 600,
    "leg_fl": 420, "leg_fr": 420, "leg_rl": 420, "leg_rr": 420,
    "gatling_arm": 1150, "gatling_barrel": 450, "feed_drum": 520, "rear_tank": 320,
}
MAX_TEXTURE_PX = 1024


def tris(ob):
    me = ob.to_mesh()
    me.calc_loop_triangles()
    n = len(me.loop_triangles)
    ob.to_mesh_clear()
    return n


def main():
    total = 0
    for name, target in BUDGET.items():
        ob = bpy.data.objects[name]
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        me = ob.data
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.triangulate(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        before = tris(ob)
        mod = ob.modifiers.new("dec", "DECIMATE")
        mod.decimate_type = "COLLAPSE"
        mod.ratio = min(1.0, target / max(before, 1))
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
        after = tris(ob)
        total += after
        print("PART %-15s %5d -> %5d (target %d)" % (name, before, after, target))
    print("TOTAL shown tris", total)
    for img in bpy.data.images:
        w, h = img.size
        if max(w, h) > MAX_TEXTURE_PX:
            scale = MAX_TEXTURE_PX / max(w, h)
            img.scale(round(w * scale), round(h * scale))
            img.pack()
            print("IMAGE %s %dx%d -> %dx%d" % (img.name, w, h, img.size[0], img.size[1]))
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_yup=True, export_apply=True,
                              export_extras=True, export_attributes=False)
    print("EXPORTED", GLB, os.path.getsize(GLB))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    sys.stdout.flush()
    raise
