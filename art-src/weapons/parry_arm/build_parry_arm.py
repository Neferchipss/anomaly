"""Builds Nine's left forearm for the parry (#2046): sleeve, gloved fist, the torn strap and buckle
from table nine, and a bent scrap plate bolted over the wrist. Run with
`node scripts/agent-tools.mjs blender` from the repo root.

Blender +Z is the arm's length (elbow at the origin, knuckles up); -Y is the side facing the camera
(glTF turns it into Godot +Y up and +Z towards the viewer).
"""

import math
import os
import sys
import traceback

import bmesh
import bpy
from mathutils import Matrix, Vector

# the script sits in art-src/weapons/parry_arm/
ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
GLB = os.path.join(ROOT, "game", "art", "weapons", "parry_arm", "parry_arm.glb")
BLEND = os.path.join(ROOT, "art-src", "weapons", "parry_arm", "parry_arm.blend")

MATS = {
    "arm_sleeve": (0.055, 0.045, 0.050),
    "arm_glove": (0.030, 0.024, 0.028),
    "arm_strap": (0.16, 0.075, 0.035),
    "arm_buckle": (0.42, 0.40, 0.36),
    "arm_plate": (0.17, 0.18, 0.19),
    "arm_bolt": (0.55, 0.52, 0.46),
}


def material(name):
    mat = bpy.data.materials.get(name)
    if mat is None:
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        bsdf = mat.node_tree.nodes["Principled BSDF"]
        r, g, b = MATS[name]
        bsdf.inputs["Base Color"].default_value = (r, g, b, 1.0)
        bsdf.inputs["Roughness"].default_value = 0.8
        bsdf.inputs["Metallic"].default_value = 0.15 if name in ("arm_plate", "arm_bolt", "arm_buckle") else 0.0
    return mat


def finish(name, bm, mat, bevel=0.0):
    if bevel > 0.0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=1, affect="EDGES", clamp_overlap=True)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.materials.append(material(mat))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def tube(name, rings, mat, sides=10, cap=True):
    """`rings` are (z, radius_x, radius_y, offset_x)."""
    bm = bmesh.new()
    loops = []
    for z, rx, ry, ox in rings:
        loop = []
        for i in range(sides):
            a = math.tau * i / sides
            loop.append(bm.verts.new((ox + rx * math.cos(a), ry * math.sin(a), z)))
        loops.append(loop)
    for a, b in zip(loops, loops[1:]):
        for i in range(sides):
            bm.faces.new((a[i], a[(i + 1) % sides], b[(i + 1) % sides], b[i]))
    if cap:
        bm.faces.new(list(reversed(loops[0])))
        bm.faces.new(loops[-1])
    return finish(name, bm, mat)


def box(name, center, size, mat, rot=(0.0, 0.0, 0.0), bevel=0.006):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    m = Matrix.Translation(Vector(center)) @ Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") \
        @ Matrix.Rotation(rot[0], 4, "X") @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    return finish(name, bm, mat, bevel)


def bent_plate():
    """A scrap plate folded round the camera side of the wrist, with a torn, uneven edge."""
    bm = bmesh.new()
    z_rows = [(0.175, -0.012), (0.215, 0.0), (0.275, 0.004), (0.325, -0.008)]
    angles = [200, 222, 248, 272, 298, 320, 338]
    outer, inner = [], []
    for row, (z, grow) in enumerate(z_rows):
        o_row, i_row = [], []
        for col, deg in enumerate(angles):
            a = math.radians(deg)
            torn = 0.0
            if row == 0:
                torn = (0.0, 0.022, -0.006, 0.012, -0.014, 0.018, 0.0)[col]
            elif row == 3:
                torn = (0.014, -0.012, 0.022, -0.004, 0.016, -0.018, 0.008)[col]
            r = 0.082 + grow + (0.006 if col == 3 else 0.0)
            o_row.append(bm.verts.new((r * 1.12 * math.cos(a), r * math.sin(a), z + torn)))
            i_row.append(bm.verts.new(((r - 0.010) * 1.12 * math.cos(a), (r - 0.010) * math.sin(a), z + torn)))
        outer.append(o_row)
        inner.append(i_row)
    rows, cols = len(z_rows), len(angles)
    for r in range(rows - 1):
        for c in range(cols - 1):
            bm.faces.new((outer[r][c], outer[r][c + 1], outer[r + 1][c + 1], outer[r + 1][c]))
            bm.faces.new((inner[r][c], inner[r + 1][c], inner[r + 1][c + 1], inner[r][c + 1]))
    for c in range(cols - 1):
        bm.faces.new((outer[0][c], inner[0][c], inner[0][c + 1], outer[0][c + 1]))
        bm.faces.new((outer[-1][c], outer[-1][c + 1], inner[-1][c + 1], inner[-1][c]))
    for r in range(rows - 1):
        bm.faces.new((outer[r][0], outer[r + 1][0], inner[r + 1][0], inner[r][0]))
        bm.faces.new((outer[r][-1], inner[r][-1], inner[r + 1][-1], outer[r + 1][-1]))
    finish("plate", bm, "arm_plate")


def bolt(name, deg, z, radius):
    a = math.radians(deg)
    pos = Vector((radius * 1.12 * math.cos(a), radius * math.sin(a), z))
    normal = Vector((math.cos(a), math.sin(a), 0.0)).normalized()
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.013, radius2=0.010, depth=0.016)
    m = Matrix.Translation(pos) @ normal.to_track_quat("Z", "Y").to_matrix().to_4x4()
    bmesh.ops.transform(bm, matrix=m, verts=bm.verts)
    finish(name, bm, "arm_bolt")


def build():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # sleeve: thick at the elbow (which starts below the view), folds, then the wrist
    tube("sleeve", [(-0.16, 0.088, 0.082, 0.0), (0.0, 0.092, 0.086, 0.0), (0.035, 0.080, 0.074, 0.0),
                    (0.07, 0.086, 0.080, 0.004), (0.12, 0.074, 0.068, 0.0), (0.19, 0.062, 0.056, 0.0)],
         "arm_sleeve", 12)
    tube("glove_cuff", [(0.18, 0.072, 0.064, 0.0), (0.21, 0.070, 0.062, 0.0), (0.30, 0.054, 0.046, 0.0),
                        (0.335, 0.058, 0.044, 0.0)], "arm_glove", 12)
    # the fist: palm block, four curled fingers, the thumb across them
    box("palm", (0.0, 0.0, 0.385), (0.135, 0.085, 0.105), "arm_glove", bevel=0.02)
    for i, x in enumerate((-0.051, -0.017, 0.017, 0.051)):
        lift = (0.0, 0.010, 0.008, -0.006)[i]
        box("knuckle_%d" % i, (x, -0.006, 0.446 + lift), (0.031, 0.082, 0.046), "arm_glove", bevel=0.011)
        box("finger_%d" % i, (x, 0.030, 0.418 + lift), (0.030, 0.040, 0.066), "arm_glove", bevel=0.010)
    box("thumb_base", (0.070, -0.020, 0.372), (0.048, 0.056, 0.080), "arm_glove", rot=(0.0, -0.35, 0.0), bevel=0.016)
    box("thumb_tip", (0.052, -0.046, 0.415), (0.036, 0.034, 0.066), "arm_glove", rot=(0.0, -0.75, 0.0), bevel=0.011)
    # table nine's restraint: a leather band with its buckle, and the torn end flapping free
    tube("strap", [(0.105, 0.083, 0.077, 0.0), (0.150, 0.077, 0.071, 0.0)], "arm_strap", 12)
    box("buckle_top", (0.0, -0.080, 0.150), (0.066, 0.012, 0.012), "arm_buckle", bevel=0.002)
    box("buckle_bottom", (0.0, -0.082, 0.104), (0.066, 0.012, 0.012), "arm_buckle", bevel=0.002)
    for i, x in enumerate((-0.030, 0.030)):
        box("buckle_side_%d" % i, (x, -0.081, 0.127), (0.012, 0.012, 0.048), "arm_buckle", bevel=0.002)
    box("buckle_pin", (0.006, -0.088, 0.127), (0.009, 0.008, 0.052), "arm_buckle", rot=(0.0, 0.3, 0.0), bevel=0.001)
    box("strap_tail_a", (-0.092, -0.040, 0.115), (0.072, 0.012, 0.040), "arm_strap", rot=(0.0, 0.45, 0.5), bevel=0.003)
    box("strap_tail_b", (-0.140, -0.012, 0.088), (0.056, 0.010, 0.030), "arm_strap", rot=(0.0, 0.85, 0.5), bevel=0.003)
    box("strap_tear", (-0.170, 0.002, 0.066), (0.030, 0.008, 0.009), "arm_strap", rot=(0.0, 1.1, 0.5), bevel=0.001)
    bent_plate()
    for name, deg, z in (("bolt_0", 228, 0.205), ("bolt_1", 312, 0.200), ("bolt_2", 232, 0.298), ("bolt_3", 308, 0.296)):
        bolt(name, deg, z, 0.090)

    # one mesh: a viewmodel needs one node
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    arm = bpy.context.view_layer.objects.active
    arm.name = "parry_arm"
    arm.data.name = "parry_arm"
    for poly in arm.data.polygons:
        poly.use_smooth = False
    tris = sum(len(p.vertices) - 2 for p in arm.data.polygons)
    print("TRIANGLES", tris)
    assert tris < 4000, tris

    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_apply=True, export_yup=True)
    print("EXPORTED", GLB)


try:
    build()
except Exception:
    traceback.print_exc(file=sys.stdout)
