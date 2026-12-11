"""Windmill Basin kit (#342): builds every prop procedurally, saves the .blend and exports one .glb per piece.

Run:  blender -b --python art-src/env/level1/build_windmill_kit.py
Helpers take GODOT coordinates (x right, y up, z towards the viewer); 1 unit = 1 m.
Wall pieces face +Z, with the wall surface at z = 0. Cover shells wrap the arena's collision boxes.
Palette: Zone 1 (art bible). No reserved colours (amber, cyan, red, acid green).
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from trim_uv import assign_metric_uv  # noqa: E402

ROOT = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(ROOT, "..", "..", ".."))
OUT = os.path.join(REPO, "game", "art", "env", "level1")
os.makedirs(OUT, exist_ok=True)

PALETTE = {
    "wb_concrete": "b9a68a",
    "wb_stone": "9d8a72",
    "wb_stone_dark": "74685a",
    "wb_rust": "8a5d42",
    "wb_rust_dark": "5f4436",
    "wb_steel": "6b6a69",
    "wb_iron": "3a3638",
    "wb_wood": "8f7a5e",
    "wb_sand": "c4ad87",
}

bpy.ops.wm.read_factory_settings(use_empty=True)


def lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


MATS = {}
for _name, _hex in PALETTE.items():
    _m = bpy.data.materials.new(_name)
    _m.use_nodes = True
    _b = _m.node_tree.nodes["Principled BSDF"]
    _b.inputs["Base Color"].default_value = tuple(lin(int(_hex[i:i + 2], 16) / 255) for i in (0, 2, 4)) + (1,)
    _b.inputs["Roughness"].default_value = 0.92
    MATS[_name] = _m

PIECES = {}
CUR = None


def piece(name):
    global CUR
    CUR = PIECES.setdefault(name, [])


def B(p):
    """Godot point -> Blender point (the glTF exporter maps it back)."""
    return Vector((p[0], -p[2], p[1]))


def mesh(verts, faces, mat):
    me = bpy.data.meshes.new("m")
    me.from_pydata([B(v) for v in verts], [], faces)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(MATS[mat])
    o = bpy.data.objects.new("o", me)
    bpy.context.collection.objects.link(o)
    CUR.append(o)
    return o


FACES = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]


def box(size, loc, mat, rot=(0, 0, 0), bevel=0.0):
    r = (Matrix.Rotation(rot[1], 3, "Y") @ Matrix.Rotation(rot[0], 3, "X") @ Matrix.Rotation(rot[2], 3, "Z"))
    c = Vector(loc)
    verts = [c + r @ Vector((sx * size[0] / 2, sy * size[1] / 2, sz * size[2] / 2))
             for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    o = mesh(verts, FACES, mat)
    if bevel > 0:
        mod = o.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 1
    return o


def tube(p0, p1, r0, mat, r1=None, sides=8):
    """Capped (tapered) cylinder from p0 to p1."""
    r1 = r0 if r1 is None else r1
    p0, p1 = Vector(p0), Vector(p1)
    d = (p1 - p0).normalized()
    u = d.orthogonal().normalized()
    v = d.cross(u)
    verts = []
    for p, r in ((p0, r0), (p1, r1)):
        for i in range(sides):
            a = math.tau * i / sides
            verts.append(p + (u * math.cos(a) + v * math.sin(a)) * r)
    faces = [(i, (i + 1) % sides, sides + (i + 1) % sides, sides + i) for i in range(sides)]
    faces.append(tuple(range(sides)))
    faces.append(tuple(range(sides, 2 * sides)))
    return mesh(verts, faces, mat)


def rock(loc, size, mat, seed):
    rnd = random.Random(seed)
    t = (1 + 5 ** 0.5) / 2
    base = [(-1, t, 0), (1, t, 0), (-1, -t, 0), (1, -t, 0), (0, -1, t), (0, 1, t), (0, -1, -t), (0, 1, -t),
            (t, 0, -1), (t, 0, 1), (-t, 0, -1), (-t, 0, 1)]
    faces = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2),
             (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5),
             (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
    verts = []
    for p in base:
        n = Vector(p).normalized() * 0.5 * rnd.uniform(0.75, 1.2)
        verts.append(Vector(loc) + Vector((n.x * size[0], n.y * size[1], n.z * size[2])))
    return mesh(verts, faces, mat)


# ------------------------------------------------------------ windmill wheel (origin = hub, faces +Z)
def pol(a, r, z=0.0):
    return Vector((math.sin(a) * r, math.cos(a) * r, z))


piece("wb_mill_wheel")
tube((0, 0, -0.35), (0, 0, 0.45), 0.55, "wb_iron", sides=10)
tube((0, 0, 0.45), (0, 0, 0.75), 0.32, "wb_rust_dark", r1=0.1, sides=8)
N = 18
GONE = {3, 4, 5, 11, 12}
BENT = 6
for i in range(N):
    a = math.tau * i / N
    if i % 3 == 0:
        tube((0, 0, 0.1), pol(a, 4.55 if i not in GONE else 3.1, 0.1), 0.075, "wb_iron", sides=6)
    for r, z in ((2.1, 0.12), (4.35, 0.12)):
        if i in (4, 11) and r > 3 or i == 12:
            continue
        tube(pol(a - math.pi / N, r, z), pol(a + math.pi / N, r, z), 0.055, "wb_iron", sides=5)
    if i in GONE:
        continue
    # one blade: a pitched trapezoid plate, thin box built from 8 corners
    rin, rout = 1.55, 4.95 - (0.5 if i in (2, 13) else 0.0)
    half = math.pi / N
    corners = []
    for dz in (0.0, 0.05):
        for r, side in ((rin, -1), (rin, 1), (rout, -1), (rout, 1)):
            p = pol(a + side * half * 0.78, r, 0.2 + side * 0.17 * (r / rout) + dz)
            if i == BENT and r > 3:
                p += Vector((0.2, -0.9, 0.55))
            corners.append(p)
    mesh(corners, [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)],
         "wb_rust" if i % 4 else "wb_steel")

# ------------------------------------------------------------ tower dressing (origin = arena centre, floor)
piece("wb_mill_tower")


def leg(sx, sz, y):
    h = 1.5 - (y - 2.2) * (1.5 - 0.95) / (10.0 - 2.2)
    return Vector((sx * h, y, sz * h))


CORNERS = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
RINGS = [2.35, 4.2, 6.1, 8.0, 9.7]
for sx, sz in CORNERS:
    tube(leg(sx, sz, 2.2), leg(sx, sz, 10.0), 0.11, "wb_rust_dark", sides=6)
    box((0.42, 0.16, 0.42), leg(sx, sz, 2.28), "wb_iron")
for k in range(4):
    a, b = CORNERS[k], CORNERS[(k + 1) % 4]
    for j, y in enumerate(RINGS[1:], 1):
        if (k, j) != (1, 2):
            tube(leg(*a, y), leg(*b, y), 0.055, "wb_rust_dark", sides=5)
        y0 = RINGS[j - 1]
        if (k, j) != (2, 2):
            tube(leg(*a, y0), leg(*b, y), 0.032, "wb_iron", sides=4)
        if (k, j) not in ((0, 3), (1, 2)):
            tube(leg(*b, y0), leg(*a, y), 0.032, "wb_iron", sides=4)
# snapped brace hanging off the east face
tube(leg(1, -1, 4.2), leg(1, -1, 4.2) + Vector((0.35, -1.5, 0.9)), 0.045, "wb_rust", sides=5)
# riveted hoops around the standpipe (matches the collision cylinders' 3 degree lean)
for y, cx, r in [(2.45, -0.16, 1.19), (4.4, -0.06, 1.19), (6.55, 0.05, 1.19), (7.3, -0.25, 0.89), (9.0, -0.16, 0.89)]:
    tube((cx, y, 0), (cx + 0.006, y + 0.16, 0), r, "wb_iron", sides=8)
    for i in range(8):
        a = math.tau * (i + 0.5) / 8
        ap = r * math.cos(math.pi / 8) + 0.02
        box((0.08, 0.08, 0.08), (cx + math.cos(a) * ap, y + 0.08, math.sin(a) * ap), "wb_rust")
# ladder up the south face
for sx in (-0.28, 0.28):
    tube((sx, 2.2, 1.6), (sx - 0.1, 9.5, 1.12), 0.035, "wb_iron", sides=5)
for i in range(18):
    if i in (7, 8, 13):
        continue
    f = i / 18
    y = 2.4 + f * 7.1
    z = 1.6 - (y - 2.2) / 7.3 * 0.48
    x = -(y - 2.2) / 7.3 * 0.1
    box((0.56, 0.04, 0.04), (x, y, z), "wb_iron")
# service platform, one plank gone
for i, z in enumerate((-1.25, -0.85, 0.85, 1.25)):
    if i != 3:
        box((2.7, 0.09, 0.36), (-0.15, 9.5, z), "wb_wood")
for sx in (-1.35, 1.05):
    box((0.36, 0.09, 1.34), (sx, 9.5, 0), "wb_wood")
for sx, sz in ((-1.45, -1.35), (1.15, -1.35), (-1.45, 1.35)):
    box((0.07, 0.75, 0.07), (sx, 9.9, sz), "wb_iron")
box((2.65, 0.06, 0.06), (-0.15, 10.25, -1.35), "wb_iron")
box((0.06, 0.06, 2.7), (-1.45, 10.25, 0), "wb_iron")
# gearbox head, shaft, cracked cap
box((1.25, 1.25, 2.1), (-0.22, 10.6, 0.15), "wb_steel", bevel=0.14)
box((1.4, 0.22, 2.3), (-0.22, 11.3, 0.1), "wb_rust", rot=(0.05, 0, 0.09), bevel=0.05)
tube((-0.22, 10.6, 1.1), (-0.22, 10.6, 2.0), 0.2, "wb_iron")
tube((-0.22, 9.4, 0), (-0.22, 10.1, 0), 0.4, "wb_iron")
# drooping tail boom with a torn vane
tail_end = Vector((-0.9, 9.9, -3.7))
for dy in (0.35, -0.35):
    tube((-0.22, 10.6 + dy, -0.8), tail_end, 0.07, "wb_rust_dark", sides=5)
VANE = [(-0.85, 10.9, -2.6), (-0.95, 11.15, -4.7), (-1.05, 9.5, -4.8), (-1.0, 9.9, -4.0),
        (-1.02, 8.85, -3.9), (-0.9, 9.1, -2.7)]
mesh([Vector(v) for v in VANE] + [Vector(v) + Vector((0.08, 0, 0)) for v in VANE],
     [tuple(range(6)), tuple(range(6, 12))] + [(i, (i + 1) % 6, 6 + (i + 1) % 6, 6 + i) for i in range(6)],
     "wb_rust")
# pump rod down to the well head
tube((0.9, 2.2, 0.9), (0.75, 9.4, 0.75), 0.05, "wb_steel", sides=5)

# ------------------------------------------------------------ well head over the octagon plinth (r 2.4, h 2.2)
piece("wb_wellhead")
rnd = random.Random(342)
R = 2.4
for face in range(8):
    a0, a1 = math.tau * face / 8, math.tau * (face + 1) / 8
    p0 = Vector((math.cos(a0) * R, 0, math.sin(a0) * R))
    p1 = Vector((math.cos(a1) * R, 0, math.sin(a1) * R))
    t = (p1 - p0).normalized()
    n = ((p0 + p1) / 2).normalized()
    yaw = math.atan2(n.x, n.z)
    width = (p1 - p0).length
    for row in range(3):
        split = 0.5 + rnd.uniform(-0.16, 0.16)
        for lo, hi in ((0.0, split), (split, 1.0)):
            w = (hi - lo) * width - 0.07
            mid = p0 + t * ((lo + hi) / 2 * width)
            c = mid + n * 0.01 + Vector((0, 0.33 + row * 0.62, 0))
            box((w, 0.55, 0.1), c, "wb_stone" if rnd.random() > 0.3 else "wb_stone_dark", rot=(0, yaw, 0),
                bevel=0.025)
    cap = (p0 + p1) / 2 + n * 0.01
    box((width + 0.1, 0.22, 0.34), cap + Vector((0, 2.09, 0)), "wb_concrete", rot=(0, yaw, 0), bevel=0.04)

# ------------------------------------------------------------ high cover: storage tank, 3.2 x 2.2 x 1.4
piece("wb_tank_high")
for y in (0.12, 1.1, 2.12):
    box((3.28, 0.18, 1.48), (0, y, 0), "wb_iron", bevel=0.025)
for x in (-1.57, -0.53, 0.53, 1.57):
    for z in (-0.71, 0.71):
        box((0.12, 2.18, 0.05), (x, 1.11, z), "wb_rust_dark")
for x in (-1.57, 1.57):
    for z in (-0.35, 0.35):
        box((0.1, 2.18, 0.1), (x, 1.11, z), "wb_rust_dark")
for z in (-0.745, 0.745):
    for x in (-1.57, -0.53, 0.53, 1.57):
        for y in (0.45, 0.78, 1.45, 1.8):
            box((0.06, 0.06, 0.03), (x, y, z), "wb_steel")
box((0.75, 0.55, 0.04), (-1.04, 1.62, 0.725), "wb_steel", rot=(0, 0, 0.08))
tube((1.05, 0.55, 0.68), (1.05, 0.55, 0.86), 0.13, "wb_iron")
tube((1.05, 0.55, 0.86), (1.05, 0.55, 0.9), 0.2, "wb_rust")

# ------------------------------------------------------------ low cover: silted stone trough, 3.2 x 1.1 x 0.85
piece("wb_trough_low")
rnd = random.Random(7)
for row, (y, h) in enumerate(((0.24, 0.44), (0.71, 0.46))):
    cuts = [-1.62, -0.62 + 0.3 * row, 0.5 + 0.3 * row, 1.62]
    for x0, x1 in zip(cuts, cuts[1:]):
        for z in (-0.405, 0.405):
            box((x1 - x0 - 0.05, h, 0.09), ((x0 + x1) / 2, y, z), "wb_stone", bevel=0.025)
    for x in (-1.58, 1.58):
        box((0.09, h, 0.72), (x, y, 0), "wb_stone_dark", bevel=0.025)
for z in (-0.37, 0.37):
    box((3.28, 0.16, 0.17), (0, 1.04, z), "wb_concrete", bevel=0.04)
for x in (-1.55, 1.55):
    box((0.18, 0.16, 0.58), (x, 1.04, 0), "wb_concrete", bevel=0.04)
box((2.92, 0.02, 0.58), (0, 1.1, 0), "wb_sand")

# ------------------------------------------------------------ crate stack, 2.2 x 1.1 x 1.2
piece("wb_crates")
for x, w in ((-0.55, 1.08), (0.57, 1.04)):
    box((w, 1.08, 1.18), (x, 0.55, 0), "wb_wood", bevel=0.03)
    for z in (-0.61, 0.61):
        for y in (0.08, 1.02):
            box((w + 0.04, 0.13, 0.05), (x, y, z), "wb_rust_dark")
        box((0.12, 1.3, 0.04), (x, 0.55, z), "wb_rust_dark", rot=(0, 0, 0.75 if x < 0 else -0.75))
    for sx in (-w / 2 + 0.06, w / 2 - 0.06):
        box((0.12, 0.05, 1.22), (x + sx, 1.11, 0), "wb_rust_dark")

# ------------------------------------------------------------ wall bays, 3.4 m wide, wall face at z = 0
for name, variant in (("wb_wall_bay_a", 0), ("wb_wall_bay_b", 1)):
    piece(name)
    # basin lining: buttress, coping, silt toe
    box((0.5, 4.75, 0.16), (-1.45, 2.38, 0.08), "wb_concrete", bevel=0.05)
    box((0.7, 0.7, 0.22), (-1.45, 0.35, 0.11), "wb_stone_dark", bevel=0.06)
    box((3.4, 0.32, 0.3), (0, 4.98, 0.15), "wb_concrete", bevel=0.05)
    box((3.4, 0.12, 0.2), (0, 4.76, 0.1), "wb_stone_dark")
    # scrap superstructure: steel post, rails, patch sheet, ragged top
    top = 12.4 if variant == 0 else 11.5
    box((0.2, top - 5.1, 0.14), (-1.45, (top + 5.1) / 2, 0.07), "wb_rust_dark")
    box((3.4, 0.14, 0.1), (0, 7.6, 0.05), "wb_iron", rot=(0, 0, 0.012))
    box((3.4, 0.14, 0.1), (0, 10.3, 0.05), "wb_iron", rot=(0, 0, -0.018))
    if variant == 0:
        box((1.7, 2.1, 0.05), (0.35, 8.7, 0.04), "wb_steel", rot=(0, 0, 0.07))
        box((2.2, 1.0, 0.05), (-0.2, 12.2, 0.04), "wb_rust", rot=(0, 0, -0.1))
        tube((0.75, 4.2, 0), (0.75, 4.2, 0.28), 0.2, "wb_iron")
    else:
        box((1.4, 2.6, 0.05), (-0.45, 6.4, 0.04), "wb_rust", rot=(0, 0, -0.09))
        box((2.0, 1.5, 0.05), (0.4, 11.1, 0.04), "wb_steel", rot=(0, 0, 0.14))
        for (x0, y0), (x1, y1) in zip([(0.5, 4.8), (0.75, 3.9), (0.45, 3.1)], [(0.75, 3.9), (0.45, 3.1), (0.7, 2.0)]):
            tube((x0, y0, 0.0), (x1, y1, 0.0), 0.035, "wb_iron", sides=4)
    for x in (-1.05, 1.3):
        for y in (7.6, 10.3):
            box((0.1, 0.1, 0.05), (x, y, 0.12), "wb_steel")
    for i in range(3):
        rock((-0.9 + i * 0.95, 0.04, 0.1), (1.3, 0.28, 0.34), "wb_sand", 40 + i + variant * 9)

# ------------------------------------------------------------ pipe run (4 m along X) and drop outlet
piece("wb_pipe_run")
tube((-2, 0, 0.24), (2, 0, 0.24), 0.15, "wb_rust", sides=8)
for x in (-1.96, -0.1, 1.96):
    tube((x - 0.05, 0, 0.24), (x + 0.05, 0, 0.24), 0.21, "wb_iron", sides=8)
for x in (-1.3, 1.1):
    box((0.1, 0.1, 0.26), (x, -0.14, 0.11), "wb_iron")
    box((0.1, 0.4, 0.05), (x, -0.1, 0.02), "wb_iron")

piece("wb_pipe_drop")
tube((0, 0.55, 0.24), (0, 3.4, 0.24), 0.15, "wb_rust")
tube((0, 0.55, 0.24), (0.05, 0.3, 0.42), 0.15, "wb_rust")
for y in (0.7, 2.1, 3.4):
    tube((0, y - 0.05, 0.24), (0, y + 0.05, 0.24), 0.21, "wb_iron")
tube((0, 1.5, 0.24), (0, 1.5, 0.5), 0.05, "wb_iron", sides=6)
for i in range(6):
    a, b = math.tau * i / 6, math.tau * (i + 1) / 6
    tube((math.cos(a) * 0.2, 1.5 + math.sin(a) * 0.2, 0.5), (math.cos(b) * 0.2, 1.5 + math.sin(b) * 0.2, 0.5),
         0.03, "wb_iron", sides=4)

# ------------------------------------------------------------ broken fence, 4 m
piece("wb_fence")
for i, (x, lean, h) in enumerate(((-1.9, 0.05, 1.25), (-0.65, -0.14, 1.15), (0.6, 0.02, 0.75), (1.85, 0.18, 1.2))):
    box((0.14, h, 0.14), (x - math.sin(lean) * h / 2, h / 2, 0.12), "wb_wood", rot=(0, 0, lean))
box((1.4, 0.1, 0.05), (-1.28, 0.95, 0.2), "wb_wood", rot=(0, 0, -0.03))
box((1.35, 0.1, 0.05), (-1.3, 0.5, 0.2), "wb_wood", rot=(0, 0, 0.05))
box((1.3, 0.1, 0.05), (0.0, 0.46, 0.2), "wb_wood", rot=(0, 0, -0.34))
box((1.3, 0.1, 0.05), (1.25, 0.6, 0.2), "wb_wood", rot=(0, 0, 0.22))
for y in (0.7, 1.12):
    tube((-1.9, y, 0.2), (0.6, y - 0.35, 0.2), 0.012, "wb_iron", sides=3)
    tube((0.6, y - 0.35, 0.2), (1.9, y - 0.05, 0.2), 0.012, "wb_iron", sides=3)

# ------------------------------------------------------------ debris
piece("wb_debris_a")  # rubble and a fallen windmill blade, under 0.35 m
rnd = random.Random(11)
for i in range(9):
    s = rnd.uniform(0.2, 0.55)
    rock((rnd.uniform(-0.9, 0.9), s * 0.18, rnd.uniform(-0.45, 0.45)), (s, s * 0.55, s * 0.9),
         "wb_stone" if i % 3 else "wb_stone_dark", i)
mesh([Vector(v) for v in ((-1.1, 0.03, 0.2), (0.9, 0.2, 0.35), (1.0, 0.22, -0.3), (-1.1, 0.04, -0.05),
                          (-1.1, 0.08, 0.2), (0.9, 0.25, 0.35), (1.0, 0.27, -0.3), (-1.1, 0.09, -0.05))],
     [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)], "wb_rust")

piece("wb_debris_b")  # tipped drum, planks, pipe stub
tube((-0.7, 0.29, -0.2), (0.2, 0.29, 0.05), 0.29, "wb_rust", sides=10)
for f in (0.12, 0.5, 0.88):
    c = Vector((-0.7, 0.29, -0.2)).lerp(Vector((0.2, 0.29, 0.05)), f)
    d = Vector((0.9, 0, 0.25)).normalized() * 0.035
    tube(c - d, c + d, 0.31, "wb_iron", sides=10)
box((1.7, 0.06, 0.2), (0.35, 0.05, 0.45), "wb_wood", rot=(0, 0.35, 0))
box((1.3, 0.06, 0.18), (0.55, 0.11, 0.3), "wb_wood", rot=(0, -0.4, 0.04))
tube((0.5, 0.1, -0.35), (1.3, 0.1, -0.15), 0.1, "wb_steel")
rock((0.75, 0.08, 0.1), (0.4, 0.22, 0.35), "wb_stone_dark", 3)

# ------------------------------------------------------------ export
for name, objs in PIECES.items():
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
    bpy.ops.object.convert(target="MESH")  # applies bevels
    bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.data.name = name
    assign_metric_uv(obj)  # #964: UVs in metres, the game picks the trim band
    obj.data.calc_loop_triangles()
    print("TRIS %s %d" % (name, len(obj.data.loop_triangles)))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
                              use_selection=True, export_apply=True, export_yup=True)

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "windmill_basin_kit.blend"), compress=True)
