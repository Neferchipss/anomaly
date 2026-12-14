"""#2256: l3_plank_bridge with a gap in its +Z rope rail where the Slanted Bazaar's street ramp lands.
Run: blender -b --factory-startup -P make_plank_bridge_gap.py
The gap is x GAP_X0..GAP_X1 of the bridge (metres); the planks and the other rail are untouched."""

import os

import bmesh
import bpy

GAP_X0, GAP_X1 = 1.5, 4.3
HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "l3_plank_bridge.glb")
OUT = os.path.join(HERE, "l3_plank_bridge_gap.glb")

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)

for obj in [o for o in bpy.context.scene.objects if o.type == "MESH"]:
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    # glTF is Y up, Blender Z up: the bridge's +Z side is Blender -Y.
    for x in (GAP_X0, GAP_X1):
        bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=(x, 0, 0), plane_no=(1, 0, 0))
    gone = []
    for face in bm.faces:
        c = face.calc_center_median()
        if GAP_X0 < c.x < GAP_X1 and c.y < -0.9 and c.z > 0.18:
            gone.append(face)
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bm.to_mesh(obj.data)
    bm.free()
    print("removed %d faces from %s" % (len(gone), obj.name))

bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB")
print("wrote " + OUT)
