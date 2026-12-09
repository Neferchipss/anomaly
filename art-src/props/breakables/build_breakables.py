"""Breakable prop kit (#629): crate, rust drum, hanging lamp, glass jar, junk pile, each intact + broken,
plus the bone-white rivet mark. Builds procedurally, saves the .blend, exports one .glb per piece.

Run:  blender -b --python art-src/props/breakables/build_breakables.py
Helpers (box, tube, rock, mesh) are the Windmill Basin kit's (art-src/env/level1/build_windmill_kit.py), same
Godot-coordinate convention: x right, y up, z towards the viewer; 1 unit = 1 m; origin = bottom centre
(the lamp's origin is its hang point). Front of every prop faces +Z (the rivet mark is on it).
No team-artist crate/drum models exist in art-src (base08 has none), so the swarm's own Windmill crate and
tipped-drum shapes are the starting point. Palette: Zone 1/2 (art bible). The rivet is bone white:
never amber, cyan, red or acid green; the lamp bulb is pale cream, not amber.
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(ROOT, "..", "..", ".."))
OUT = os.path.join(REPO, "game", "art", "props", "breakables")
os.makedirs(OUT, exist_ok=True)

PALETTE = {
    "bk_wood": "9a8062",
    "bk_wood_dark": "6e5a44",
    "bk_wood_raw": "c4ab82",      # fresh split faces
    "bk_rust": "8a5d42",
    "bk_rust_dark": "5f4436",
    "bk_iron": "3a3638",
    "bk_glass": "cfd8c8",         # pale grey-green, NOT cyan
    "bk_cream": "efe3c2",         # lamp bulb / jar contents, NOT amber
    "bk_cloth": "b9a68a",
    "bk_bone": "efe8d6",          # the rivet mark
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


def rivet_mark(c, scale=1.0):
    """The marker: a bone-white plate with four rivets and an ink slot cross, facing +Z, centred at c."""
    c = Vector(c)
    tube(c, c + Vector((0, 0, 0.022 * scale)), 0.13 * scale, "bk_bone", sides=10)
    # tube() builds around its own axis; for +Z axis the caps are the faces we see
    for sx, sy in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        o = c + Vector((sx * 0.075 * scale, sy * 0.075 * scale, 0.02 * scale))
        tube(o, o + Vector((0, 0, 0.03 * scale)), 0.022 * scale, "bk_iron", sides=5)
    box((0.13 * scale, 0.026 * scale, 0.02 * scale), c + Vector((0, 0, 0.032 * scale)), "bk_iron")
    box((0.026 * scale, 0.13 * scale, 0.02 * scale), c + Vector((0, 0, 0.032 * scale)), "bk_iron")


def rivet_mark_flat(c, scale=1.0):
    """Same plate lying flat (faces +Y) for fallen pieces."""
    c = Vector(c)
    tube(c, c + Vector((0, 0.022 * scale, 0)), 0.13 * scale, "bk_bone", sides=10)
    for sx, sz in ((-1, -1), (1, -1), (-1, 1), (1, 1)):
        o = c + Vector((sx * 0.075 * scale, 0.02 * scale, sz * 0.075 * scale))
        tube(o, o + Vector((0, 0.03 * scale, 0)), 0.022 * scale, "bk_iron", sides=5)
    box((0.13 * scale, 0.02 * scale, 0.026 * scale), c + Vector((0, 0.032 * scale, 0)), "bk_iron")
    box((0.026 * scale, 0.02 * scale, 0.13 * scale), c + Vector((0, 0.032 * scale, 0)), "bk_iron")


def ring_tyre(c, R, r, mat, rot_x=0.0, segs=9):
    c = Vector(c)
    rot = Matrix.Rotation(rot_x, 3, "X")
    for i in range(segs):
        a, b = math.tau * i / segs, math.tau * (i + 1) / segs
        p0 = c + rot @ Vector((math.cos(a) * R, 0, math.sin(a) * R))
        p1 = c + rot @ Vector((math.cos(b) * R, 0, math.sin(b) * R))
        tube(p0, p1, r, mat, sides=5)


# ================================================================== crate  0.9 x 0.9 x 0.9
CS = 0.9


def crate_intact():
    box((CS, CS, CS), (0, CS / 2, 0), "bk_wood", bevel=0.03)
    for sx in (-1, 1):
        for sz in (-1, 1):
            box((0.09, CS + 0.02, 0.09), (sx * (CS / 2 - 0.02), CS / 2, sz * (CS / 2 - 0.02)), "bk_wood_dark")
    for y in (0.07, CS - 0.07):
        for sz in (-1, 1):
            box((CS + 0.02, 0.1, 0.04), (0, y, sz * (CS / 2 + 0.005)), "bk_wood_dark")
    for sz in (-1, 1):
        box((0.1, 1.15, 0.04), (0, CS / 2, sz * (CS / 2 + 0.01)), "bk_wood_dark", rot=(0, 0, 0.66))
    for sx in (-1, 1):
        box((0.04, 0.1, CS * 0.95), (sx * (CS / 2 + 0.005), CS / 2, 0), "bk_wood_dark")
    rivet_mark((0.2, 0.66, CS / 2 + 0.03), 0.9)


def crate_broken():
    box((CS, 0.26, CS), (0, 0.13, 0), "bk_wood", bevel=0.02)
    for sx in (-1, 1):
        for sz in (-1, 1):
            box((0.09, 0.42, 0.09), (sx * (CS / 2 - 0.02), 0.21, sz * (CS / 2 - 0.02)), "bk_wood_dark")
    for i, (x, z, ry, ln) in enumerate(((-0.6, 0.55, 0.5, 0.8), (0.55, 0.62, -0.3, 0.7), (0.05, -0.62, 0.15, 0.85))):
        box((ln, 0.04, 0.16), (x, 0.03, z), "bk_wood_raw", rot=(0, ry, 0.05 * (i - 1)))
    box((0.16, 0.7, 0.04), (-0.32, 0.45, 0.5), "bk_wood_raw", rot=(0.25, 0, 0.1))
    box((0.1, 0.55, 0.04), (0.36, 0.38, 0.52), "bk_wood_raw", rot=(0.4, 0, -0.2))
    box((0.1, 0.9, 0.04), (0.7, 0.03, -0.28), "bk_wood_dark", rot=(0, 1.2, 0.0))
    box((0.55, 0.3, 0.04), (0.1, 0.12, 0.7), "bk_wood", rot=(-0.12, 0.1, 0))
    rivet_mark((0.1, 0.13, 0.725), 0.8)


# ================================================================== rust drum  r 0.30, h 0.88
def drum_intact():
    H, R = 0.88, 0.30
    tube((0, 0, 0), (0, H, 0), R, "bk_rust", sides=12)
    for y in (0.05, 0.42, H - 0.08):
        tube((0, y, 0), (0, y + 0.06, 0), R + 0.02, "bk_rust_dark", sides=12)
    tube((0, H, 0), (0, H + 0.04, 0), R - 0.03, "bk_iron", sides=12)
    tube((0.12, H + 0.04, 0.08), (0.12, H + 0.09, 0.08), 0.045, "bk_iron", sides=6)
    box((0.05, 0.34, 0.03), (-0.27, 0.64, 0.12), "bk_rust_dark", rot=(0, 0.42, 0.0))
    rivet_mark((0, 0.62, R + 0.03), 0.75)


def drum_broken():
    R = 0.30
    tube((0, 0, 0), (0, 0.34, 0), R, "bk_rust", sides=12)
    tube((0, 0.03, 0), (0, 0.09, 0), R + 0.02, "bk_rust_dark", sides=12)
    for i, a in enumerate((-0.9, -0.45, 0.45, 0.9)):
        box((0.09, 0.2 + 0.05 * (i % 2), 0.025), (math.sin(a) * R, 0.42 + 0.03 * (i % 2), math.cos(a) * R),
            "bk_rust", rot=(0, a, 0.0))
    tube((0.62, 0.02, 0.35), (0.62, 0.06, 0.35), R - 0.03, "bk_iron", sides=12)
    tube((-0.55, 0.26, 0.2), (-0.1, 0.22, 0.75), 0.26, "bk_rust", sides=10)
    tube((-0.45, 0.26, 0.24), (-0.4, 0.26, 0.26), 0.28, "bk_rust_dark", sides=10)
    box((0.3, 0.04, 0.12), (0.32, 0.03, -0.55), "bk_rust_dark", rot=(0, 0.8, 0))
    box((0.36, 0.03, 0.36), (-0.2, 0.025, -0.5), "bk_rust_dark", rot=(0, 0.3, 0))
    rivet_mark_flat((-0.2, 0.04, -0.5), 0.9)


# ================================================================== hanging lamp, origin = hang point
def lamp_intact():
    for i in range(4):
        y = -0.07 - i * 0.11
        box((0.04, 0.1, 0.02), (0, y, 0), "bk_iron", rot=(0, math.pi / 2 * (i % 2), 0))
    tube((0, -0.45, 0), (0, -0.55, 0), 0.07, "bk_iron", r1=0.04, sides=8)
    tube((0, -0.55, 0), (0, -0.9, 0), 0.07, "bk_rust", r1=0.33, sides=10)
    tube((0, -0.9, 0), (0, -0.95, 0), 0.34, "bk_rust_dark", sides=10)
    tube((0, -0.9, 0), (0, -1.08, 0), 0.1, "bk_cream", r1=0.12, sides=8)
    for a in (0.0, math.pi / 2, math.pi, 3 * math.pi / 2):
        tube(Vector((math.cos(a) * 0.34, -0.93, math.sin(a) * 0.34)), Vector((math.cos(a) * 0.15, -1.1, math.sin(a) * 0.15)),
             0.012, "bk_iron", sides=3)
    rivet_mark((0, -0.74, 0.2), 0.5)


def lamp_broken():
    for i in range(2):
        box((0.04, 0.1, 0.02), (0, -0.07 - i * 0.11, 0), "bk_iron", rot=(0, math.pi / 2 * (i % 2), 0))
    tube((0, -0.3, 0), (0.08, -0.62, 0.05), 0.012, "bk_iron", sides=3)
    tube((0.08, -0.62, 0.05), (0.2, -0.95, 0.12), 0.07, "bk_rust", r1=0.3, sides=10)
    tube((0.2, -0.95, 0.12), (0.22, -1.0, 0.13), 0.31, "bk_rust_dark", sides=10)
    for a in (0.3, 1.9, 3.4):
        box((0.07, 0.015, 0.1), (0.1 + math.cos(a) * 0.3, -1.2 - 0.1 * math.sin(a), 0.1 + math.sin(a) * 0.3),
            "bk_glass", rot=(a, a * 2, 0.4))
    tube((-0.1, -1.0, -0.04), (-0.1, -1.04, -0.04), 0.045, "bk_iron", sides=6)
    rivet_mark((0.2, -0.82, 0.38), 0.45)


# ================================================================== glass jars on a tray
def jar_one(x, z, h, r, content=True):
    tube((x, 0.04, z), (x, 0.04 + h, z), r, "bk_glass", sides=10)
    tube((x, 0.04 + h, z), (x, 0.04 + h + 0.05, z), r * 0.55, "bk_glass", sides=10)
    tube((x, 0.04 + h + 0.05, z), (x, 0.04 + h + 0.09, z), r * 0.6, "bk_iron", sides=10)
    if content:
        tube((x, 0.06, z), (x, 0.04 + h * 0.55, z), r * 0.84, "bk_cream", sides=8)


def jar_intact():
    box((0.78, 0.04, 0.4), (0, 0.02, 0), "bk_wood_dark", bevel=0.01)
    jar_one(-0.22, 0.0, 0.38, 0.14)
    jar_one(0.05, -0.03, 0.32, 0.12)
    jar_one(0.27, 0.05, 0.26, 0.1, content=False)
    rivet_mark((-0.22, 0.22, 0.15), 0.4)


def jar_broken():
    box((0.78, 0.04, 0.4), (0, 0.02, 0), "bk_wood_dark", bevel=0.01)
    for x, z, h, r in ((-0.22, 0.0, 0.1, 0.14), (0.27, 0.05, 0.07, 0.1)):
        tube((x, 0.04, z), (x, 0.04 + h, z), r, "bk_glass", sides=10)
        for k in range(5):
            a = math.tau * k / 5 + 0.3
            box((0.05, 0.1 + 0.04 * (k % 2), 0.012),
                (x + math.cos(a) * r * 0.9, 0.04 + h + 0.04, z + math.sin(a) * r * 0.9),
                "bk_glass", rot=(0, -a, 0.0))
    for a, d in ((0.2, 0.5), (1.3, 0.62), (2.4, 0.55), (3.5, 0.5), (4.6, 0.66), (5.5, 0.58)):
        box((0.09, 0.012, 0.07), (math.cos(a) * d * 0.75, 0.014, math.sin(a) * d * 0.55 + 0.08), "bk_glass",
            rot=(0, a, 0.15))
    tube((0.5, 0.0, 0.3), (0.5, 0.035, 0.3), 0.06, "bk_iron", sides=8)
    tube((-0.05, 0.055, 0.22), (0.18, 0.06, 0.25), 0.04, "bk_cream", sides=6)
    box((0.2, 0.012, 0.2), (-0.4, 0.016, 0.3), "bk_cloth", rot=(0, 0.5, 0))
    rivet_mark_flat((-0.4, 0.024, 0.3), 0.45)


# ================================================================== junk pile 1.3 x 0.8 x 1.0
def junk_intact():
    rnd = random.Random(21)
    for i in range(7):
        s = rnd.uniform(0.3, 0.5)
        rock((rnd.uniform(-0.45, 0.45), s * 0.22, rnd.uniform(-0.3, 0.3)), (s, s * 0.7, s * 0.9),
             "bk_rust_dark" if i % 2 else "bk_iron", 30 + i)
    ring_tyre((-0.28, 0.32, 0.18), 0.25, 0.07, "bk_iron", rot_x=0.9)
    box((1.2, 0.05, 0.22), (0.1, 0.5, -0.1), "bk_wood", rot=(0, 0.2, 0.32))
    box((0.7, 0.04, 0.5), (0.35, 0.35, 0.12), "bk_cloth", rot=(0.15, 0.4, 0.2))
    tube((-0.6, 0.55, -0.15), (0.5, 0.78, -0.3), 0.045, "bk_rust", sides=6)
    box((0.35, 0.3, 0.3), (0.45, 0.46, 0.2), "bk_wood_dark", rot=(0.2, 0.5, 0.15), bevel=0.02)
    box((0.5, 0.42, 0.04), (-0.1, 0.38, 0.42), "bk_rust", rot=(-0.2, 0.0, 0.05))
    rivet_mark((-0.1, 0.4, 0.45), 0.9)


def junk_broken():
    rnd = random.Random(22)
    for i in range(6):
        s = rnd.uniform(0.18, 0.3)
        rock((rnd.uniform(-0.75, 0.75), s * 0.18, rnd.uniform(-0.5, 0.5)), (s, s * 0.45, s * 0.9),
             "bk_rust_dark" if i % 2 else "bk_iron", 40 + i)
    ring_tyre((0.55, 0.07, 0.25), 0.25, 0.07, "bk_iron", rot_x=0.12)
    box((1.1, 0.04, 0.2), (-0.1, 0.05, -0.35), "bk_wood", rot=(0, 0.3, 0.04))
    box((0.7, 0.03, 0.45), (-0.3, 0.04, 0.25), "bk_cloth", rot=(0, 0.6, 0.0))
    tube((-0.7, 0.05, 0.05), (0.2, 0.06, -0.15), 0.04, "bk_rust", sides=6)
    box((0.3, 0.12, 0.3), (0.5, 0.1, -0.3), "bk_wood_dark", rot=(0.1, 0.9, 0.1), bevel=0.02)
    box((0.5, 0.03, 0.4), (0.0, 0.05, 0.6), "bk_rust", rot=(0, 0.1, 0.0))
    rivet_mark_flat((0.0, 0.065, 0.6), 0.9)


def mark_only():
    rivet_mark((0, 0, 0), 1.0)


BUILD = [
    ("bk_crate", crate_intact), ("bk_crate_broken", crate_broken),
    ("bk_drum", drum_intact), ("bk_drum_broken", drum_broken),
    ("bk_lamp", lamp_intact), ("bk_lamp_broken", lamp_broken),
    ("bk_jar", jar_intact), ("bk_jar_broken", jar_broken),
    ("bk_junk", junk_intact), ("bk_junk_broken", junk_broken),
    ("bk_rivet_mark", mark_only),
]

try:
    for name, fn in BUILD:
        piece(name)
        fn()

    for name, objs in PIECES.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
        bpy.ops.object.convert(target="MESH")
        bpy.ops.object.join()
        obj = bpy.context.view_layer.objects.active
        obj.name = name
        obj.data.name = name
        obj.data.calc_loop_triangles()
        print("TRIS %s %d" % (name, len(obj.data.loop_triangles)))
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB",
                                  use_selection=True, export_apply=True, export_yup=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "breakables.blend"), compress=True)
except Exception:
    import traceback
    import sys
    traceback.print_exc(file=sys.stdout)
