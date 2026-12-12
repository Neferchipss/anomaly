"""Slanted Bazaar kit (#408, Level 3 arena 1): builds every prop procedurally, saves the .blend and
exports one .glb per piece into game/art/env/level3/.

Run:  blender -b --python art-src/env/level3/build_bazaar_kit.py
Helpers take GODOT coordinates (x right, y up, z toward the viewer); 1 unit = 1 m.
Wall pieces face +Z with the wall surface at z = 0. Cover shells wrap the arena's collision boxes
(origin = box centre, bottom) and envelope them by 1-2 cm, tops 5-8 mm above, so the greybox never shows.
Materials ending in `_nl` get no ink outline (flat paint decals). No amber, cyan, red or acid green.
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
REPO = os.path.abspath(os.path.join(ROOT, "..", "..", ".."))
OUT = os.path.join(REPO, "game", "art", "env", "level3")
os.makedirs(OUT, exist_ok=True)

PALETTE = {
    "bz_rust": "8f4f33",
    "bz_rust_dark": "5c3427",
    "bz_cream": "d2bf98",
    "bz_glass_nl": "2b2629",
    "bz_iron": "3a3638",
    "bz_corr": "a98260",
    "bz_corr_teal": "5d8480",
    "bz_corr_rust": "8a5a40",
    "bz_plank": "a07f58",
    "bz_plank_dark": "6e5338",
    "bz_tarp": "dccaa0",
    "bz_tarp_ochre": "b4854a",
    "bz_tarp_teal": "4f7c78",
    "bz_cloth_a": "e4dac3",
    "bz_cloth_b": "9a735c",
    "bz_cloth_c": "6f8f88",
    "bz_rope": "2a2321",
    "bz_scorch_nl": "2a2123",
    "bz_scorch": "2a2123",
    "bz_bone": "e8e0cc",
    "bz_bone_nl": "e8e0cc",
    "bz_sack": "b39d72",
    "bz_ink_nl": "1c1618",
    "bz_maroon_nl": "5a2c2a",
    "bz_ray_nl": "c99a5b",
    "bz_paint_nl": "d9c9a2",
    "bz_teal_nl": "4f7c78",
}

bpy.ops.wm.read_factory_settings(use_empty=True)


sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from metric_uv import assign_metric_uv  # noqa: E402 (#1057)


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


def rotm(rot):
    return Matrix.Rotation(rot[1], 3, "Y") @ Matrix.Rotation(rot[0], 3, "X") @ Matrix.Rotation(rot[2], 3, "Z")


def box(size, loc, mat, rot=(0, 0, 0), bevel=0.0):
    r = rotm(rot)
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


def plate(pts, t, mat):
    """Closed prism: the polygon `pts` (any winding) extruded `t` along its normal (a thin sheet)."""
    p = [Vector(q) for q in pts]
    n = (p[1] - p[0]).cross(p[2] - p[0]).normalized() * t
    verts = p + [q + n for q in p]
    k = len(p)
    faces = [tuple(range(k)), tuple(range(2 * k - 1, k - 1, -1))]
    faces += [(i, (i + 1) % k, k + (i + 1) % k, k + i) for i in range(k)]
    return mesh(verts, faces, mat)


def rect(c, w, h, mat, t=0.02, rot=(0, 0, 0)):
    """Thin plate of w x h in the XY plane (facing +Z) centred at c."""
    r = rotm(rot)
    pts = [Vector(c) + r @ Vector(v) for v in ((-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0))]
    return plate(pts, t, mat)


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


def wheel(c, axis_x, r, w, mat_tire="bz_iron", mat_hub="bz_rust_dark"):
    c = Vector(c)
    d = Vector((axis_x, 0, 0))
    tube(c - d * w / 2, c + d * w / 2, r, mat_tire, sides=10)
    tube(c + d * w / 2 * 0.9, c + d * w / 2 * 1.15, r * 0.55, mat_hub, sides=8)


# ====================================================================== bus hulls
def bus(variant):
    """Cover shell for the 2.5 x 2.2 x 10 hull box; origin = box centre, bottom; front (cab) at -Z."""
    rnd = random.Random(40 + variant)
    L, W = 10.04, 2.54
    box((W, 1.15, L), (0, 0.575, 0), "bz_rust", bevel=0.04)  # lower body
    box((W, 0.8, L), (0, 1.55, 0), "bz_cream", bevel=0.03)  # window belt (faded paint)
    box((W, 0.257, L), (0, 2.0785, 0), "bz_rust_dark", bevel=0.03)  # roof cap, top 2.207
    for sx in (-1, 1):
        x = sx * 1.272
        for i in range(7):  # windows, one smashed gap per side
            z = -4.1 + i * 1.3 + (0.1 if i > 3 else 0.0)
            rect((x, 1.58, z), 1.0, 0.56, "bz_glass_nl", 0.012, rot=(0, sx * math.pi / 2, 0))
        # rust streaks and a patched panel on the lower body
        for i in range(5):
            z = rnd.uniform(-4.4, 4.4)
            rect((x + sx * 0.002, rnd.uniform(0.3, 0.9), z), rnd.uniform(0.5, 1.4), rnd.uniform(0.25, 0.6),
                 "bz_rust_dark" if i % 2 else "bz_corr_rust", 0.012, rot=(0, sx * math.pi / 2, 0))
        # roof drip rail, wheel arches
        box((0.06, 0.06, L - 0.2), (sx * 1.3, 1.98, 0), "bz_iron")
        for wz in (-3.3, 2.7, 3.9):
            wheel((sx * 1.2, 0.34, wz), 1, 0.56, 0.3)
    # cab end: windscreen, destination box, crash bumper, one dead lamp
    rect((0, 1.55, -5.032), 2.3, 0.62, "bz_glass_nl", 0.012, rot=(0, math.pi, 0))
    box((1.0, 0.24, 0.12), (0, 1.97, -5.06), "bz_bone")
    box((2.7, 0.28, 0.22), (0, 0.42, -5.15), "bz_iron", bevel=0.04)
    box((0.3, 0.2, 0.12), (-0.8, 0.85, -5.07), "bz_cream")
    box((0.3, 0.2, 0.12), (0.8, 0.85, -5.07), "bz_rust_dark")
    box((0.3, 1.0, 0.2), (1.18, 1.0, -5.1), "bz_iron")  # wiper-less pillar stump
    # tail end: engine louvres, ladder, number plate
    for i in range(5):
        box((1.5, 0.06, 0.06), (0, 0.5 + i * 0.16, 5.06), "bz_iron")
    box((0.5, 0.3, 0.06), (0.7, 1.2, 5.06), "bz_bone")
    for sx in (-0.9, -0.6):
        tube((sx, 0.2, 5.1), (sx, 2.1, 5.1), 0.03, "bz_iron", sides=5)
    for i in range(7):
        tube((-0.9, 0.35 + i * 0.27, 5.1), (-0.6, 0.35 + i * 0.27, 5.1), 0.025, "bz_iron", sides=5)
    # open door on the +X flank, front third, hanging off one hinge
    rect((1.272, 0.95, -3.5), 0.95, 1.7, "bz_glass_nl", 0.014, rot=(0, math.pi / 2, 0))
    box((0.9, 1.5, 0.05), (1.62, 0.95, -3.95), "bz_rust_dark", rot=(0, 1.2, 0), bevel=0.01)
    box((0.9, 0.18, 0.5), (1.45, 0.2, -3.5), "bz_iron")  # step
    if variant == 0:
        # ripped roof panel curling up, luggage bundles lashed on the roof
        box((1.2, 0.04, 1.4), (-0.5, 2.5, -1.5), "bz_rust", rot=(0.0, 0.0, 0.62))
        box((1.0, 0.04, 1.0), (0.5, 2.35, -2.3), "bz_rust_dark", rot=(0.0, 0.3, -0.35))
        for i, (z, s) in enumerate(((1.8, 0.7), (2.7, 0.55), (3.5, 0.62))):
            box((s * 1.1, 0.4, s), (-0.2 + 0.1 * i, 2.4, z), "bz_sack", bevel=0.08)
        tube((-1.0, 2.3, 1.2), (1.0, 2.3, 4.0), 0.02, "bz_rope", sides=4)
    else:
        # a low tarp stretched over the roof rack and a teal sheet nailed to the flank
        rect((0.0, 2.27, 2.5), 2.1, 3.0, "bz_tarp_teal", 0.03, rot=(-math.pi / 2, 0, 0))
        for i in range(4):
            box((2.2, 0.05, 0.05), (0, 2.3, 1.4 + i * 0.7), "bz_rope")
        rect((-1.29, 1.0, 3.0), 1.6, 0.9, "bz_corr_teal", 0.03, rot=(0, -math.pi / 2, 0))
        box((0.25, 0.7, 0.25), (-0.4, 2.55, -1.0), "bz_iron")  # dead roof AC pod
        box((0.6, 0.12, 0.6), (-0.4, 2.95, -1.0), "bz_iron")


def gouge(skew_deg):
    """Tread gouge through a bus, built in the hull frame; the street axis crosses it at `skew_deg`."""
    sk = math.tan(math.radians(skew_deg))
    half = 1.4 / math.cos(math.radians(skew_deg))  # band half-width along the hull (2.8 m across the street axis)
    rnd = random.Random(int(skew_deg) * 7)
    roof = 2.211
    for k in range(7):  # scorched roof band, in slices so it follows the skew
        x0, x1 = -1.27 + k * 2.54 / 7, -1.27 + (k + 1) * 2.54 / 7
        plate([(x0, roof, x0 * sk - half), (x1, roof, x1 * sk - half), (x1, roof, x1 * sk + half), (x0, roof, x0 * sk + half)],
              0.004, "bz_scorch_nl")
    # torn metal curling up along both band edges
    for sgn in (-1, 1):
        for k in range(4):
            x = -1.0 + k * 0.66 + rnd.uniform(-0.1, 0.1)
            z = x * sk + sgn * half
            box((0.55, 0.04, rnd.uniform(0.35, 0.7)), (x, roof + 0.2, z + sgn * 0.2), "bz_rust",
                rot=(sgn * rnd.uniform(0.7, 1.1), 0.1, 0))
    # tall black bites out of both flanks, with jagged teeth
    for sx in (-1, 1):
        xe = sx * 1.272
        zc = xe * sk
        rect((xe, 1.2, zc), 2 * half * 0.92, 1.9, "bz_scorch_nl", 0.016, rot=(0, sx * math.pi / 2, 0))
        for k in range(6):
            z = zc - half * 0.85 + k * (half * 1.7) / 5
            box((0.05, rnd.uniform(0.2, 0.5), 0.25), (xe + sx * 0.02, 2.1 - 0.1, z), "bz_rust_dark",
                rot=(rnd.uniform(-0.3, 0.3), 0, 0))
            box((0.05, rnd.uniform(0.15, 0.4), 0.22), (xe + sx * 0.02, 0.35, z + 0.1), "bz_rust_dark")
    # tread chevrons stamped across the roof (they point down the street, toward the Plaza)
    for k in range(6):
        z = -half * 0.8 + k * half * 1.6 / 5
        for sx in (-1, 1):
            box((0.9, 0.012, 0.09), (sx * 0.62, roof + 0.012, z + (0 if sx > 0 else 0.0)), "bz_rust_dark",
                rot=(0, sx * 0.5, 0))


for v in (0, 1):
    piece("l3_bus_hull_%s" % "ab"[v])
    bus(v)
piece("l3_bus_gouge_a")
gouge(-55)  # for hulls yawed +35 deg: the street axis crosses them at -55 deg in hull space
piece("l3_bus_gouge_b")
gouge(55)


# ====================================================================== crates, carts
def step_crate():
    box((1.62, 1.107, 1.62), (0, 0.5535, 0), "bz_plank_dark", bevel=0.03)
    for sx, sz, rr in ((0, 1, 0), (0, -1, 0), (1, 0, math.pi / 2), (-1, 0, math.pi / 2)):
        c = (sx * 0.822, 0, sz * 0.822)
        for y in (0.2, 0.55, 0.9):
            box((1.5, 0.2, 0.03) if rr == 0 else (0.03, 0.2, 1.5), (c[0] if rr else 0, y, c[2] if not rr else 0),
                "bz_plank", bevel=0.01)
        d = 0.9 if rr == 0 else 0.0
        box((1.5, 0.08, 0.03) if rr == 0 else (0.03, 0.08, 1.5), (c[0] if rr else 0, 0.55, c[2] if not rr else 0),
            "bz_plank_dark", rot=(0, 0, 0.0))
    for sz in (-1, 1):
        rect((0.0, 0.62, sz * 0.838), 0.7, 0.3, "bz_bone_nl", 0.01, rot=(0, 0 if sz > 0 else math.pi, 0))
    tube((-0.83, 0.1, -0.83), (-0.83, 1.05, 0.83), 0.018, "bz_rope", sides=4)
    tube((0.83, 0.1, -0.83), (0.83, 1.05, 0.83), 0.018, "bz_rope", sides=4)


piece("l3_step_crate")
step_crate()


def cart(variant):
    """Shell over the 2.0 x 1.1 x 1.1 bed; origin = cart base centre."""
    box((2.04, 1.076, 1.14), (0, 0.538, 0), "bz_plank_dark", bevel=0.03)
    for sz in (-1, 1):
        for y in (0.2, 0.5, 0.8):
            box((2.0, 0.24, 0.03), (0, y, sz * 0.575), "bz_plank", bevel=0.01)
    for sx in (-1, 1):
        for y in (0.2, 0.5, 0.8):
            box((0.03, 0.24, 1.08), (sx * 1.025, y, 0), "bz_plank", bevel=0.01)
    wheel((0.0, 0.5, 0.0), 1, 0.5, 1.5, "bz_plank_dark", "bz_iron")
    for sz in (-1, 1):  # wheels outside the bed, with spokes
        c = Vector((0.1, 0.5, sz * 0.72))
        tube(c - Vector((0, 0, 0.05)), c + Vector((0, 0, 0.05)), 0.5, "bz_plank_dark", sides=12)
        tube(c + Vector((0, 0, 0.04 * sz)), c + Vector((0, 0, 0.08 * sz)), 0.1, "bz_iron", sides=6)
    for sz in (-0.4, 0.4):  # pull handles resting on the ground
        tube((-0.95, 0.75, sz), (-2.35, 0.1, sz), 0.04, "bz_plank", sides=5)
    box((0.1, 0.4, 0.9), (-2.3, 0.2, 0), "bz_plank_dark")
    if variant == 0:  # loaded on the left, empty on the right, a crate dropped at the end
        for i, (x, y, z) in enumerate(((-0.55, 1.28, 0.0), (-0.15, 1.28, -0.2), (-0.55, 1.62, 0.1))):
            box((0.7, 0.38, 0.55), (x, y, z), "bz_sack", bevel=0.09)
        box((0.5, 0.45, 0.5), (0.5, 1.3, 0.1), "bz_plank_dark", bevel=0.02)
        box((0.6, 0.6, 0.6), (1.45, 0.3, 0.5), "bz_plank", rot=(0, 0.4, 0), bevel=0.02)
        tube((-0.9, 1.2, -0.45), (0.2, 1.2, 0.45), 0.02, "bz_rope", sides=4)
    else:  # tipped sack, a tarp half pulled over, a spilled fan of crates
        box((0.9, 0.34, 0.6), (-0.4, 1.26, 0.0), "bz_sack", rot=(0, 0, 0.25), bevel=0.09)
        rect((0.4, 1.27, 0.0), 1.1, 1.0, "bz_tarp", 0.03, rot=(-math.pi / 2, 0, 0.1))
        box((0.6, 0.34, 0.4), (1.55, 0.18, 0.45), "bz_sack", rot=(0, 0.5, 0.0), bevel=0.09)
        box((0.5, 0.5, 0.5), (1.6, 0.25, -0.3), "bz_plank", rot=(0, -0.3, 0), bevel=0.02)


for v in (0, 1):
    piece("l3_cart_%s" % "ab"[v])
    cart(v)


# ====================================================================== stall screen (2.2 high cover box)
def stall_screen():
    """Shell for the 3.4 x 2.2 x 0.3 screen; front +Z; a tarp roof slopes back over the chute behind it."""
    box((3.4, 2.2, 0.3), (0, 1.1, 0), "bz_corr_rust", bevel=0.03)
    box((3.44, 0.1, 0.34), (0, 2.205, 0), "bz_plank_dark")
    for i in range(7):  # corrugation ribs and mixed patches
        box((0.05, 2.0, 0.03), (-1.5 + i * 0.5, 1.1, 0.162), "bz_corr_teal" if i % 3 == 0 else "bz_corr")
    rect((-0.8, 1.2, 0.165), 1.3, 1.0, "bz_corr_teal", 0.02)
    rect((0.9, 0.9, 0.165), 1.1, 0.8, "bz_tarp", 0.02)
    for sx in (-1.62, 1.62):
        box((0.12, 2.5, 0.12), (sx, 1.25, 0.16), "bz_plank_dark")
    box((1.4, 0.35, 0.03), (0.0, 1.9, 0.17), "bz_bone_nl")  # painted stall sign
    for k in range(4):
        box((0.22, 0.06, 0.03), (-0.5 + k * 0.33, 1.9, 0.19), "bz_ink_nl")
    # canopy over the chute: a sagging tarp on two poles
    plate([(-1.75, 2.25, 0.0), (1.75, 2.25, 0.0), (1.9, 3.9, -2.3), (-1.9, 3.9, -2.3)], 0.04, "bz_tarp_ochre")
    for sx in (-1, 1):
        tube((sx * 1.85, 0.0, -2.3), (sx * 1.9, 3.9, -2.3), 0.05, "bz_plank_dark", sides=6)
    for k in range(5):
        x = -1.5 + k * 0.75
        box((0.03, 0.03, 2.4), (x, 3.1, -1.15), "bz_rope", rot=(0.55, 0, 0))


piece("l3_stall_screen")
stall_screen()


# ====================================================================== wall facades (face +Z, wall at z = 0)
def awning(w, y0, depth, drop, stripes=6, over=0.04):
    n = stripes
    for i in range(n):
        x0 = -w / 2 + i * w / n
        x1 = x0 + w / n
        plate([(x0, y0, over), (x1, y0, over), (x1, y0 - drop, depth), (x0, y0 - drop, depth)], 0.03,
              "bz_tarp" if i % 2 == 0 else "bz_tarp_ochre")
    for sx in (-w / 2, w / 2):
        tube((sx, y0 - drop - 0.05, depth), (sx, 0.9, depth), 0.035, "bz_plank_dark", sides=5)
    box((w, 0.16, 0.03), (0, y0 - drop - 0.08, depth), "bz_tarp_ochre")  # valance


def facade(variant):
    rnd = random.Random(70 + variant)
    box((3.4, 0.5, 0.1), (0, 0.25, 0.05), "bz_plank_dark")  # grimy skirt
    if variant == 0:  # shop front with door, shuttered window, awning and sign
        rect((-0.8, 1.0, 0.03), 1.0, 2.0, "bz_glass_nl", 0.02)
        for sx in (-1.32, -0.28):
            box((0.1, 2.1, 0.12), (sx, 1.05, 0.08), "bz_plank_dark")
        box((1.14, 0.1, 0.12), (-0.8, 2.05, 0.08), "bz_plank_dark")
        box((0.5, 1.9, 0.05), (-0.25, 1.0, 0.42), "bz_corr_teal", rot=(0, -1.1, 0))
        rect((0.95, 1.55, 0.03), 1.1, 0.9, "bz_glass_nl", 0.02)
        box((0.42, 0.9, 0.05), (0.32, 1.55, 0.3), "bz_corr_teal", rot=(0, 1.2, 0))
        box((0.42, 0.9, 0.05), (1.58, 1.55, 0.3), "bz_corr", rot=(0, -1.2, 0))
        box((1.3, 0.1, 0.2), (0.95, 1.05, 0.12), "bz_plank_dark")
        awning(3.2, 2.75, 1.1, 0.55)
        box((2.6, 0.6, 0.08), (0, 3.45, 0.1), "bz_bone", bevel=0.02)
        for k in range(5):
            box((0.28, 0.32, 0.04), (-0.95 + k * 0.48, 3.45, 0.16), "bz_ink_nl")
        rect((-1.0, 4.1, 0.05), 1.4, 0.8, "bz_corr_teal", 0.03)
        tube((-1.7, 3.95, 0.1), (1.7, 3.5, 0.4), 0.02, "bz_rope", sides=4)
        tube((-1.7, 4.15, 0.1), (1.7, 3.8, 0.4), 0.02, "bz_rope", sides=4)
    elif variant == 1:  # market stall: counter, half-packed crates, roller shutter half down
        box((2.9, 0.95, 0.7), (0, 0.475, 0.4), "bz_plank_dark", bevel=0.03)
        box((3.0, 0.08, 0.8), (0, 0.97, 0.4), "bz_plank", bevel=0.02)
        for i in range(3):
            box((0.5, 0.4, 0.45), (-1.0 + i * 0.55, 1.2, 0.35), "bz_plank_dark" if i % 2 else "bz_plank", bevel=0.02)
        box((0.8, 0.32, 0.5), (1.0, 1.15, 0.4), "bz_sack", bevel=0.09)
        box((0.55, 0.5, 0.5), (1.15, 1.45, 0.3), "bz_sack", rot=(0, 0.3, 0), bevel=0.09)
        rect((0.0, 2.1, 0.03), 2.9, 1.7, "bz_glass_nl", 0.02)
        box((3.0, 0.9, 0.12), (0, 3.15, 0.14), "bz_corr", bevel=0.02)  # roller shutter half down
        for i in range(8):
            box((3.0, 0.03, 0.04), (0, 2.75 + i * 0.1, 0.22), "bz_rust_dark")
        awning(3.4, 2.65, 1.5, 0.45, stripes=7)
        for k, c in enumerate(("bz_cloth_a", "bz_cloth_b", "bz_cloth_c")):
            tube((-0.9 + k * 0.9, 2.1, 0.9), (-0.9 + k * 0.9, 1.75, 0.9), 0.012, "bz_rope", sides=3)
            box((0.3, 0.4, 0.03), (-0.9 + k * 0.9, 1.55, 0.9), c)
        box((1.6, 0.45, 0.06), (0, 3.95, 0.1), "bz_bone", bevel=0.02)
        for k in range(4):
            box((0.25, 0.25, 0.03), (-0.6 + k * 0.4, 3.95, 0.14), "bz_ink_nl")
    else:  # two-level shanty: plank balcony, rail, door, ladder, stacked crates
        rect((-0.9, 1.0, 0.03), 0.95, 2.0, "bz_glass_nl", 0.02)
        box((0.12, 2.1, 0.14), (-1.4, 1.05, 0.08), "bz_plank_dark")
        box((0.12, 2.1, 0.14), (-0.4, 1.05, 0.08), "bz_plank_dark")
        box((3.3, 0.16, 1.0), (0.0, 3.0, 0.5), "bz_plank", bevel=0.02)  # balcony slab
        for i in range(4):
            box((0.12, 0.3, 1.0), (-1.4 + i * 0.93, 2.8, 0.5), "bz_plank_dark")
        for sx in (-1.6, 0.0, 1.6):
            tube((sx, 3.08, 0.95), (sx, 3.95, 0.95), 0.04, "bz_plank_dark", sides=5)
        for y in (3.55, 3.95):
            tube((-1.6, y, 0.95), (1.6, y - 0.05, 0.95), 0.03, "bz_rope", sides=4)
        rect((0.4, 3.9, 0.03), 0.9, 1.1, "bz_glass_nl", 0.02)
        rect((-0.9, 4.0, 0.03), 0.9, 1.2, "bz_corr_teal", 0.03)
        for k, (x, y) in enumerate(((1.35, 0.3), (1.35, 0.78), (0.8, 0.3))):
            box((0.5, 0.45, 0.5), (x, y, 0.4), "bz_plank" if k % 2 else "bz_plank_dark", rot=(0, 0.1 * k, 0), bevel=0.02)
        for sx in (1.05, 1.45):
            tube((sx, 0.0, 0.5), (sx - 0.15, 3.0, 0.2), 0.03, "bz_plank_dark", sides=5)
        tube((1.05, 0.5, 0.45), (1.4, 0.5, 0.45), 0.02, "bz_plank_dark", sides=4)
        tube((0.95, 1.4, 0.4), (1.3, 1.4, 0.4), 0.02, "bz_plank_dark", sides=4)
    for k in range(3):  # nailed patches and a stray pipe on every facade
        rect((rnd.uniform(-1.3, 1.3), rnd.uniform(1.0, 4.0), 0.0), rnd.uniform(0.5, 0.9), rnd.uniform(0.4, 0.8),
             ("bz_corr", "bz_corr_rust", "bz_tarp")[k], 0.03)
    tube((1.55, 0.0, 0.12), (1.55, 4.2, 0.12), 0.05, "bz_iron", sides=6)


for v in range(3):
    piece("l3_facade_%s" % "abc"[v])
    facade(v)


# ====================================================================== tall back-wall stacks (face +Z)
def stack(variant):
    """4 m wide, 9 m tall wall of stacked shanty floors; protrusion <= 0.9 m, balconies at 3 m intervals."""
    rnd = random.Random(90 + variant)
    box((4.0, 9.0, 0.12), (0, 4.5, 0.06), "bz_plank_dark")
    for fl in range(3):
        y0 = fl * 3.0
        box((4.0, 0.16, 0.9), (0, y0 + 0.08, 0.45), "bz_plank", bevel=0.02)  # floor slab / balcony
        for sx in (-1.95, 0.0, 1.95):
            tube((sx, y0 + 0.16, 0.85), (sx, y0 + 1.05, 0.85), 0.035, "bz_plank_dark", sides=5)
        tube((-1.95, y0 + 1.0, 0.85), (1.95, y0 + 0.98, 0.85), 0.03, "bz_rope", sides=4)
        for k in range(2):
            x = -1.0 + k * 2.0 + rnd.uniform(-0.2, 0.2)
            rect((x, y0 + 1.6, 0.13), 0.9, 1.0, "bz_glass_nl", 0.02)
            box((0.5, 1.0, 0.05), (x - 0.65, y0 + 1.6, 0.3), ("bz_corr_teal", "bz_corr", "bz_plank")[(fl + k + variant) % 3],
                rot=(0, -1.15, 0))
        rect((rnd.uniform(-1.4, 1.4), y0 + 2.5, 0.13), rnd.uniform(0.8, 1.4), 0.6,
             ("bz_corr", "bz_tarp", "bz_corr_rust")[(fl + variant) % 3], 0.03)
        if (fl + variant) % 2 == 0:  # laundry pole
            tube((-1.9, y0 + 2.4, 0.7), (1.9, y0 + 2.5, 0.7), 0.025, "bz_rope", sides=4)
            for k, c in enumerate(("bz_cloth_a", "bz_cloth_b", "bz_cloth_c", "bz_cloth_a")):
                box((0.4, 0.55, 0.03), (-1.3 + k * 0.85, y0 + 2.15, 0.7), c)
    # a tank on brackets and cable bundles up the side
    tx = -1.2 if variant % 2 == 0 else 1.2
    tube((tx, 4.4, 0.6), (tx, 5.4, 0.6), 0.45, "bz_rust", sides=10)
    for sy in (4.4, 5.35):
        tube((tx - 0.5, sy, 0.6), (tx + 0.5, sy, 0.6), 0.03, "bz_iron", sides=4)
    for k in range(3):
        tube((1.7 - k * 0.12, 0.0, 0.15), (1.7 - k * 0.12 + rnd.uniform(-0.2, 0.2), 9.0, 0.15), 0.025, "bz_rope", sides=4)
    # sheet-metal roofline with a ragged edge
    for k in range(5):
        box((0.9, 0.06, 1.1), (-1.6 + k * 0.8, 9.05 + (k % 2) * 0.1, 0.5), "bz_corr" if k % 2 else "bz_corr_teal",
            rot=(-0.3, 0, 0.05 * k))


for v in range(3):
    piece("l3_stack_%s" % "abc"[v])
    stack(v)


# ====================================================================== bridges, laundry, litter
def plank_bridge():
    """Shell over a 10.4 x 0.3 x 2.2 bridge box; origin = box centre. Deck top 0.156, rope rails along both edges."""
    box((10.4, 0.28, 2.2), (0, -0.01, 0), "bz_plank_dark", bevel=0.02)
    rnd = random.Random(8)
    for i in range(9):  # deck boards run across the bridge (z), with uneven ends and a missing-tooth gap
        x = -5.0 + i * 1.25
        for j in range(4):
            if (i, j) == (3, 1):
                continue
            z = -0.82 + j * 0.55
            box((1.2, 0.03, 0.52), (x + rnd.uniform(-0.02, 0.02), 0.141 + rnd.uniform(0, 0.012), z + rnd.uniform(-0.015, 0.015)),
                "bz_plank" if (i + j) % 3 else "bz_plank_dark", rot=(0, rnd.uniform(-0.03, 0.03), 0), bevel=0.008)
    for sz in (-1.12, 1.12):
        for x in (-5.0, -2.5, 0.0, 2.5, 5.0):
            tube((x, 0.1, sz), (x + rnd.uniform(-0.04, 0.04), 1.15, sz), 0.045, "bz_plank_dark", sides=5)
        for y in (0.55, 1.1):
            tube((-5.0, y, sz), (0.0, y - 0.18, sz), 0.022, "bz_rope", sides=4)
            tube((0.0, y - 0.18, sz), (5.0, y, sz), 0.022, "bz_rope", sides=4)
    box((0.5, 0.3, 0.4), (-2.4, 0.3, 0.7), "bz_sack", bevel=0.08)  # a dropped bundle on the planks


piece("l3_plank_bridge")
plank_bridge()


def laundry(length, seed):
    """Sagging line along X (origin at its centre) with a mix of shirts, sheets and rags."""
    rnd = random.Random(seed)
    n = 14
    sag = 0.35
    pts = [Vector((-length / 2 + length * i / n, -sag * (1 - (2 * i / n - 1) ** 2), 0)) for i in range(n + 1)]
    for a, b in zip(pts, pts[1:]):
        tube(a, b, 0.012, "bz_rope", sides=4)
    cols = ("bz_cloth_a", "bz_cloth_b", "bz_cloth_c")
    x = -length / 2 + 0.7
    while x < length / 2 - 0.7:
        kind = rnd.choice(("shirt", "sheet", "rag"))
        c = rnd.choice(cols)
        y = -sag * (1 - (2 * (x + length / 2) / length - 1) ** 2)
        if kind == "shirt":
            box((0.5, 0.7, 0.025), (x, y - 0.35, 0), c, rot=(0, 0, rnd.uniform(-0.05, 0.05)))
            box((0.5, 0.2, 0.025), (x - 0.26, y - 0.12, 0), c, rot=(0, 0, 0.9))
            box((0.5, 0.2, 0.025), (x + 0.26, y - 0.12, 0), c, rot=(0, 0, -0.9))
            x += 0.95
        elif kind == "sheet":
            box((1.0, 0.95, 0.025), (x + 0.2, y - 0.48, 0), c, rot=(0, 0.1, 0.03))
            x += 1.45
        else:
            box((0.4, 0.5, 0.025), (x, y - 0.25, 0), c, rot=(0, 0, 0.1))
            x += 0.8
    for sx in (-length / 2, length / 2):
        tube((sx, 0.0, 0), (sx, 0.0, 0.1), 0.03, "bz_iron", sides=4)


piece("l3_laundry_10")
laundry(10.0, 3)
piece("l3_laundry_8")
laundry(8.0, 5)


def litter(variant):
    rnd = random.Random(120 + variant)
    for i in range(5 if variant == 0 else 7):  # flat roof litter, all under 0.25 m
        x, z = rnd.uniform(-1.6, 1.6), rnd.uniform(-1.4, 1.4)
        if i % 3 == 0:
            rect((x, 0.012, z), rnd.uniform(0.8, 1.6), rnd.uniform(0.6, 1.2), ("bz_tarp", "bz_corr_teal", "bz_scorch_nl")[i % 3 if variant else 0],
                 0.02, rot=(-math.pi / 2, 0, rnd.uniform(0, 3)))
        elif i % 3 == 1:
            tube((x, 0.0, z), (x, 0.2, z), 0.3, "bz_iron", r1=0.28, sides=9)  # a tyre
            tube((x, 0.18, z), (x, 0.205, z), 0.12, "bz_rust_dark", sides=8)
        else:
            box((rnd.uniform(0.9, 1.5), 0.04, 0.16), (x, 0.03, z), "bz_plank", rot=(0, rnd.uniform(0, 3), 0))
    for i in range(3):
        rock((rnd.uniform(-1.5, 1.5), 0.05, rnd.uniform(-1.3, 1.3)), (0.3, 0.14, 0.26), "bz_corr_rust", i)


piece("l3_roof_litter_a")
litter(0)
piece("l3_roof_litter_b")
litter(1)


# ====================================================================== tread scar, curtain, tarp
def tread_scar():
    """Two scorched tread tracks 12 m long, running along -Z from the origin; 2.4 m between track centres."""
    rnd = random.Random(21)
    for sx in (-1.2, 1.2):
        for k in range(12):
            z = -k * 1.0
            w = 1.0 + rnd.uniform(-0.08, 0.08)
            rect((sx + rnd.uniform(-0.05, 0.05), 0.012, z - 0.5), w, 1.02, "bz_scorch_nl", 0.004, rot=(-math.pi / 2, 0, 0))
            # the tread block pattern: chevrons, pointing down the street
            for sgn in (-1, 1):
                box((0.55, 0.02, 0.09), (sx + sgn * 0.26, 0.026, z - 0.5), "bz_rust_dark",
                    rot=(0, -sgn * 0.7, 0), bevel=0.004)
        for k in range(14):  # gouged asphalt chunks along the track edges
            side = rnd.choice((-1, 1))
            rock((sx + side * rnd.uniform(0.55, 0.8), 0.04, -rnd.uniform(0, 12)), (rnd.uniform(0.25, 0.5), 0.16, rnd.uniform(0.2, 0.4)),
                 "bz_scorch", k + 40)


piece("l3_tread_scar")
tread_scar()


def chute_curtain():
    """3.0 m wide curtain of cloth strips on a beam, faces +Z, origin at the foot; strips leave thin gaps."""
    rnd = random.Random(33)
    box((3.2, 0.12, 0.12), (0, 3.1, 0), "bz_plank_dark")
    for sx in (-1.55, 1.55):
        tube((sx, 0.0, 0), (sx, 3.15, 0), 0.06, "bz_plank_dark", sides=6)
    cols = ("bz_cloth_a", "bz_cloth_b", "bz_cloth_c", "bz_tarp", "bz_tarp_ochre", "bz_tarp_teal")
    for i in range(9):
        x = -1.36 + i * 0.34
        h = rnd.uniform(2.5, 3.0)
        box((0.32, h, 0.03), (x, 3.04 - h / 2, rnd.uniform(-0.03, 0.03)), cols[i % 6], rot=(0, 0, rnd.uniform(-0.03, 0.03)))


piece("l3_chute_curtain")
chute_curtain()


def chute_tarp():
    """Tarp thrown over a SpawnChute casing (2.9 high, back at +Z 1.9 deep); origin = chute origin, mouth to -Z."""
    plate([(-1.55, 3.0, -0.25), (1.55, 3.0, -0.25), (1.6, 2.4, 1.95), (-1.6, 2.4, 1.95)], 0.05, "bz_tarp_ochre")
    plate([(-1.55, 3.0, -0.25), (-1.55, 3.0, 1.95), (-1.62, 0.6, 1.95), (-1.6, 0.6, -0.25)], 0.05, "bz_tarp")
    plate([(1.55, 3.0, -0.25), (1.55, 3.0, 1.95), (1.62, 0.6, 1.95), (1.6, 0.6, -0.25)], 0.05, "bz_tarp")
    plate([(-1.58, 3.0, 1.9), (1.58, 3.0, 1.9), (1.62, 0.0, 1.9), (-1.62, 0.0, 1.9)], 0.05, "bz_tarp_teal")
    for x in (-1.0, 0.0, 1.0):
        tube((x, 3.05, -0.2), (x, 3.05, 1.95), 0.025, "bz_rope", sides=4)
    for z in (0.0, 1.0):
        tube((-1.7, 2.9, z), (1.7, 2.9, z), 0.025, "bz_rope", sides=4)
    box((3.4, 0.1, 0.1), (0, 3.02, -0.3), "bz_plank_dark")


piece("l3_chute_tarp")
chute_tarp()


# ====================================================================== propaganda billboard + wayside shrine
def billboard():
    """Story placeholder (D-003 C): a hand-painted mural on the Bottom End Wall; the wreck as a sunburst idol.
    7.4 wide x 4.4 tall, origin at the board foot (y 0 to 4.4), wall at z = 0."""
    cx, cy = 0.0, 2.2
    box((7.4, 4.4, 0.1), (cx, cy, 0.07), "bz_plank_dark", bevel=0.03)  # board frame
    rect((cx, cy, 0.13), 7.0, 4.0, "bz_paint_nl", 0.01)  # cream paint
    n = 15
    for i in range(n):  # sunburst rays out of the idol
        a0 = math.pi * (0.08 + 0.84 * i / n)
        a1 = a0 + math.pi * 0.84 / n * 0.55
        r = 4.3
        plate([(cx, cy - 1.0, 0.14), (cx + math.cos(a0) * r, cy - 1.0 + math.sin(a0) * r, 0.14),
               (cx + math.cos(a1) * r, cy - 1.0 + math.sin(a1) * r, 0.14)], 0.008, "bz_ray_nl")
    rect((cx, cy - 1.95, 0.16), 7.0, 0.1, "bz_ink_nl", 0.01)  # ground line
    # the wreck: maroon dome body, eight legs, a lone eye
    for k in range(5):
        w = 2.2 - abs(k - 2) * 0.35 - (0.15 if k == 4 else 0)
        rect((cx, cy - 0.55 + k * 0.22, 0.17), max(w, 0.6) * 1.0, 0.24, "bz_maroon_nl", 0.01)
    for sgn in (-1, 1):
        for k, (ang, ln) in enumerate(((0.9, 2.3), (0.45, 2.6), (0.05, 2.4), (-0.4, 2.0))):
            a = sgn * ang
            ox = cx + sgn * 0.9
            ex = ox + sgn * math.cos(ang) * ln
            ey = cy - 0.3 - math.sin(abs(ang)) * 0.0 - (ln * 0.55) * (ang + 0.5) * 0.5 - 0.6
            tube((ox, cy - 0.35, 0.18), (ex, max(ey, cy - 1.95), 0.18), 0.07, "bz_maroon_nl", r1=0.04, sides=5)
    rect((cx, cy + 0.05, 0.19), 0.3, 0.3, "bz_bone_nl", 0.01)
    rect((cx, cy + 0.05, 0.2), 0.12, 0.12, "bz_ink_nl", 0.01)
    # kneeling figures at the foot, painted as black silhouettes with raised arms
    for k, fx in enumerate((-2.9, -2.4, -1.9, 1.9, 2.4, 2.9)):
        h = 0.7 + 0.1 * (k % 3)
        rect((cx + fx, cy - 1.95 + h / 2, 0.17), 0.28, h, "bz_ink_nl", 0.01)
        rect((cx + fx, cy - 1.95 + h + 0.1, 0.17), 0.2, 0.2, "bz_ink_nl", 0.01)
        box((0.07, 0.5, 0.01), (cx + fx - 0.14, cy - 1.95 + h + 0.3, 0.17), "bz_ink_nl", rot=(0, 0, 0.35))
        box((0.07, 0.5, 0.01), (cx + fx + 0.14, cy - 1.95 + h + 0.3, 0.17), "bz_ink_nl", rot=(0, 0, -0.35))
    # headline bars across the top and a teal border, like a hand-lettered slogan
    for k in range(9):
        box((0.42, 0.34, 0.01), (cx - 3.2 + k * 0.8, cy + 1.7, 0.16), "bz_ink_nl" if k % 3 else "bz_teal_nl")
    for sx in (-3.5, 3.5):
        tube((cx + sx, 0.0, 0.07), (cx + sx, 4.6, 0.07), 0.07, "bz_plank_dark", sides=6)


def shrine_shelf():
    """Floor shrine at the board's foot: a 0.2 m plinth, wax stubs, a bone bowl, rag ribbons (no flames)."""
    cx = 0.0
    box((3.4, 0.2, 0.8), (cx, 0.1, 0.5), "bz_plank_dark", bevel=0.03)
    rnd = random.Random(5)
    for k in range(9):
        h = rnd.uniform(0.1, 0.28)
        tube((cx - 1.4 + k * 0.35, 0.2, 0.45 + rnd.uniform(-0.2, 0.2)), (cx - 1.4 + k * 0.35, 0.2 + h, 0.5), 0.035,
             "bz_bone", sides=6)
    tube((cx, 0.2, 0.55), (cx, 0.34, 0.55), 0.22, "bz_bone", r1=0.28, sides=10)
    for k, c in enumerate(("bz_cloth_a", "bz_cloth_c", "bz_cloth_b")):
        box((0.12, 0.6, 0.02), (cx - 1.0 + k * 1.0, 0.5, 0.9), c, rot=(0.3, 0, 0.1 * (k - 1)))


piece("l3_billboard_wreck")
billboard()
piece("l3_shrine_shelf")
shrine_shelf()

# ====================================================================== export
try:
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
        bpy.context.view_layer.update()
        assign_metric_uv(obj)
        obj.data.calc_loop_triangles()
        print("TRIS %s %d" % (name, len(obj.data.loop_triangles)))
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
                                  use_selection=True, export_apply=True, export_yup=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "bazaar_kit.blend"), compress=True)
except Exception:
    traceback.print_exc(file=sys.stdout)
    raise
