"""Boss siphon cable kit (#562): rigid cable segment, end clamp, ring-girder anchor (weakpoint) and its broken version.

Run:  blender -b --python art-src/enemies/boss/build_siphon_cable.py
Saves siphon_cable.blend and exports game/art/enemies/boss/siphon_cable.glb with four top-level objects:
  siphon_segment       1.5 m rigid segment, origin at its TOP centre, runs down -Y (stack by 1.5 m, yaw freely)
  siphon_end_clamp     sleeve that closes the bottom of the chain, origin at its top centre, hangs down
  siphon_anchor        ring-girder fixing, origin at the cable attach point (bottom of the socket); girder above (+Y)
  siphon_anchor_broken the same fixing after the cut: torn socket, frayed stubs, dead lens
Each object sits at its own x offset in the file (-6, -3, 0, 5 m); pick them by name and zero the position.
Helpers take GODOT coordinates (x right, y up, z towards the viewer); 1 unit = 1 m.
Profile and material match the Level 1-4 siphon cables: a bundle of four round black strands (cp_cable 1d1819,
L1 mat_cable_black) held by dull steel/iron clamps (L1 mat_cable_clamp 4a474d), ~2.2x their size so it reads at 18 m.
The anchor's lens band is the ONLY amber (#ffb21f) in the kit.
"""
import math
import os
import sys
import traceback

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(ROOT, "..", "..", ".."))
OUT = os.path.join(REPO, "game", "art", "enemies", "boss")
os.makedirs(OUT, exist_ok=True)

SEG_LEN = 1.5
PALETTE = {
    "siphon_cable": "1d1819",      # the black cable of Levels 1-4
    "siphon_clamp": "4a474d",      # L1 mat_cable_clamp
    "siphon_iron": "35302f",
    "siphon_steel": "6d6c6c",
    "siphon_girder": "3c2e2a",     # sooty ring girder
    "siphon_scorch": "141012",     # burnt metal of the broken anchor
    "siphon_weakpoint": "ffb21f",  # amber: the only amber, the anchor's lens band
}

bpy.ops.wm.read_factory_settings(use_empty=True)


def lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


MATS = {}
for _name, _hex in PALETTE.items():
    _m = bpy.data.materials.new(_name)
    _m.use_nodes = True
    _b = _m.node_tree.nodes["Principled BSDF"]
    _rgb = tuple(lin(int(_hex[i:i + 2], 16) / 255) for i in (0, 2, 4))
    _b.inputs["Base Color"].default_value = _rgb + (1,)
    _b.inputs["Roughness"].default_value = 0.92
    if _name == "siphon_weakpoint":
        _b.inputs["Emission Color"].default_value = _rgb + (1,)
        _b.inputs["Emission Strength"].default_value = 1.0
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


def box(size, loc, mat, rot=(0, 0, 0)):
    r = (Matrix.Rotation(rot[1], 3, "Y") @ Matrix.Rotation(rot[0], 3, "X") @ Matrix.Rotation(rot[2], 3, "Z"))
    c = Vector(loc)
    verts = [c + r @ Vector((sx * size[0] / 2, sy * size[1] / 2, sz * size[2] / 2))
             for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    return mesh(verts, FACES, mat)


def tube(p0, p1, r0, mat, r1=None, sides=6):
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


# the four strands of the bundle: (x, z, radius); the L2 cable span's arrangement scaled ~2.2x
STRANDS = ((0.0, 0.0, 0.12), (0.29, 0.11, 0.10), (-0.26, -0.09, 0.11), (0.04, -0.26, 0.09))


def collar(y, h=0.26):
    """Clamp band round the bundle: block, iron lips and steel bolt pads."""
    box((0.92, h, 0.74), (0.0, y, 0.0), "siphon_clamp")
    box((0.98, 0.05, 0.8), (0.0, y + h / 2, 0.0), "siphon_iron")
    box((0.98, 0.05, 0.8), (0.0, y - h / 2, 0.0), "siphon_iron")
    for sx in (-1, 1):
        box((0.1, h * 0.8, 0.22), (sx * 0.5, y, 0.0), "siphon_steel")


# ------------------------------------------------------------ segment: 1.5 m, origin top centre, runs down
piece("siphon_segment")
for x, z, r in STRANDS:
    tube((x, 0.0, z), (x, -SEG_LEN, z), r, "siphon_cable", sides=6)
collar(-0.13)

# ------------------------------------------------------------ end clamp: sleeve gathering the bundle, lug beneath
piece("siphon_end_clamp")
tube((0, 0.0, 0), (0, -0.5, 0), 0.52, "siphon_clamp", r1=0.34, sides=8)
box((1.0, 0.1, 0.84), (0, 0.0, 0), "siphon_iron")
for sx in (-1, 1):
    box((0.1, 0.3, 0.22), (sx * 0.5, -0.12, 0.0), "siphon_steel")
tube((0, -0.5, 0), (0, -0.62, 0), 0.4, "siphon_iron", sides=8)
tube((0, -0.62, 0), (0, -0.98, 0), 0.07, "siphon_steel", sides=6)        # shackle pin
tube((0, -0.98, 0), (0, -1.1, 0), 0.34, "siphon_iron", sides=8)          # lug block
box((0.18, 0.1, 0.5), (0, -1.1, 0), "siphon_steel")


def girder(y0=1.55):
    """A 4 m run of ring girder above the fixing: I-beam along X, slightly arched in plan (the ring)."""
    pts = [(-2.0, 0.0), (-0.7, 0.07), (0.7, 0.07), (2.0, 0.0)]
    for (x0, z0), (x1, z1) in zip(pts[:-1], pts[1:]):
        ln = math.hypot(x1 - x0, z1 - z0)
        ang = -math.atan2(z1 - z0, x1 - x0)
        cx, cz = (x0 + x1) / 2, (z0 + z1) / 2
        box((ln + 0.02, 0.1, 0.8), (cx, y0 + 0.5, cz), "siphon_girder", (0, ang, 0))  # top flange
        box((ln + 0.02, 0.1, 0.8), (cx, y0 - 0.5, cz), "siphon_girder", (0, ang, 0))  # bottom flange
        box((ln + 0.02, 0.9, 0.12), (cx, y0, cz), "siphon_girder", (0, ang, 0))       # web
    for x in (-1.4, 0.0, 1.4):                                                          # stiffeners
        box((0.1, 0.9, 0.7), (x, y0, 0.05 if abs(x) < 1 else 0.0), "siphon_iron")


# ------------------------------------------------------------ anchor: origin = attach point (bottom of the socket)
piece("siphon_anchor")
girder()
box((1.7, 0.14, 1.3), (0, 0.97, 0.03), "siphon_iron")                         # saddle plate under the girder
for sx in (-1, 1):
    for sz in (-1, 1):
        tube((sx * 0.7, 0.9, sz * 0.5 + 0.03), (sx * 0.7, 1.05, sz * 0.5 + 0.03), 0.07, "siphon_steel", sides=6)
tube((0, 0.9, 0.03), (0, 0.5, 0.03), 0.66, "siphon_girder", r1=0.62, sides=8)    # upper socket
tube((0, 0.5, 0.03), (0, 0.3, 0.03), 0.64, "siphon_iron", sides=8)               # shoulder
tube((0, 0.3, 0.03), (0, 0.06, 0.03), 0.7, "siphon_weakpoint", sides=12)         # the lens band: the only amber
tube((0, 0.06, 0.03), (0, -0.04, 0.03), 0.52, "siphon_clamp", r1=0.42, sides=8)  # throat
for i in range(4):                                                               # bolt heads on the shoulder
    a = math.tau * (i + 0.5) / 4
    box((0.12, 0.12, 0.12), (math.cos(a) * 0.62, 0.52, 0.03 + math.sin(a) * 0.62), "siphon_steel", (0, -a, 0))
for x, z, r in STRANDS:                                                          # the cable enters the throat
    tube((x * 0.8, -0.04, z * 0.8 + 0.03), (x * 0.8, -0.35, z * 0.8 + 0.03), r * 0.95, "siphon_cable", sides=6)

# ------------------------------------------------------------ broken anchor: torn socket, frayed stubs, dead lens
piece("siphon_anchor_broken")
girder()
box((1.7, 0.14, 1.3), (0, 0.97, 0.03), "siphon_iron")
for sx, sz, drop in ((-1, -1, 0.0), (1, -1, 0.0), (-1, 1, 0.22), (1, 1, 0.0)):  # one bolt sheared and hanging
    tube((sx * 0.7, 0.9 - drop, sz * 0.5 + 0.03), (sx * 0.7, 1.05 - drop, sz * 0.5 + 0.03), 0.07, "siphon_steel", sides=6)
tube((0, 0.9, 0.03), (0, 0.62, 0.03), 0.66, "siphon_scorch", r1=0.64, sides=8)   # socket stump
for i in range(8):                                                               # jagged torn rim
    a = math.tau * i / 8
    h = 0.12 + 0.14 * (i % 3) / 2
    tube((math.cos(a) * 0.6, 0.62, 0.03 + math.sin(a) * 0.6), (math.cos(a) * 0.52, 0.62 - h, 0.03 + math.sin(a) * 0.52),
         0.09, "siphon_scorch", r1=0.02, sides=4)
tube((0.12, 0.64, 0.12), (0.46, 0.3, 0.3), 0.09, "siphon_scorch", r1=0.12, sides=6)   # bent shard of the shoulder
box((0.5, 0.05, 0.4), (-0.35, 0.46, -0.22), "siphon_scorch", (0.4, 0.5, 0.2))        # dead lens plate on a tab
for k, (x, z, r) in enumerate(STRANDS):                                          # frayed strands droop from the stump
    sag = 0.3 + 0.12 * k
    a = (x * 0.8, 0.62, z * 0.8 + 0.03)
    b = (x * 0.8 + 0.1 * (k - 1.5), 0.62 - sag, z * 0.8 + 0.03 + 0.06 * (1 - k))
    tube(a, b, r * 0.95, "siphon_cable", sides=6)
    for j in range(3):
        c = (b[0] + 0.06 * (j - 1), b[1] - 0.16 - 0.05 * j, b[2] + 0.04 * ((j + k) % 3 - 1))
        tube(b, c, r * 0.3, "siphon_cable", r1=0.012, sides=4)

# ------------------------------------------------------------ join, place side by side, export
LAYOUT = {"siphon_segment": (-6.0, 0.0), "siphon_end_clamp": (-3.0, 0.0), "siphon_anchor": (0.0, 0.0),
          "siphon_anchor_broken": (5.0, 0.0)}


def main():
    objs_out = []
    for name, objs in PIECES.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
            bpy.context.view_layer.objects.active = o
        bpy.ops.object.join()
        obj = bpy.context.view_layer.objects.active
        obj.name = name
        obj.data.name = name
        x, z = LAYOUT[name]
        obj.location = B((x, 0.0, z))
        bpy.context.view_layer.update()
        obj.data.calc_loop_triangles()
        print("TRIS %s %d" % (name, len(obj.data.loop_triangles)))
        objs_out.append(obj)
    print("TRIS_TOTAL %d" % sum(len(o.data.loop_triangles) for o in objs_out))
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "siphon_cable.glb"), export_format="GLB",
                              use_selection=True, export_apply=True, export_yup=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "siphon_cable.blend"), compress=True)


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    raise
