"""Shared constants for the Higgsfield Scrap Kite: how the source mesh is cut into the ten rigid parts.

Coordinates are metres in Blender space after `prepare_source` (Z up, the Kite faces +Y, wings along X,
`*_l_*` on -X, feet of the lowest hook at z = 0, 2.5 m wingspan). Pivots are the joints in that space;
the build subtracts BODY_ORIGIN so the body node sits at the origin like the old model.
"""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector

SOURCE_GLB = "higgsfield-scrap-kite.glb"
WINGSPAN_M = 2.5
BODY_ORIGIN = Vector((0.0, 0.0, 0.62))

SHOULDER_X = 0.28   # inboard edge of a wing's inner part (shoulder hinge plate sits here)
ELBOW_CUT_X = 0.60  # inner/outer split, just outboard of the elbow hinge plate
ELBOW_X = 0.53
WING_Y = -0.11

PIVOTS = {
    "body": Vector((0.0, 0.0, 0.62)),
    "head": Vector((0.0, 0.16, 0.84)),
    "wing_l_inner": Vector((-0.30, WING_Y, 0.74)),
    "wing_l_outer": Vector((-ELBOW_X, WING_Y, 1.02)),
    "wing_r_inner": Vector((0.30, WING_Y, 0.74)),
    "wing_r_outer": Vector((ELBOW_X, WING_Y, 1.02)),
    "tail": Vector((0.0, -0.04, 0.60)),
    "harpoon_winch": Vector((0.0, 0.10, 0.48)),
    "harpoon": Vector((-0.21, -0.11, 0.45)),  # y = tip - 0.86 (ScrapKiteVisual.HARPOON_TIP_Z); the build recomputes it
    "lift_core": Vector((0.0, 0.18, 0.20)),
}
PARENT = {"head": "body", "wing_l_inner": "body", "wing_r_inner": "body", "wing_l_outer": "wing_l_inner",
          "wing_r_outer": "wing_r_inner", "tail": "body", "harpoon_winch": "body", "harpoon": "harpoon_winch",
          "lift_core": "body"}
ORDER = ["body", "head", "wing_l_inner", "wing_l_outer", "wing_r_inner", "wing_r_outer", "tail",
         "harpoon_winch", "harpoon", "lift_core"]


def part_of(c):
    """Which part a source face (by its centre `c`) belongs to. First match wins."""
    x, y, z = c.x, c.y, c.z
    ax = abs(x)
    if z > 0.86 and ax < 0.2:
        return "head"
    if x < -0.12 and ax < 0.34 and y > 0.17 and 0.28 < z < 0.60:
        return "harpoon"
    if -0.03 < y < 0.2 and 0.36 < z < 0.62 and ax < 0.30:
        return "harpoon_winch"
    if z < 0.46 and y > -0.04 and ax < 0.32:
        return "lift_core"
    if y < -0.04 and z < 0.66 and ax < 0.30:
        return "tail"
    if ax > SHOULDER_X:
        side = "l" if x < 0 else "r"
        return "wing_%s_%s" % (side, "outer" if ax > ELBOW_CUT_X else "inner")
    return "body"


def prepare_source(path):
    """Imports the Higgsfield glb, bakes its transform, faces it +Y, scales to the wingspan, returns the object."""
    bpy.ops.import_scene.gltf(filepath=path)
    ob = [o for o in bpy.data.objects if o.type == "MESH"][0]
    ob.parent = None
    me = ob.data
    me.transform(Matrix.Rotation(math.pi, 4, "Z") @ ob.matrix_world)
    ob.matrix_world = Matrix.Identity(4)
    xs = [v.co.x for v in me.vertices]
    me.transform(Matrix.Scale(WINGSPAN_M / (max(xs) - min(xs)), 4))
    zmin = min(v.co.z for v in me.vertices)
    me.transform(Matrix.Translation((0, 0, -zmin)))
    ob.name = "source_hf"
    return ob


def split_parts(src):
    """One mesh object per part (copies of the source faces), keeping UVs. World-space geometry."""
    bm = bmesh.new()
    bm.from_mesh(src.data)
    groups = {n: [] for n in ORDER}
    for f in bm.faces:
        groups[part_of(f.calc_center_median())].append(f.index)
    bm.free()
    out = {}
    for name in ORDER:
        bm = bmesh.new()
        bm.from_mesh(src.data)
        keep = set(groups[name])
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.index not in keep], context="FACES")
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
        me = bpy.data.meshes.new(name)
        bm.to_mesh(me)
        bm.free()
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        out[name] = ob
    return out
