"""SUPERSEDED (#947): the horizon wreck is now the team's robot, built by art-src/props/wreck_team/build_wreck_team.py.
Running this script would overwrite wreck_backdrop.glb with the old 3k-tri blockout; kept for reference only.

Builds art-src/props/wreck_backdrop.blend and game/art/props/wreck_backdrop/wreck_backdrop.glb.

Run from the repo root:  blender -b --factory-startup --python art-src/props/wreck_backdrop_build.py
Z up, front faces -Y (Godot +Z), origin at base centre, peak at exactly 100 m.
Zones and proportions: kb/references/horizon-mega-landmark.md.
"""
import math
import os

import bmesh
import bpy
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
HULL, INK, CORE, EMBER = 0, 1, 2, 3
MATS = [("wreck_hull", 0x472221), ("wreck_ink", 0x1A1113), ("wreck_core", 0xB84729), ("wreck_ember", 0xD96743)]

bm = bmesh.new()


def face(verts, mat):
    f = bm.faces.new(verts)
    f.material_index = mat
    return f


def loft(rings, mat, cap=True):
    """Skin a list of equally sized point rings."""
    vr = [[bm.verts.new(p) for p in r] for r in rings]
    n = len(vr[0])
    for a, b in zip(vr, vr[1:]):
        for i in range(n):
            face([a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]], mat)
    if cap:
        face(list(reversed(vr[0])), mat)
        face(vr[-1], mat)


def tube(points, radii, sides=4, mat=HULL):
    """Prism swept along a polyline, one radius per point."""
    pts = [Vector(p) for p in points]
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        u = d.cross(Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0))).normalized()
        v = d.cross(u)
        rings.append([p + (u * math.cos(a) + v * math.sin(a)) * radii[i]
                      for a in (math.tau * (k + 0.5) / sides for k in range(sides))])
    loft(rings, mat)


def drum(z0, z1, r0, r1, sides=10, mat=HULL, cx=0.0, cy=0.0):
    loft([[Vector((cx + r * math.cos(math.tau * i / sides), cy + r * math.sin(math.tau * i / sides), z))
           for i in range(sides)] for z, r in ((z0, r0), (z1, r1))], mat)


def plate(outline_xz, y0, y1, mat=HULL):
    """Extruded XZ silhouette."""
    loft([[Vector((x, y, z)) for x, z in outline_xz] for y in (y0, y1)], mat)


def blob(centre, radius, mat, subdiv=2, squash=(1, 1, 1)):
    start = len(bm.faces)
    res = bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=radius)
    for v in res["verts"]:
        v.co = Vector((v.co.x * squash[0], v.co.y * squash[1], v.co.z * squash[2])) + Vector(centre)
    bm.faces.ensure_lookup_table()
    for f in bm.faces[start:]:
        f.material_index = mat


# --- splayed spider legs (0 .. 0.42 H) ---
for side in (-1, 1):
    for foot_x, foot_y, knee_x, knee_y, knee_z, r in ((72, -26, 52, -17, 37, 1.0), (50, 34, 35, 24, 42, 0.75)):
        hip = (side * 21, knee_y * 0.25, 27)
        knee = (side * knee_x, knee_y, knee_z)
        ankle = (side * (foot_x - 3), foot_y * 0.95, 9)
        foot = (side * foot_x, foot_y, 0)
        tube([hip, knee], [5.5 * r, 4.2 * r], 6)
        tube([knee, ankle], [5.0 * r, 3.4 * r], 6)
        tube([ankle, foot], [3.0 * r, 1.6 * r], 5, INK)
        blob(knee, 5.6 * r, HULL, 1)
        blob(ankle, 3.8 * r, INK, 1)
        drum(0, 2.5, 5.5 * r, 3.5 * r, 7, cx=foot[0], cy=foot[1])
        # piston under each thigh
        tube([(side * 17, knee_y * 0.3, 17), (side * knee_x * 0.88, knee_y * 0.92, knee_z - 6)], [1.2 * r, 1.2 * r], 4, INK)
# bristling broken pipes on the right upper leg
for i, (dx, dz, h) in enumerate(((0, 0, 17), (4, 0, 12), (8, -1, 15), (-4, -1, 9), (11, -3, 8))):
    tube([(39 + dx, -13, 36 + dz), (43 + dx + i * 0.8, -15, 36 + dz + h)], [1.1, 0.8], 4, INK)

# --- pelvis, spine, open ribcage and recessed core (0.12 .. 0.46 H) ---
drum(8, 15, 7, 15, 10)
drum(15, 18, 17, 17, 10)
drum(43, 47, 16, 13, 10)
plate([(-6, 17), (6, 17), (7, 30), (5, 44), (-5, 44), (-7, 30)], 8, 12, INK)  # dark back wall
tube([(0, 11, 18), (0, 11, 43)], [3.5, 3.5], 6)  # spine
# four rib pairs hooking from the spine round to the front; the gaps show sky and core
for side in (-1, 1):
    for z, w in ((22.5, 16.0), (29.5, 21.0), (36.5, 21.5), (43.0, 17.0)):
        arc = [(side * 2, 11, z + 2), (side * w * 0.68, 7, z + 2.5), (side * w, -2, z - 0.5),
               (side * w * 0.86, -9, z - 5), (side * 7.5, -11, z - 7)]
        tube(arc, [1.9, 1.85, 1.7, 1.45, 0.6], 5)
blob((0, -1, 30), 6.2, CORE, 2)
blob((0, -5.6, 30), 2.6, EMBER, 1, (1, 0.6, 1))
for ang in (35, 145, 215, 325):  # struts holding the core
    a = math.radians(ang)
    tube([(math.cos(a) * 5, -1, 30 + math.sin(a) * 5), (math.cos(a) * 17, 1, 30 + math.sin(a) * 15)], [0.9, 0.9], 4, INK)
# hanging guts
for x, z in ((-7, 5), (-2, 2), (5, 4), (10, 7)):
    tube([(x, -6, 16), (x * 1.2, -8, (16 + z) * 0.5), (x * 1.1, -7, z)], [0.8, 0.7, 0.5], 4, INK)

# --- ringed waist (0.42 .. 0.62 H) ---
drum(47, 63, 7.5, 6.0, 12)
for z, r in ((48.0, 12.0), (52.0, 10.5), (56.0, 9.5), (60.5, 11.0)):
    drum(z, z + 2.2, r, r * 0.94, 12)
    drum(z + 2.2, z + 2.9, r * 0.7, r * 0.7, 12, INK)

# --- twin shoulder crane arms ---
for side in (-1, 1):
    root, elbow, tip = (side * 8, 0, 49), (side * 26, -2, 50), (side * 44, -3, 58)
    tube([root, elbow], [3.0, 2.4], 6)
    tube([elbow, tip], [2.4, 1.8], 6)
    tube([(side * 7, 0, 60), (side * 27, -2, 54)], [1.1, 1.1], 4, INK)
    blob(elbow, 3.4, INK, 1)
    blob(tip, 3.0, HULL, 1)
    tube([tip, (side * 46, -3, 49), (side * 43, -3, 45)], [1.4, 1.0, 0.4], 4)  # claw
    tube([elbow, (side * 24, -2, 40)], [0.9, 0.9], 4, INK)

# --- asymmetric broken crown (0.62 .. 1.00 H) ---
drum(63, 67, 8, 13, 10)
plate([(-13, 65), (-3, 66), (-2.5, 76), (-5, 80), (-4, 88), (-7.5, 97), (-13.5, 100), (-16, 86), (-17.5, 75)], -8, 5)
plate([(3, 66), (13, 65), (18, 70), (16.5, 76), (11, 75), (12.5, 80), (6.5, 78), (7.5, 72), (3, 71)], -7, 6)
plate([(-8, 65), (7, 65), (6, 83), (3.5, 81), (1, 90), (-3, 84), (-7, 92)], 6, 9, HULL)
plate([(-17, 70), (-23, 74), (-22, 80), (-16, 82)], -5, 2)  # side pod
blob((1.5, -2, 81), 4.8, INK, 2)
tube([(0, -2, 67), (1.5, -2, 78)], [2.0, 1.4], 6, INK)
for x0, x1, z1 in ((-14, -16, 100), (12, 15, 86), (9, 10, 84)):
    tube([(x0 + 1, -1, z1 - 9), (x1, -1, z1 - 1)], [0.7, 0.4], 4, INK)

# --- anchor pylons and catenary siphon cables ---
for side in (-1, 1):
    head = (side * 112, 0, 40)
    tube([(side * 122, -6, 0), head], [3.2, 1.8], 5)
    tube([(side * 101, 6, 0), (side * 113, 0, 34)], [2.2, 1.4], 5)
    tube([(side * 119, -4, 14), (side * 106, 3, 16)], [1.2, 1.2], 4, INK)
    blob(head, 3.6, HULL, 1)


def cable(a, b, sag, radius, steps=14):
    a, b = Vector(a), Vector(b)
    pts = [a.lerp(b, t) - Vector((0, 0, sag * 4 * t * (1 - t))) for t in (i / steps for i in range(steps + 1))]
    tube(pts, [radius] * len(pts), 4, INK)


cable((-13, -4, 96), (-112, 0, 41), 22, 0.9)
cable((10, -4, 78), (112, 0, 41), 17, 0.9)
cable((-44, -3, 59), (-112, 0, 39), 12, 0.8)
cable((44, -3, 59), (112, 0, 39), 12, 0.8)
cable((-12, 2, 88), (-44, -3, 59), 6, 0.7, 10)
cable((13, 2, 74), (44, -3, 59), 5, 0.7, 10)

# --- finish ---
for v in bm.verts:  # widen the crown so it still reads at 20% of the sky
    if v.co.z > 65 and abs(v.co.x) < 25:
        v.co.x *= 1.3
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
top = max(v.co.z for v in bm.verts)
low = min(v.co.z for v in bm.verts)
for v in bm.verts:
    v.co.z = (v.co.z - low) * 100.0 / (top - low)

bpy.ops.wm.read_factory_settings(use_empty=True)
mesh = bpy.data.meshes.new("wreck_backdrop")
bm.to_mesh(mesh)
for name, rgb in MATS:
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    lin = [((c / 255) / 12.92 if c / 255 <= 0.04045 else (((c / 255) + 0.055) / 1.055) ** 2.4)
           for c in ((rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255)]
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*lin, 1)
    bsdf.inputs["Roughness"].default_value = 1.0
    mesh.materials.append(mat)
obj = bpy.data.objects.new("wreck_backdrop", mesh)
bpy.context.collection.objects.link(obj)

mesh.calc_loop_triangles()
print("TRIANGLES", len(mesh.loop_triangles), "DIMS", tuple(round(d, 1) for d in obj.dimensions))

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "art-src", "props", "wreck_backdrop.blend"))
out = os.path.join(ROOT, "game", "art", "props", "wreck_backdrop")
os.makedirs(out, exist_ok=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(out, "wreck_backdrop.glb"), export_format="GLB",
                          export_apply=True, export_texcoords=False)
