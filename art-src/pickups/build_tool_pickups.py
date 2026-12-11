"""Builds the three tool pickup props (#860): tool_grapple / tool_volley / tool_satchel.

Run from the repo root:
    blender -b --factory-startup --python-exit-code 1 --python art-src/pickups/build_tool_pickups.py
Writes game/art/pickups/tool_*.glb and art-src/pickups/tool_pickups.blend.

Z up, origin at the centre of the bounding box (the pickup spins and bobs about it), front +Y.
One material, one surface: colour = palette swatch UV, swatch i at u=(i+0.5)/8. The palette
itself lives in game/pickups/tool_pickup.gd (PALETTE), in the same order as the names below.
"""
import math
import os

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "game", "art", "pickups")
WOOD, WOOD_DK, STEEL_DK, STEEL, RUST, INK, BONE, TEAL = range(8)


class Prop:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def face(self, verts, sw):
        f = self.bm.faces.new(verts)
        for loop in f.loops:
            loop[self.uv].uv = ((sw + 0.5) / 8.0, 0.5)

    def loft(self, rings, sw, closed=False, sw_caps=None):
        vr = [[self.bm.verts.new(p) for p in r] for r in rings]
        n = len(vr[0])
        pairs = list(zip(vr, vr[1:])) + ([(vr[-1], vr[0])] if closed else [])
        for a, b in pairs:
            for i in range(n):
                self.face([a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]], sw)
        if not closed:
            sc = sw if sw_caps is None else sw_caps
            self.face(list(reversed(vr[0])), sc)
            self.face(vr[-1], sc)

    def box(self, c, s, sw, rot=None):
        m = rot or Matrix.Identity(3)
        h = [d / 2 for d in s]
        self.loft([[Vector(c) + m @ Vector((x * h[0], y * h[1], z * h[2]))
                    for x, y in ((-1, -1), (1, -1), (1, 1), (-1, 1))] for z in (-1, 1)], sw)

    def tube(self, pts, radii, sides, sw, closed=False, sw_caps=None):
        pts = [Vector(q) for q in pts]
        n = len(pts)
        rings, side = [], None
        for i, q in enumerate(pts):
            a = pts[(i + 1) % n] if closed else pts[min(i + 1, n - 1)]
            b = pts[(i - 1) % n] if closed else pts[max(i - 1, 0)]
            d = (a - b).normalized()
            if side is None:
                side = d.orthogonal().normalized()
            side = (side - d * side.dot(d)).normalized()  # carried along the path: no twist
            up = d.cross(side)
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            rings.append([q + (side * math.cos(math.tau * (k + 0.5) / sides) +
                               up * math.sin(math.tau * (k + 0.5) / sides)) * r for k in range(sides)])
        self.loft(rings, sw, closed=closed, sw_caps=sw_caps)

    def finish(self, mat):
        bm = self.bm
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        lo = Vector([min(v.co[i] for v in bm.verts) for i in range(3)])
        hi = Vector([max(v.co[i] for v in bm.verts) for i in range(3)])
        bmesh.ops.translate(bm, verts=bm.verts[:], vec=-(lo + hi) / 2)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        me.materials.append(mat)
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def ring(c, r, n, axis):
    out = []
    for i in range(n):
        a, b = r * math.cos(math.tau * i / n), r * math.sin(math.tau * i / n)
        off = (0, a, b) if axis == "X" else (a, 0, b)
        out.append(Vector(c) + Vector(off))
    return out


def crate(p, w, d, h, z0):
    """Open-topped plank crate with iron corner posts, floor at z0."""
    t = 0.04
    planks = (WOOD, WOOD_DK, WOOD)
    for sy in (-1, 1):
        for k, sw in enumerate(planks):
            p.box((0, sy * (d - t) / 2, z0 + h / 3 * (k + 0.5)), (w, t, h / 3 - 0.008), sw)
    for sx in (-1, 1):
        for k, sw in enumerate(planks):
            p.box((sx * (w - t) / 2, 0, z0 + h / 3 * (k + 0.5)), (t, d - 2 * t, h / 3 - 0.008), sw)
        for sy in (-1, 1):
            p.box((sx * (w / 2 - 0.015), sy * (d / 2 - 0.015), z0 + h / 2), (0.07, 0.07, h + 0.03), STEEL_DK)
    p.box((0, 0, z0 + 0.025), (w - 0.06, d - 0.06, 0.05), WOOD_DK)


def grapple(mat):
    p = Prop("tool_grapple")
    crate(p, 0.96, 0.52, 0.22, 0.0)
    # Lid thrown open behind the case, bone chevron inside.
    lean = Matrix.Rotation(math.radians(18), 3, "X")
    base = Vector((0, -0.27, 0.22))
    p.box(base + lean @ Vector((0, 0, 0.12)), (0.9, 0.045, 0.24), TEAL, rot=lean)
    for sx in (-1, 1):
        rot = lean @ Matrix.Rotation(sx * math.radians(35), 3, "Y")
        p.box(base + lean @ Vector((sx * 0.09, 0.027, 0.12)), (0.23, 0.015, 0.045), BONE, rot=rot)
    # Winch: two round cheeks, a fat cable drum between them and a crank.
    wx, wz = -0.23, 0.37
    for x in (wx - 0.17, wx + 0.17):
        p.box((x, 0, 0.26), (0.045, 0.24, 0.2), STEEL_DK)
        p.tube([(x - 0.025, 0, wz), (x + 0.025, 0, wz)], 0.155, 10, STEEL_DK)
    p.tube([(wx - 0.15, 0, wz), (wx + 0.15, 0, wz)], 0.095, 10, STEEL)
    for i in range(5):
        p.tube(ring((wx - 0.12 + 0.06 * i, 0, wz), 0.11, 12, "X"), 0.027, 5, INK, closed=True)
    p.tube([(wx - 0.19, 0, wz), (wx - 0.25, 0, wz), (wx - 0.25, 0.1, wz + 0.09), (wx - 0.32, 0.1, wz + 0.09)],
           0.026, 6, RUST)
    # The hook: eye on top, heavy shank, three curled prongs.
    hx = 0.25
    p.tube(ring((hx, 0, 0.95), 0.065, 12, "Y"), 0.025, 6, STEEL, closed=True)
    p.tube([(hx, 0, 0.89), (hx, 0, 0.2)], 0.047, 8, STEEL)
    p.tube([(hx, 0, 0.5), (hx, 0, 0.38)], 0.078, 8, RUST)
    for i in range(3):  # one prong forward, two spread back: all three show from the front
        a = math.tau * i / 3 + math.radians(90)
        out = Vector((math.cos(a), math.sin(a), 0))
        pts = [Vector((hx, 0, z)) + out * r for r, z in
               ((0.02, 0.43), (0.12, 0.40), (0.21, 0.46), (0.25, 0.57), (0.235, 0.71))]
        p.tube(pts, [0.044, 0.044, 0.04, 0.033, 0.006], 6, STEEL)
    # Cable from the drum up to the eye.
    p.tube([(wx, 0, wz + 0.11), (-0.12, 0, 0.72), (0.04, 0, 0.96), (hx - 0.06, 0, 0.96)], 0.022, 6, INK)
    return p.finish(mat)


def volley(mat):
    p = Prop("tool_volley")
    # Rack: spine, two A-frames with cradles, and a tray of shells.
    p.box((0, 0, 0.04), (0.86, 0.12, 0.05), WOOD_DK)
    for x, top in ((-0.3, 0.31), (0.26, 0.45)):
        p.box((x, 0, 0.035), (0.1, 0.5, 0.07), WOOD_DK)
        for sy in (-1, 1):
            p.tube([(x, sy * 0.21, 0.05), (x, sy * 0.07, top)], 0.038, 4, WOOD)
            p.tube([(x, sy * 0.11, top - 0.02), (x, sy * 0.17, top + 0.14)], 0.03, 4, WOOD)
        p.box((x, 0, top - 0.01), (0.09, 0.22, 0.055), STEEL_DK)
    p.box((-0.01, 0.18, 0.06), (0.48, 0.12, 0.05), WOOD)
    for i in range(4):
        x = -0.16 + 0.1 * i
        p.tube([(x, 0.18, 0.08), (x, 0.18, 0.12)], 0.041, 8, STEEL)
        p.tube([(x, 0.18, 0.12), (x, 0.18, 0.21)], 0.036, 8, RUST)
    # The gun, muzzle up and to +X, resting in the cradles.
    rot = Matrix.Rotation(-math.atan2(0.14, 0.56), 3, "Y")
    org = Vector((-0.3, 0, 0.43))

    def at(x, y, z):
        return org + rot @ Vector((x, y, z))

    p.box(at(0.1, 0, 0.01), (0.3, 0.15, 0.17), STEEL_DK, rot=rot)  # receiver
    p.box(at(0.1, 0, 0.11), (0.22, 0.07, 0.04), RUST, rot=rot)
    stock = [[at(x, y * 0.045, z) for y, z in ((-1, lo), (1, lo), (1, hi), (-1, hi))]
             for x, lo, hi in ((-0.31, -0.17, 0.03), (-0.18, -0.09, 0.06), (-0.04, -0.05, 0.07))]
    p.loft(stock, WOOD)
    p.box(at(-0.318, 0, -0.07), (0.03, 0.11, 0.22), INK, rot=rot)  # butt plate
    p.box(at(0.04, 0, -0.13), (0.06, 0.07, 0.14), INK, rot=rot @ Matrix.Rotation(math.radians(18), 3, "Y"))
    for y, z in ((-0.064, -0.028), (0.064, -0.028), (0.0, 0.083)):  # three fat barrels
        p.tube([at(0.22, y, z), at(0.74, y, z)], 0.055, 10, STEEL)
        p.tube([at(0.73, y, z), at(0.81, y, z)], 0.067, 10, STEEL_DK, sw_caps=INK)
    for x in (0.33, 0.6):
        p.tube([at(x, v.y, v.z + 0.01) for v in ring((0, 0, 0), 0.125, 12, "X")], 0.027, 4, RUST, closed=True)
    return p.finish(mat)


def satchel(mat):
    p = Prop("tool_satchel")
    crate(p, 0.84, 0.58, 0.36, 0.0)
    for sy in (-1, 1):  # stencilled diamond on both long faces
        rot = Matrix.Rotation(math.radians(45), 3, "Y")
        p.box((0, sy * 0.295, 0.18), (0.17, 0.014, 0.17), BONE, rot=rot)
        p.box((0, sy * 0.304, 0.18), (0.07, 0.014, 0.07), INK, rot=rot)
    # Two canvas satchels bulging out of the top, strapped and buckled.
    outline = ((-1, -0.6), (-0.6, -1), (0.6, -1), (1, -0.6), (1, 0.6), (0.6, 1), (-0.6, 1), (-1, 0.6))
    for sx in (-1, 1):
        x = sx * 0.2
        tilt = Matrix.Rotation(sx * math.radians(9), 3, "Y")
        rings = []
        for z, w, d in ((0.2, 0.3, 0.4), (0.4, 0.34, 0.44), (0.52, 0.3, 0.36), (0.57, 0.2, 0.24)):
            rings.append([Vector((x, 0, 0.4)) + tilt @ Vector((u * w / 2, v * d / 2, z - 0.4)) for u, v in outline])
        p.loft(rings, TEAL)
        for dx in (-0.07, 0.07):
            p.tube([(x + dx, -0.23, 0.38), (x + dx, -0.18, 0.55), (x + dx, 0, 0.595), (x + dx, 0.18, 0.55),
                    (x + dx, 0.23, 0.38)], 0.022, 4, INK)
            for sy in (-1, 1):
                p.box((x + dx, sy * 0.245, 0.43), (0.06, 0.025, 0.05), STEEL)
    # A bundle of charges standing between them with a looped fuse: the "explosive" read.
    for dx, dy in ((-0.052, -0.052), (0.052, -0.052), (-0.052, 0.052), (0.052, 0.052)):
        p.tube([(dx, dy, 0.3), (dx, dy, 0.76)], 0.055, 8, RUST, sw_caps=BONE)
    for z in (0.62, 0.72):
        p.box((0, 0, z), (0.24, 0.24, 0.04), BONE)
    p.tube([(0.05, 0.05, 0.75), (0.07, 0.05, 0.86), (0.17, 0.03, 0.92), (0.27, 0, 0.87), (0.24, -0.02, 0.79),
            (0.17, -0.02, 0.83), (0.2, -0.02, 0.91), (0.3, -0.02, 0.95)], 0.022, 6, INK)
    p.box((0.31, -0.02, 0.955), (0.065, 0.065, 0.065), BONE, rot=Matrix.Rotation(0.8, 3, "Y"))
    return p.finish(mat)


bpy.ops.wm.read_factory_settings(use_empty=True)
os.makedirs(OUT, exist_ok=True)
material = bpy.data.materials.new("tool_palette")
for index, build in enumerate((grapple, volley, satchel)):
    ob = build(material)
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, ob.name + ".glb"), export_format="GLB",
                              use_selection=True, export_yup=True)
    print("BUILT", ob.name, len(ob.data.polygons), "tris", [round(d, 3) for d in ob.dimensions])
    ob.location.x = (index - 1) * 1.4  # spread out in the saved file only
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "art-src", "pickups", "tool_pickups.blend"))
