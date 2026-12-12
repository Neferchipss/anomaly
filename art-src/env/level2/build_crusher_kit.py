"""Crusher Pit kit (#400): builds every prop procedurally, saves the .blend and exports one .glb per piece.

Run:  blender -b --python art-src/env/level2/build_crusher_kit.py
Helpers take GODOT coordinates (x right, y up, z towards the viewer); 1 unit = 1 m.
Pieces that hang on a wall face +Z with the wall surface at z = 0. Containers are origin-bottom-centre,
door end at +Z. Palette: Zone 2 junkyard (art bible). No reserved colours (amber, cyan, red, acid green).
"""
import math
import os
import random
import sys
import traceback

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, ROOT)
from trim_uv import assign_metric_uv  # noqa: E402  (#1029: UVs in metres, the game picks the trim band)
REPO = os.path.abspath(os.path.join(ROOT, "..", "..", ".."))
OUT = os.path.join(REPO, "game", "art", "env", "level2")
os.makedirs(OUT, exist_ok=True)

PALETTE = {
    "cp_cont_rust": "8e4b33",      # worn red-brown container
    "cp_cont_teal": "4d6a6c",      # sun-bleached teal-grey container
    "cp_cont_ochre": "a8844a",     # faded ochre container (dull: never the amber weakpoint colour)
    "cp_rust": "8a5a3e",
    "cp_rust_dark": "553a2d",
    "cp_streak": "3d2a22",         # rust streak runs
    "cp_steel": "6d6c6c",
    "cp_iron": "35302f",
    "cp_bone": "ddd2b8",
    "cp_hazard": "8f7539",         # dull ochre hazard band
    "cp_cable": "1d1819",
    "cp_plate": "704739",          # scavenged wreck armour (dark maroon-rust)
    "cp_wood": "8b7656",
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


def box(size, loc, mat, rot=(0, 0, 0)):
    r = (Matrix.Rotation(rot[1], 3, "Y") @ Matrix.Rotation(rot[0], 3, "X") @ Matrix.Rotation(rot[2], 3, "Z"))
    c = Vector(loc)
    verts = [c + r @ Vector((sx * size[0] / 2, sy * size[1] / 2, sz * size[2] / 2))
             for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    return mesh(verts, FACES, mat)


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


def prism(poly, y0, y1, mat):
    """Closed solid: a plan polygon [(x, z)...] (any winding) extruded from y0 to y1."""
    n = len(poly)
    verts = [(x, y0, z) for x, z in poly] + [(x, y1, z) for x, z in poly]
    faces = [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    faces.append(tuple(range(n)))
    faces.append(tuple(range(n, 2 * n)))
    return mesh(verts, faces, mat)


def corrugated(axis, centre, length, y0, y1, mat, pitch=0.3, amp=0.04, skip_ends=True):
    """A corrugated sheet as a closed zigzag prism. axis 'x': runs along x, bulges to +/-z; 'z': along z."""
    n = max(2, int(length / pitch))
    pts = []
    for i in range(n + 1):
        u = -length / 2 + length * i / n
        off = amp if i % 2 else -amp
        pts.append((u, off))
    back = [(u, -amp - 0.03) for u, _ in reversed(pts)]
    poly = pts + back
    if axis == "z":
        poly = [(o, u) for u, o in poly]
    return prism([(centre[0] + a, centre[1] + b) for a, b in poly], y0, y1, mat)


def sag_points(p0, p1, sag, n=14):
    """Catenary-ish points between two Godot points, hanging `sag` metres at the middle."""
    p0, p1 = Vector(p0), Vector(p1)
    return [p0.lerp(p1, i / n) + Vector((0, -sag * 4 * (i / n) * (1 - i / n), 0)) for i in range(n + 1)]


def cable(points, r, mat, sides=5):
    for a, b in zip(points[:-1], points[1:]):
        tube(a, b, r, mat, sides=sides)


# ------------------------------------------------------------ shipping containers (origin bottom centre, door +Z)
def container(name, body, seed, w=5.44, h=2.6, d=6.0):
    piece(name)
    rnd = random.Random(seed)
    hw, hd = w / 2 + 0.012, d / 2 + 0.012
    top = h + 0.006
    # base rail + roof plate
    box((w + 0.03, 0.16, d + 0.03), (0, 0.08, 0), "cp_iron")
    box((w + 0.03, 0.03, d + 0.03), (0, top - 0.015, 0), body)
    # corrugated side walls (+X, -X) and back end (-Z); the door end (+Z) is flat with locking bars
    corrugated("z", (hw - 0.04, 0), d - 0.3, 0.16, top - 0.03, body, pitch=0.3, amp=0.035)
    corrugated("z", (-hw + 0.04, 0), d - 0.3, 0.16, top - 0.03, body, pitch=0.3, amp=0.035)
    corrugated("x", (0, -hd + 0.04), w - 0.3, 0.16, top - 0.03, body, pitch=0.3, amp=0.035)
    box((w - 0.1, h - 0.2, 0.05), (0, 0.16 + (h - 0.2) / 2, hd - 0.03), body)
    # corner posts + roof lip (the "roof edge" a grapple or a Pouncer stands behind)
    for sx in (-1, 1):
        for sz in (-1, 1):
            box((0.2, h + 0.02, 0.2), (sx * (w / 2 - 0.0), (h + 0.02) / 2, sz * (d / 2 - 0.0)), "cp_iron")
    lip = 0.075
    box((w + 0.06, lip, 0.12), (0, top + lip / 2 - 0.004, hd + 0.01), "cp_rust_dark")
    box((w + 0.06, lip, 0.12), (0, top + lip / 2 - 0.004, -hd - 0.01), "cp_rust_dark")
    box((0.12, lip, d + 0.06), (hw + 0.01, top + lip / 2 - 0.004, 0), "cp_rust_dark")
    box((0.12, lip, d + 0.06), (-hw - 0.01, top + lip / 2 - 0.004, 0), "cp_rust_dark")
    # door end: two locking rods + handles + centre seam, and a dented hatch panel
    for x in (-0.55, -0.2, 0.2, 0.55):
        tube((x, 0.3, hd + 0.04), (x, h - 0.15, hd + 0.04), 0.022, "cp_steel", sides=5)
        box((0.09, 0.2, 0.06), (x, 1.2, hd + 0.06), "cp_iron")
    box((0.04, h - 0.3, 0.05), (0, h / 2, hd + 0.03), "cp_iron")
    box((1.1, 0.7, 0.04), (rnd.choice((-1, 1)) * 1.45, rnd.uniform(0.9, 1.6), hd + 0.035),
        rnd.choice(("cp_rust", "cp_rust_dark")), rot=(0, 0, rnd.uniform(-0.06, 0.06)))
    # rust streaks run down the long sides and the door end from the roof lip
    for sign in (-1, 1):
        for _ in range(6):
            z = rnd.uniform(-d / 2 + 0.4, d / 2 - 0.4)
            ln = rnd.uniform(0.5, 1.8)
            box((0.012, ln, rnd.uniform(0.1, 0.3)), (sign * (hw + 0.016), top - 0.06 - ln / 2, z), "cp_streak")
    for _ in range(5):
        x = rnd.uniform(-w / 2 + 0.4, w / 2 - 0.4)
        ln = rnd.uniform(0.5, 1.6)
        box((rnd.uniform(0.1, 0.28), ln, 0.012), (x, top - 0.06 - ln / 2, hd + 0.1), "cp_streak")
    # ISO corner castings + a stencil plate
    for sx in (-1, 1):
        for sz in (-1, 1):
            box((0.24, 0.2, 0.24), (sx * w / 2, h - 0.06, sz * d / 2), "cp_steel")


container("cp_container_rust", "cp_cont_rust", 1)
container("cp_container_teal", "cp_cont_teal", 2)
container("cp_container_ochre", "cp_cont_ochre", 3)

# ------------------------------------------------------------ dead press head (dresses a crusher block, 4.4 x 2.1 x 6)
piece("cp_press_head")
hw, hd = 2.2 + 0.012, 3.0 + 0.012
box((4.46, 2.12, 6.03), (0, 1.06, 0), "cp_iron")
box((4.64, 0.1, 6.24), (0, 2.153, 0), "cp_steel")  # platen cap; top 2.205 over the 2.2 collision cap
# hazard band wrapping the block at lower-third height, dull ochre blocks on black
for side in (-1, 1):
    for i in range(10):
        box((0.3, 0.42, 0.03), (side * (hw + 0.016), 0.5, -2.7 + i * 0.6), "cp_hazard", rot=(0.0, 0.0, 0.0))
for side in (-1, 1):
    for i in range(7):
        box((0.3, 0.42, 0.03), (-1.8 + i * 0.6, 0.5, side * (hd + 0.016)), "cp_hazard")
# ribs and bolts on the long faces
for side in (-1, 1):
    for z in (-2.2, -0.7, 0.8, 2.3):
        box((0.06, 1.7, 0.16), (side * (hw + 0.03), 1.2, z), "cp_steel")
for sz in (-1, 1):
    box((4.3, 0.12, 0.07), (0, 1.55, sz * (hd + 0.03)), "cp_steel")
# sheared hydraulic ram stubs sticking out of the cap
for x in (-1.2, 1.2):
    tube((x, 2.2, 0.0), (x, 3.1, 0.0), 0.2, "cp_steel", sides=8)
    tube((x, 3.1, 0.0), (x + 0.05, 3.28, 0.04), 0.14, "cp_rust_dark", sides=6)
    tube((x, 2.2, 0.0), (x, 2.5, 0.0), 0.3, "cp_iron", sides=8)
# rust streaks off the cap edge
rnd = random.Random(4)
for _ in range(10):
    ln = rnd.uniform(0.4, 1.3)
    box((rnd.uniform(0.12, 0.3), ln, 0.012), (rnd.uniform(-1.9, 1.9), 2.1 - ln / 2, hd + 0.045), "cp_streak")
    box((0.012, ln, rnd.uniform(0.12, 0.3)), (hw + 0.045, 2.1 - ln / 2, rnd.uniform(-2.7, 2.7)), "cp_streak")

# ------------------------------------------------------------ crusher wall: the compactor's platen, the arena landmark.
# Origin bottom-centre of the back face, faces +Z; 16 m wide, 9.5 m tall, 1.1 m deep.
piece("cp_crusher_wall")
box((16, 9.5, 0.3), (0, 4.75, 0.15), "cp_iron")
# the platen: heavy ribbed plate, off-centre and tilted a hair as if the press died mid-stroke
for i in range(8):
    y = 1.0 + i * 1.0
    box((15.4, 0.78, 0.34), (0, y + 0.1, 0.46), "cp_rust_dark" if i % 3 else "cp_rust")
    box((15.6, 0.09, 0.42), (0, y - 0.32, 0.48), "cp_steel")
# hazard band, dull ochre on iron
box((15.4, 0.7, 0.4), (0, 0.5, 0.45), "cp_iron")
for i in range(26):
    box((0.38, 0.7, 0.05), (-7.4 + i * 0.6, 0.5, 0.68), "cp_hazard", rot=(0, 0, 0))
# guide rails and the three giant hydraulic cylinders that drove it
for x in (-7.5, -2.5, 2.5, 7.5):
    box((0.55, 9.5, 0.4), (x, 4.75, 0.5), "cp_steel")
for x in (-5.0, 0.0, 5.0):
    tube((x, 3.2, 0.9), (x, 9.3, 0.9), 0.62, "cp_iron", sides=10)
    tube((x, 3.0, 0.9), (x, 4.0, 0.9), 0.36, "cp_steel", sides=8)
    for y in (4.6, 6.0, 7.4, 8.8):
        tube((x, y - 0.06, 0.9), (x, y + 0.06, 0.9), 0.7, "cp_steel", sides=10)
# bolts in rows on the plate
for i in range(12):
    for j in (2.2, 4.8, 7.4):
        box((0.12, 0.12, 0.08), (-7.0 + i * 1.27, j, 0.7), "cp_steel")
# long rust runs
rnd = random.Random(9)
for _ in range(18):
    ln = rnd.uniform(1.2, 4.5)
    box((rnd.uniform(0.15, 0.5), ln, 0.02), (rnd.uniform(-7.5, 7.5), 9.2 - ln / 2, 0.66), "cp_streak")
# bone-white stencilled numerals bar (warm bone, not a guide colour)
box((3.2, 0.5, 0.03), (-4.6, 8.6, 0.67), "cp_bone")
box((1.1, 0.5, 0.03), (-1.9, 8.6, 0.67), "cp_bone")

# ------------------------------------------------------------ scrap-sheet wall bay (wall face z = 0, 3.4 x 4.2, 0.35 deep)
piece("cp_wall_bay")
box((3.4, 4.2, 0.12), (0, 2.1, 0.06), "cp_rust_dark")
corrugated("x", (-0.85, 0.2), 1.55, 0.1, 3.7, "cp_rust", pitch=0.28, amp=0.04)
corrugated("x", (0.88, 0.17), 1.5, 0.3, 4.1, "cp_cont_teal", pitch=0.28, amp=0.04)
box((3.4, 0.16, 0.3), (0, 4.12, 0.18), "cp_iron")
for x in (-1.7, 0.0, 1.7):
    box((0.18, 4.2, 0.32), (x, 2.1, 0.2), "cp_steel")
box((1.0, 0.9, 0.05), (-0.9, 1.3, 0.28), "cp_plate", rot=(0, 0, 0.05))
box((0.8, 0.6, 0.05), (1.0, 2.4, 0.26), "cp_cont_ochre", rot=(0, 0, -0.08))
rnd = random.Random(6)
for _ in range(7):
    ln = rnd.uniform(0.6, 2.0)
    box((rnd.uniform(0.1, 0.25), ln, 0.012), (rnd.uniform(-1.5, 1.5), 3.9 - ln / 2, 0.37), "cp_streak")

# ------------------------------------------------------------ low cover shell (4.0 x 1.1 x 1.0 collision box)
piece("cp_cover_low")
box((4.03, 0.8, 1.03), (0, 0.4, 0), "cp_rust_dark")
for i in range(5):
    box((0.62, 0.3, 1.08), (-1.6 + i * 0.8, 0.945, 0), "cp_iron" if i % 2 else "cp_steel")
box((4.06, 0.1, 1.06), (0, 1.045, 0), "cp_rust")  # top 1.095 .. 1.105: shell tops sit 5 mm over 1.1
for x in (-1.9, 0, 1.9):
    tube((x, 0.05, 0.54), (x, 0.7, 0.54), 0.06, "cp_steel", sides=5)
for _ in range(1):
    box((3.2, 0.14, 0.03), (0, 0.5, 0.53), "cp_hazard")

# ------------------------------------------------------------ scrap piles (crushed cubes, tyres, plates)
def scrap_pile(name, seed, spread):
    piece(name)
    rnd = random.Random(seed)
    mats = ("cp_rust", "cp_rust_dark", "cp_steel", "cp_cont_teal", "cp_cont_rust", "cp_iron")
    n = 7
    for i in range(n):
        s = rnd.uniform(0.7, 1.15)
        x = (i - n / 2) * spread / n + rnd.uniform(-0.2, 0.2)
        z = rnd.uniform(-0.5, 0.5)
        lvl = 0 if i < 5 else 1
        y = s / 2 + lvl * 0.8
        if lvl:
            x = rnd.uniform(-0.8, 0.8)
        box((s, s * rnd.uniform(0.7, 1.0), s * rnd.uniform(0.8, 1.1)), (x, y, z), rnd.choice(mats),
            rot=(rnd.uniform(-0.12, 0.12), rnd.uniform(0, 1.2), rnd.uniform(-0.12, 0.12)))
    for i in range(3):
        x = rnd.uniform(-1.6, 1.6)
        z = rnd.uniform(0.55, 0.9)
        tube((x, 0.15, z), (x, 0.4, z), 0.42, "cp_iron", sides=8)
        tube((x, 0.4, z), (x, 0.42, z), 0.2, "cp_steel", sides=6)
    for i in range(4):
        box((rnd.uniform(0.5, 1.1), 0.05, rnd.uniform(0.4, 0.8)), (rnd.uniform(-1.8, 1.8), rnd.uniform(0.1, 1.1), rnd.uniform(-0.9, 0.9)),
            "cp_plate", rot=(rnd.uniform(-0.5, 0.5), rnd.uniform(0, 3), rnd.uniform(-0.5, 0.5)))


scrap_pile("cp_scrap_pile_a", 21, 4.0)
scrap_pile("cp_scrap_pile_b", 22, 3.2)

# ------------------------------------------------------------ ladder (origin bottom, rungs facing +Z, 2.6 m)
piece("cp_ladder")
for x in (-0.28, 0.28):
    box((0.07, 2.7, 0.07), (x, 1.35, 0.06), "cp_steel")
for i in range(9):
    tube((-0.28, 0.25 + i * 0.28, 0.06), (0.28, 0.25 + i * 0.28, 0.06), 0.02, "cp_steel", sides=5)
for y in (0.4, 1.4, 2.4):
    box((0.07, 0.06, 0.12), (-0.28, y, 0.03), "cp_iron")
    box((0.07, 0.06, 0.12), (0.28, y, 0.03), "cp_iron")

# ------------------------------------------------------------ cable span (origin one end, runs along +Z 10 m, sags 0.8)
piece("cp_cable_span")
for dx, dy, r in ((0, 0, 0.055), (0.13, 0.05, 0.045), (-0.12, -0.04, 0.05), (0.02, -0.12, 0.04)):
    pts = sag_points((dx, dy, 0), (dx, dy, 10), 0.8)
    cable(pts, r, "cp_cable")
for t in (0.15, 0.5, 0.85):
    p = sag_points((0, 0, 0), (0, 0, 10), 0.8, n=20)[int(t * 20)]
    box((0.36, 0.3, 0.14), (p.x, p.y - 0.03, p.z), "cp_iron")
    box((0.12, 0.12, 0.12), (p.x, p.y + 0.12, p.z), "cp_steel")

# ------------------------------------------------------------ chute hood: a container lip over a spawn mouth plus hanging plates
# origin on the wall at the chute's centre (floor level), faces +X (the pit); chute mouth ~2.74 wide x 2.9 tall at x = 0..0.2
piece("cp_chute_hood")
box((1.9, 0.3, 3.2), (0.95, 3.1, 0), "cp_cont_rust")      # overhanging container lip
box((0.1, 0.16, 3.26), (1.9, 3.0, 0), "cp_iron")
box((1.9, 0.08, 3.2), (0.95, 3.26, 0), "cp_rust_dark")
for z in (-1.4, 0.0, 1.4):
    box((0.12, 0.7, 0.16), (0.06, 3.4, z), "cp_iron")
# hanging plates on chains, staggered lengths so the mouth is screened but enemies still read coming out
rnd = random.Random(31)
for i, z in enumerate((-1.25, -0.42, 0.42, 1.25)):
    ln = rnd.uniform(1.9, 2.25)
    sway = rnd.uniform(-0.06, 0.06)
    mat = ("cp_plate", "cp_rust_dark", "cp_cont_teal", "cp_plate")[i]
    box((0.07, ln, 0.78), (1.62, 2.98 - ln / 2, z), mat, rot=(0, 0, sway))
    box((0.09, 0.15, 0.5), (1.62, 2.98 - 0.07, z), "cp_iron")
    tube((1.62, 3.0, z - 0.25), (1.62, 3.0 - 0.0, z - 0.25), 0.02, "cp_iron", sides=4)
    for dz in (-0.25, 0.25):
        tube((1.62, 2.98, z + dz), (1.62, 3.12, z + dz), 0.022, "cp_steel", sides=4)

# ------------------------------------------------------------ jury-rigged hook hoisting a wreck armour plate (origin = top of chain)
piece("cp_hook_plate")
for i in range(6):
    y = -i * 0.3
    box((0.06, 0.34, 0.1), (0, y - 0.17, 0), "cp_iron", rot=(0, math.radians(90 * (i % 2)), 0))
box((0.28, 0.18, 0.2), (0, -1.9, 0), "cp_steel")
# the hook: a J of short beams
tube((0, -2.0, 0), (0, -2.6, 0), 0.07, "cp_iron", sides=6)
tube((0, -2.6, 0), (0.2, -2.78, 0), 0.07, "cp_iron", sides=6)
tube((0.2, -2.78, 0), (0.42, -2.62, 0), 0.07, "cp_iron", sides=6)
tube((0.42, -2.62, 0), (0.42, -2.45, 0), 0.05, "cp_iron", sides=6)
# strap + the plate (bent, bullet-holed)
tube((0.36, -2.5, 0), (0.1, -3.0, 0), 0.025, "cp_steel", sides=4)
box((1.6, 1.5, 0.08), (0.18, -3.5, 0.0), "cp_plate", rot=(0, 0, 0.18))
box((1.4, 0.2, 0.12), (0.1, -3.2, 0.0), "cp_rust_dark", rot=(0, 0, 0.18))
for i in range(4):
    box((0.12, 0.12, 0.1), (-0.4 + i * 0.35, -3.9 + (i % 2) * 0.25, 0.0), "cp_iron", rot=(0, 0, 0.18))
box((0.4, 0.08, 0.1), (0.62, -3.2, 0.0), "cp_bone", rot=(0, 0, 0.18))  # a daubed tally mark

# ------------------------------------------------------------ half-built jackal cage (origin bottom centre, 2.2 x 1.7 x 1.9)
piece("cp_cage_half")
box((2.2, 0.1, 1.7), (0, 0.05, 0), "cp_iron")
for sx in (-1, 1):
    for sz in (-1, 1):
        tube((sx * 1.05, 0.1, sz * 0.8), (sx * 1.05, 1.9 if sz < 0 or sx < 0 else 1.2, sz * 0.8), 0.04, "cp_steel", sides=5)
# finished side: tall bars on the back and the left; the front and right are still bare
for i in range(9):
    x = -1.05 + i * 0.2625
    tube((x, 0.1, -0.8), (x, 1.9, -0.8), 0.022, "cp_rust", sides=4)
for i in range(7):
    z = -0.8 + i * 0.2667
    tube((-1.05, 0.1, z), (-1.05, 1.9, z), 0.022, "cp_rust", sides=4)
for y in (0.6, 1.2, 1.88):
    tube((-1.05, y, -0.8), (1.05, y, -0.8), 0.03, "cp_steel", sides=4)
    tube((-1.05, y, -0.8), (-1.05, y, 0.8), 0.03, "cp_steel", sides=4)
# unfinished: loose bars leaning, an unlit weld rig, stacked bar stock
for i, x in enumerate((0.0, 0.3, 0.55)):
    tube((x, 0.1, 0.78), (x + 0.15 + i * 0.05, 1.5 - i * 0.2, 0.5), 0.022, "cp_rust", sides=4)
box((0.45, 0.35, 0.3), (0.78, 0.275, 0.5), "cp_iron")
tube((0.78, 0.45, 0.5), (0.4, 0.9, 0.2), 0.02, "cp_cable", sides=4)
for i in range(4):
    tube((0.9, 0.16 + i * 0.05, 0.0 + 0.0), (0.9, 0.16 + i * 0.05, -0.55 + i * 0.01), 0.025, "cp_steel", sides=4)

# ------------------------------------------------------------ export
try:
    for name, objs in PIECES.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
        bpy.ops.object.join()
        obj = bpy.context.view_layer.objects.active
        obj.name = name
        obj.data.name = name
        obj.data.calc_loop_triangles()
        assign_metric_uv(obj)  # #1029: after the triangle count, UVs only; the count does not change
        print("TRIS %s %d" % (name, len(obj.data.loop_triangles)))
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
                                  use_selection=True, export_apply=True, export_yup=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "crusher_pit_kit.blend"), compress=True)
except Exception:
    traceback.print_exc(file=sys.stdout)
    raise
