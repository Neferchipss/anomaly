"""Bakes page 2's arm and hand (hand_arm.glb) in Blender: capsules voxel-remeshed into one skin,
with two shape keys, "spread" (panel 5) and "grip" (panel 7).
Coordinates below are Godot's: the arm lies along +X, palm up (+Y): shoulder x = -0.45, elbow -0.12, wrist 0.17.
Run: node scripts/agent-tools.mjs blender  (.swarm/blender.json: {"script": "game/ui/cinematic/opening/page2/bake_hand.py"})
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

V = Vector
# a, b, radius a, radius b, flatten (y scale)
ARM = [
    ((-0.45, 0, 0), (-0.30, 0, 0), 0.052, 0.056, 0.9),
    ((-0.30, 0, 0), (-0.13, -0.004, 0), 0.056, 0.035, 0.9),
    ((-0.13, -0.004, 0), (-0.055, 0, 0), 0.035, 0.047, 0.85),
    ((-0.055, 0, 0), (0.155, -0.002, 0), 0.047, 0.027, 0.82),
    ((0.155, -0.002, 0), (0.185, -0.002, 0), 0.027, 0.027, 0.7),
    ((0.180, 0, -0.012), (0.262, 0, -0.033), 0.023, 0.017, 0.62),
    ((0.180, 0, -0.004), (0.268, 0, -0.011), 0.024, 0.017, 0.62),
    ((0.180, 0, 0.004), (0.268, 0, 0.012), 0.024, 0.017, 0.62),
    ((0.180, 0, 0.012), (0.260, 0, 0.034), 0.023, 0.016, 0.62),
]
# base, tip, radius base, radius tip, spread angle (about Y), curl angle
FINGERS = [
    ((0.262, 0.0, -0.036), (0.325, 0.004, -0.046), 0.0105, 0.0078, -0.30, 1.9),
    ((0.268, 0.0, -0.0125), (0.352, 0.004, -0.015), 0.0110, 0.0080, -0.09, 2.0),
    ((0.268, 0.0, 0.0125), (0.358, 0.004, 0.015), 0.0110, 0.0080, 0.09, 2.0),
    ((0.262, 0.0, 0.036), (0.343, 0.004, 0.046), 0.0105, 0.0078, 0.28, 2.0),
    ((0.198, -0.002, 0.026), (0.262, 0.006, 0.082), 0.0170, 0.0090, 0.45, -1.0),
]


def to_blender(p):
    return V((p[0], -p[2], p[1]))


def to_godot(p):
    return V((p[0], p[2], -p[1]))


def capsule(bm, a, b, ra, rb, flat):
    a, b = V(a), V(b)
    steps = max(int((b - a).length / (min(ra, rb) * 0.2)), 2)
    for i in range(steps + 1):
        h = i / steps
        centre = a.lerp(b, h)
        r = ra + (rb - ra) * h
        made = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
        for v in made["verts"]:
            off = to_godot(v.co) * r
            off.y *= flat
            v.co = to_blender(centre + off)


bpy.ops.wm.read_factory_settings(use_empty=True)
bm = bmesh.new()
for c in ARM:
    capsule(bm, *c)
for f in FINGERS:
    capsule(bm, f[0], f[1], f[2], f[3], 0.9)
mesh = bpy.data.meshes.new("hand_arm")
bm.to_mesh(mesh)
bm.free()
obj = bpy.data.objects.new("HandArm", mesh)
bpy.context.scene.collection.objects.link(obj)
bpy.context.view_layer.objects.active = obj
obj.select_set(True)

remesh = obj.modifiers.new("remesh", "REMESH")
remesh.mode = "VOXEL"
remesh.voxel_size = 0.0031
smooth = obj.modifiers.new("smooth", "SMOOTH")
smooth.factor = 0.5
smooth.iterations = 6
bpy.ops.object.modifier_apply(modifier="remesh")
bpy.ops.object.modifier_apply(modifier="smooth")
for poly in obj.data.polygons:
    poly.use_smooth = True

obj.shape_key_add(name="Basis")
spread = obj.shape_key_add(name="spread")
grip = obj.shape_key_add(name="grip")
UP = V((0, 1, 0))
for i, vert in enumerate(obj.data.vertices):
    p = to_godot(vert.co)
    best, found, along = 1.0, None, 0.0
    for f in FINGERS:
        base, tip = V(f[0]), V(f[1])
        ab = tip - base
        h = min(max((p - base).dot(ab) / ab.length_squared, 0.0), 1.0)
        dist = (p - base - ab * h).length - (f[2] + (f[3] - f[2]) * h)
        if dist < best:
            best, found, along = dist, f, (p - base).dot(ab) / ab.length_squared
    if found is None or best > 0.006 or along <= 0.0:
        continue
    base, tip = V(found[0]), V(found[1])
    fan = Matrix.Rotation(-found[4] * min(along / 0.3, 1.0), 3, UP)
    spread.data[i].co = to_blender(base + fan @ (p - base) + V((0, 0.012 * along * along, 0)))
    # curl: each cross-section turns more the further along the finger it sits
    axis = (tip - base).normalized()
    hinge = axis.cross(UP).normalized()
    length, total = (tip - base).length, found[5]
    s = min(max(along, 0.0), 1.15) * length
    angle = total * s / length
    radius = length / total
    centre = base + axis * (radius * math.sin(angle)) + UP * (radius * (1.0 - math.cos(angle)))
    grip.data[i].co = to_blender(centre + Matrix.Rotation(angle, 3, hinge) @ (p - (base + axis * s)))

# the run's working folder is the repo root
out = os.path.abspath("game/ui/cinematic/opening/page2/hand_arm.glb")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_morph=True,
                          export_morph_normal=True, export_materials="NONE", export_animations=False)
print("verts=%d faces=%d out=%s" % (len(obj.data.vertices), len(obj.data.polygons), out))
