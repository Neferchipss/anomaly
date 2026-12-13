"""Builds the horizon wreck from the team's robot in art-src/concept/environment/NewConcept.fbx (#947).

Run from the repo root:
    blender -b --factory-startup --python art-src/props/wreck_team/build_wreck_team.py
Writes art-src/props/wreck_team/wreck_team.blend and game/art/props/wreck_backdrop/wreck_backdrop.glb.

Steps: import the FBX (Cycles disabled first: Blender 5.1 crashes on the FBX lights otherwise), keep the robot
parts, split them into zones (hull / ink cables / core / ember cable ends), decimate each part to a share of the
horizon budget, join per zone, give the four wreck materials, scale so the whole model is MODEL_HEIGHT_M tall,
origin at the ground contact centre of the body, +Y up in the glb.
"""
import math
import os

import addon_utils
import bpy
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
FBX = os.path.join(ROOT, "art-src", "concept", "environment", "NewConcept.fbx")
BLEND = os.path.join(ROOT, "art-src", "props", "wreck_team", "wreck_team.blend")
GLB = os.path.join(ROOT, "game", "art", "props", "wreck_backdrop", "wreck_backdrop.glb")
MODEL_HEIGHT_M = 100.0
TARGET_TRIS = 30000
MATS = {"hull": ("wreck_hull", 0x472221), "ink": ("wreck_ink", 0x1A1113),
        "core": ("wreck_core", 0xB84729), "ember": ("wreck_ember", 0xD96743)}
# Zones by object name (the FBX has no usable materials on the robot).
CORE = {"Cylinder.106", "Cylinder.107", "Cylinder.111", "Cylinder.126", "Sphere"}
EMBER = {"BézierCurve.024", "BézierCurve.025", "BézierCurve.053", "BézierCurve.056"}
# The body's vertical axis in the FBX (the broken arm floats off to +Y).
BODY_X, BODY_Y = -5.0, 245.0


def srgb_to_linear(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def make_mat(name, rgb):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    lin = tuple(srgb_to_linear(((rgb >> s) & 255) / 255.0) for s in (16, 8, 0)) + (1.0,)
    bsdf.inputs["Base Color"].default_value = lin
    m.diffuse_color = lin
    bsdf.inputs["Roughness"].default_value = 1.0
    return m


def robot_parts():
    out = []
    for o in bpy.data.objects:
        if o.type != "MESH":
            continue
        c = sum((o.matrix_world @ Vector(v) for v in o.bound_box), Vector()) / 8
        if c.z > 60 and max(o.dimensions) < 250 and -120 < c.x < 130:
            if any(m is not None for m in o.data.materials):
                continue  # the 'Rock' debris on the ground is scenery, not the robot
            out.append(o)
    return out


def zone_of(o):
    if o.name in CORE:
        return "core"
    if o.name in EMBER:
        return "ember"
    if o.name.startswith("BézierCurve") or min(o.dimensions) < 1.0:
        return "ink"
    return "hull"


def share_ratio(tris, budget):
    """Per-part keep ratio r: each part keeps max(min(t, 24), t * r) tris, summing to budget."""
    lo, hi = 0.0, 1.0
    for _ in range(40):
        r = (lo + hi) / 2
        if sum(max(min(t, 24), t * r) for t in tris) > budget:
            hi = r
        else:
            lo = r
    return lo


def main():
    addon_utils.disable("cycles")
    bpy.ops.import_scene.fbx(filepath=FBX)
    parts = robot_parts()
    keep = set(parts)
    for o in list(bpy.data.objects):
        if o not in keep:
            bpy.data.objects.remove(o)
    print("robot parts", len(parts))
    bpy.ops.object.select_all(action="DESELECT")

    # world transform into the mesh, triangulate
    zones = {k: [] for k in MATS}
    for o in parts:
        zones[zone_of(o)].append(o)
        me = o.data
        me.transform(o.matrix_world)
        o.parent = None
        o.matrix_world.identity()
    for o in parts:
        bpy.context.view_layer.objects.active = o
        mod = o.modifiers.new("tri", "TRIANGULATE")
        bpy.ops.object.modifier_apply(modifier=mod.name)
    tris = [len(o.data.polygons) for o in parts]
    print("source tris", sum(tris))
    r = share_ratio(tris, TARGET_TRIS * 0.97)
    for o, t in zip(parts, tris):
        want = max(min(t, 24), t * r)
        if want < t:
            bpy.context.view_layer.objects.active = o
            mod = o.modifiers.new("dec", "DECIMATE")
            mod.ratio = max(want / t, 0.001)
            bpy.ops.object.modifier_apply(modifier=mod.name)

    # join per zone
    joined = []
    for zone, objs in zones.items():
        if not objs:
            continue
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = objs[0]
        bpy.ops.object.join()
        j = bpy.context.view_layer.objects.active
        j.name = "wreck_" + zone
        j.data.name = "wreck_" + zone
        j.data.materials.clear()
        j.data.materials.append(make_mat(*MATS[zone]))
        joined.append(j)

    # place: ground contact at z=0, body axis at the origin, +X (the side with the arm in view) faces the viewer
    allv = [j.matrix_world @ v.co for j in joined for v in j.data.vertices]
    zmin = min(v.z for v in allv)
    zmax = max(v.z for v in allv)
    scale = MODEL_HEIGHT_M / (zmax - zmin)
    for j in joined:
        me = j.data
        for v in me.vertices:
            p = v.co - Vector((BODY_X, BODY_Y, zmin))
            p = Vector((p.y, -p.x, p.z))  # rotate -90 deg about Z: +X -> -Y (towards the glb +Z)
            v.co = p * scale
        me.update()
        me.validate(verbose=False)
        me.shade_flat() if hasattr(me, "shade_flat") else None
    bpy.ops.object.select_all(action="DESELECT")
    print("final tris", sum(len(j.data.polygons) for j in joined), "scale", scale)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND)

    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_apply=True, export_yup=True,
                              export_materials="EXPORT", export_cameras=False, export_lights=False)
    print("exported", GLB)


main()
