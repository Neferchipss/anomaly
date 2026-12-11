"""Level 1 walks kit (#343): Sunlit Ridge and Siphon Culvert pieces. Saves walks_kit.blend, one .glb per piece.

Run:  blender -b --python art-src/env/level1/build_walks_kit.py
Scale 1 unit = 1 m, origin at the base. Blender +Y = Godot -Z. Material names are the Zone 1 set that
game/art/env/level1/dry_cistern_prop.gd restyles, so the Dry Cistern kit (#335) and this one match.
Primitives are built with bmesh and no bevels to stay under the modular-piece budget (< 1k tris).
"""
import math
import os
import random

import bpy
import bmesh
from mathutils import Matrix, Vector, Euler

import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from trim_uv import assign_metric_uv  # noqa: E402

ROOT = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.abspath(os.path.join(ROOT, "..", "..", "..", "game", "art", "env", "level1"))

PALETTE = {
    "concrete_bleached": "cdbba2",
    "concrete_stained": "76726a",
    "waterline_crust": "e8dcc4",
    "rust_dull": "85583c",
    "iron_dark": "3a3638",
    "rubble_tan": "b2956d",
    "wood_dead": "8f7e68",
    "sand_drift": "cdb88f",
}

bpy.ops.wm.read_factory_settings(use_empty=True)


def lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


MATS = {}
for name, hexv in PALETTE.items():
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = tuple(lin(int(hexv[i:i + 2], 16) / 255) for i in (0, 2, 4)) + (1,)
    bsdf.inputs["Roughness"].default_value = 0.92
    MATS[name] = m
SLOTS = list(PALETTE)


class Piece:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()

    def _paint(self, verts, mat):
        for f in {f for v in verts for f in v.link_faces}:
            f.material_index = SLOTS.index(mat)

    def box(self, size, loc, mat, rot=(0, 0, 0)):
        m = Matrix.LocRotScale(Vector(loc), Euler(rot), Vector(size))
        self._paint(bmesh.ops.create_cube(self.bm, size=1, matrix=m)["verts"], mat)

    def limb(self, p0, p1, r0, r1, mat, verts=5):
        p0, p1 = Vector(p0), Vector(p1)
        d = p1 - p0
        m = Matrix.Translation((p0 + p1) / 2) @ Vector((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
        self._paint(bmesh.ops.create_cone(self.bm, cap_ends=True, segments=verts, radius1=r0, radius2=r1,
                                          depth=d.length, matrix=m)["verts"], mat)

    def rock(self, loc, size, mat, seed, sub=1):
        rnd = random.Random(seed)
        vs = bmesh.ops.create_icosphere(self.bm, subdivisions=sub, radius=0.5)["verts"]
        turn = Euler((rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), rnd.uniform(0, 6.28))).to_matrix()
        for v in vs:
            co = turn @ (v.co * (1.0 + rnd.uniform(-0.2, 0.2)))
            v.co = Vector((co.x * size[0], co.y * size[1], co.z * size[2])) + Vector(loc)
        self._paint(vs, mat)

    def slab(self, size, loc, mat, seed, jitter=0.18):
        """A box with its corners pushed around: broken concrete, rock strata."""
        rnd = random.Random(seed)
        vs = bmesh.ops.create_cube(self.bm, size=1)["verts"]
        for v in vs:
            v.co = Vector((v.co.x * size[0], v.co.y * size[1], v.co.z * size[2]))
            v.co += Vector((rnd.uniform(-jitter, jitter) for _ in range(3))) + Vector(loc)
        self._paint(vs, mat)

    def export(self, x):
        me = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(me)
        self.bm.free()
        for n in SLOTS:
            me.materials.append(MATS[n])
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.material_slot_remove_unused()
        assign_metric_uv(ob)                # #964: UVs in metres, the game picks the trim band
        tris = sum(len(p.vertices) - 2 for p in me.polygons)
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, self.name + ".glb"), export_format="GLB",
                                  use_selection=True, export_yup=True, export_materials="EXPORT")
        ob.location.x = x
        print("TRIS", self.name, tris)


# ---------------------------------------------------------------- culvert
def culvert_segment(name, seed, broken):
    """4 m of box-culvert lining: wall faces at x = +/-3.2, ceiling underside z = 4.6. Floor left open."""
    p = Piece(name)
    rnd = random.Random(seed)
    for s in (-1, 1):
        face = 3.2 * s
        inward = -s
        # stained below the waterline, bleached above, crust ridge between
        p.box((0.05, 3.96, 2.6), (face + inward * 0.025, 0, 1.3), "concrete_stained")
        p.box((0.04, 3.96, 1.2), (face + inward * 0.02, 0, 3.2), "concrete_bleached")
        p.box((0.09, 3.96, 0.09), (face + inward * 0.045, 0, 2.62), "waterline_crust")
        p.box((0.07, 3.96, 0.05), (face + inward * 0.035, 0, 1.55), "wood_dead")   # older, lower tide mark
        # drip streaks running down from the haunch
        for _ in range(3):
            h = rnd.uniform(0.4, 1.3)
            p.box((0.03, rnd.uniform(0.07, 0.22), h), (face + inward * 0.05, rnd.uniform(-1.7, 1.7), 3.8 - h / 2),
                  "wood_dead")
        # 45 degree haunch: the shape that says "box culvert"
        p.box((0.16, 3.96, 1.15), (face + inward * 0.4, 0, 4.2), "concrete_bleached", rot=(0, inward * math.radians(45), 0))
        # silt banked against the wall foot
        for i in range(4):
            w = rnd.uniform(0.7, 1.3) * (1.5 if broken and s > 0 else 1.0)
            p.rock((face + inward * 0.12, -1.5 + i, 0.0), (w, 1.5, rnd.uniform(0.22, 0.42)), "sand_drift", seed * 7 + i + s)
        # joint rib at one end of the segment
        p.box((0.22, 0.28, 3.85), (face + inward * 0.11, -1.86, 1.92), "concrete_bleached")
        p.box((0.06, 0.06, 3.8), (face + inward * 0.03, -1.66, 1.9), "iron_dark")
    p.box((4.9, 0.28, 0.2), (0, -1.86, 4.5), "concrete_bleached")
    p.box((4.7, 0.06, 0.05), (0, -1.66, 4.575), "iron_dark")
    if broken:
        pts = [(3.14, 0.4, 3.7), (3.14, 0.1, 3.0), (3.14, 0.5, 2.3), (3.14, 0.2, 1.4)]
        for a, b in zip(pts, pts[1:]):
            p.limb(a, b, 0.03, 0.03, "iron_dark", 4)
        for i in range(5):                                   # spalled chunks at the wall foot
            s = rnd.uniform(0.18, 0.42)
            p.slab((s, s, s * 0.6), (2.75 + rnd.uniform(-0.2, 0.2), rnd.uniform(-1.2, 1.2), s * 0.25),
                   "concrete_bleached", seed + i, 0.05)
        for i in range(4):                                   # rebar hanging from the ceiling
            x, y = rnd.uniform(-2.4, 2.4), rnd.uniform(-1.4, 1.4)
            p.limb((x, y, 4.6), (x + rnd.uniform(-0.3, 0.3), y, 4.6 - rnd.uniform(0.25, 0.6)), 0.018, 0.018, "rust_dull", 4)
    return p


def silt_patch(name, seed):
    """Cracked dried mud: flat plates, ankle height."""
    p = Piece(name)
    rnd = random.Random(seed)
    p.rock((0, 0, -0.02), (3.4, 2.8, 0.1), "sand_drift", seed)
    for i in range(11):
        a_, r = i * 2.4, 0.28 * math.sqrt(i)
        p.limb((math.cos(a_) * r * 1.3, math.sin(a_) * r, 0.01), (math.cos(a_) * r * 1.3, math.sin(a_) * r, 0.04),
               rnd.uniform(0.2, 0.34), 0.16, "rubble_tan", rnd.choice([5, 6, 7]))
    return p


def shaft_panel(name, seed):
    """4 m x 9 m stained wall skin for the skylight chamber. Faces +Y, back at y = 0."""
    p = Piece(name)
    rnd = random.Random(seed)
    p.box((3.96, 0.05, 3.2), (0, 0.025, 1.6), "concrete_stained")
    p.box((3.96, 0.04, 5.8), (0, 0.02, 6.1), "concrete_bleached")
    p.box((3.96, 0.1, 0.12), (0, 0.05, 3.22), "waterline_crust")
    for z in (6.2, 9.0):
        p.box((3.96, 0.07, 0.07), (0, 0.035, z), "iron_dark")
    p.box((0.3, 0.16, 9.0), (-1.84, 0.08, 4.5), "concrete_bleached")
    for _ in range(6):
        h = rnd.uniform(0.8, 3.2)
        p.box((rnd.uniform(0.08, 0.3), 0.03, h), (rnd.uniform(-1.6, 1.8), 0.05, 9.0 - h / 2), "wood_dead")
    for x in (-0.9, 0.9):
        for z in (1.8, 4.8, 7.6):
            p.limb((x, 0.0, z), (x, 0.1, z), 0.1, 0.1, "iron_dark", 8)
    return p


def road_deck(name, seed):
    """Broken road slab edge with rebar: what the siphon runs under. 6 m along X, breaks toward +Y."""
    p = Piece(name)
    rnd = random.Random(seed)
    for i in range(6):
        reach = rnd.uniform(1.0, 2.4)
        x = -2.5 + i
        p.slab((1.02, reach, 0.35), (x, reach / 2, 0.175), "concrete_stained", seed + i, 0.06)
        p.slab((1.02, reach - 0.15, 0.12), (x, (reach - 0.15) / 2, 0.41), "iron_dark", seed + i + 20, 0.04)
        for k in range(2):
            rx = x - 0.25 + k * 0.5
            p.limb((rx, reach - 0.1, 0.15), (rx + rnd.uniform(-0.2, 0.2), reach + rnd.uniform(0.3, 0.9),
                                             0.15 - rnd.uniform(0.2, 0.8)), 0.025, 0.025, "rust_dull", 4)
    for x in (-2.0, 0.0):
        p.box((1.0, 0.14, 0.02), (x, 0.4, 0.48), "waterline_crust")           # faded lane paint
    return p


def light_grate(name):
    """Ceiling drain grate leaking daylight: warm-white wayfinding. Hangs below z = 0."""
    p = Piece(name)
    p.box((1.5, 0.8, 0.02), (0, 0, -0.012), "waterline_crust")
    for i in range(7):
        p.box((0.07, 0.86, 0.06), (-0.66 + i * 0.22, 0, -0.05), "iron_dark")
    for y in (-0.45, 0.45):
        p.box((1.64, 0.12, 0.1), (0, y, -0.05), "iron_dark")
    return p


# ---------------------------------------------------------------- ridge
def cliff_face(name, seed):
    """8 m x 10 m rock skin, relief toward +Y, back at y = 0: one faceted surface with stepped strata.
    The edge columns use the shared row profile, so neighbouring tiles of either variant meet."""
    p = Piece(name)
    rnd = random.Random(seed)
    # (height, depth, material of the face below this row)
    rows = [(0.0, 0.75, None), (1.5, 0.5, "rubble_tan"), (1.75, 0.22, "wood_dead"), (3.9, 0.42, "rubble_tan"),
            (4.2, 0.62, "wood_dead"), (5.1, 0.5, "concrete_bleached"), (5.35, 0.18, "wood_dead"),
            (7.4, 0.36, "rubble_tan"), (8.4, 0.55, "rubble_tan"), (8.65, 0.3, "wood_dead"), (10.0, 0.2, "rubble_tan")]
    cols = 7
    grid = []
    for r, (z, depth, _) in enumerate(rows):
        line = []
        for c in range(cols):
            edge = c in (0, cols - 1)
            x = -4.0 + 8.0 * c / (cols - 1) + (0 if edge else rnd.uniform(-0.5, 0.5))
            dz = 0 if edge or r in (0, len(rows) - 1) else rnd.uniform(-0.22, 0.22)
            dy = 0 if edge else rnd.uniform(-0.16, 0.3)
            line.append(p.bm.verts.new((x, max(0.08, depth + dy), z + dz)))
        grid.append(line)
    for r in range(1, len(rows)):
        for c in range(cols - 1):
            q = (grid[r - 1][c], grid[r - 1][c + 1], grid[r][c + 1], grid[r][c])
            tris = ((q[0], q[1], q[2]), (q[0], q[2], q[3])) if (r + c) % 2 else ((q[0], q[1], q[3]), (q[1], q[2], q[3]))
            for t in tris:
                p.bm.faces.new(t[::-1]).material_index = SLOTS.index(rows[r][2])
    for i in range(3):                                        # a few leaning buttresses break the bands
        h = rnd.uniform(2.5, 4.5)
        p.rock((rnd.uniform(-3.0, 3.0), 0.25, h * 0.35), (rnd.uniform(1.0, 1.8), 0.8, h), "rubble_tan", seed * 13 + i)
    for i in range(7):                                        # talus at the foot
        sz = rnd.uniform(0.35, 0.95)
        p.rock((rnd.uniform(-3.6, 3.6), rnd.uniform(0.6, 0.85), sz * 0.2), (sz, sz * 0.8, sz * 0.7), "rubble_tan", seed + i)
    p.rock((0, 0.55, 0), (8.2, 1.2, 0.4), "sand_drift", seed)
    return p


def boulders(name, seed, big):
    p = Piece(name)
    rnd = random.Random(seed)
    p.rock((0, 0, big * 0.32), (big, big * 0.85, big * 0.85), "rubble_tan", seed, 2)
    for i in range(5):
        s = rnd.uniform(0.25, 0.6) * big
        p.rock((rnd.uniform(-big, big), rnd.uniform(-big * 0.6, big * 0.6), s * 0.22), (s, s, s * 0.7),
               rnd.choice(["rubble_tan", "wood_dead", "concrete_bleached"]), seed + i + 1)
    p.rock((0, 0, 0), (big * 2.4, big * 1.8, 0.2), "sand_drift", seed)
    return p


def dead_brush(name, seed, stems, height):
    p = Piece(name)
    rnd = random.Random(seed)
    for _ in range(stems):
        a = rnd.uniform(0, 6.28)
        lean = rnd.uniform(0.2, 0.75) * height
        mid = Vector((math.cos(a) * lean * 0.5, math.sin(a) * lean * 0.5, height * rnd.uniform(0.35, 0.65)))
        tip = mid + Vector((math.cos(a) * lean * 0.5 + rnd.uniform(-0.2, 0.2), math.sin(a) * lean * 0.5,
                            height * rnd.uniform(0.15, 0.45)))
        p.limb((0, 0, 0), mid, 0.028, 0.018, "wood_dead", 4)
        p.limb(mid, tip, 0.018, 0.006, "wood_dead", 3)
        p.limb(mid, mid + Vector((rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), rnd.uniform(0.1, 0.35))),
               0.012, 0.004, "wood_dead", 3)
    p.rock((0, 0, 0), (0.8, 0.8, 0.14), "sand_drift", seed)
    return p


def fence_run(name, seed):
    """6 m of broken post-and-wire fence along Y."""
    p = Piece(name)
    rnd = random.Random(seed)
    tops = []
    for i in range(4):
        y = -3.0 + i * 2.0
        h = rnd.uniform(1.0, 1.45)
        lean = Vector((rnd.uniform(-0.22, 0.22), rnd.uniform(-0.18, 0.18), 0))
        top = Vector((0, y, h)) + lean
        p.limb((0, y, -0.1), top, 0.085, 0.065, "wood_dead", 6)
        p.limb(top, top + Vector((0, 0, 0.07)), 0.068, 0.04, "waterline_crust", 6)   # bleached cap leads the eye
        p.rock((0, y, 0), (0.7, 1.0, 0.18), "sand_drift", seed + i)
        tops.append(top)
    for k, (a, b) in enumerate(zip(tops, tops[1:])):
        for drop in (0.14, 0.5):
            m = (a + b) / 2 - Vector((0, 0, drop + rnd.uniform(0.05, 0.25)))
            za = a - Vector((0, 0, drop))
            p.limb(za, m, 0.012, 0.012, "rust_dull", 3)
            if not (k == 1 and drop > 0.3):                        # one snapped strand
                p.limb(m, b - Vector((0, 0, drop)), 0.012, 0.012, "rust_dull", 3)
    return p


def dead_field(name, seed):
    """12 m x 12 m of dry furrows (along Y) with stubble. Seen from above and far."""
    p = Piece(name)
    rnd = random.Random(seed)
    p.box((12.0, 12.0, 0.1), (0, 0, -0.05), "rubble_tan")
    for i in range(8):
        x = -5.25 + i * 1.5
        p.box((0.6, 12.0, 0.22), (x, 0, 0.0), "wood_dead", rot=(0, 0, 0))
        p.box((0.28, 12.0, 0.1), (x, 0, 0.14), "sand_drift")
        for _ in range(5):
            y = rnd.uniform(-5.8, 5.8)
            for _ in range(2):
                p.limb((x, y, 0.1), (x + rnd.uniform(-0.25, 0.25), y + rnd.uniform(-0.25, 0.25), rnd.uniform(0.45, 0.8)),
                       0.035, 0.008, "waterline_crust", 3)
    return p


def wheel(p, loc, r=0.46, axis=(1, 0, 0), flat=False):
    c = Vector(loc)
    a = Vector((0, 0, 1) if flat else axis).normalized()
    p.limb(c - a * 0.17, c + a * 0.17, r, r, "iron_dark", 10)
    p.limb(c - a * 0.19, c + a * 0.19, r * 0.45, r * 0.45, "rust_dull", 8)


def wreck_pickup(name):
    """Stripped farm pickup, nose toward +Y, sunk and listing."""
    p = Piece(name)
    p.box((2.0, 4.6, 0.35), (0, 0, 0.55), "iron_dark")                              # frame
    p.box((2.05, 1.3, 0.7), (0, 1.75, 0.95), "rust_dull")                           # hood
    p.box((1.6, 0.1, 0.45), (0, 2.42, 0.9), "iron_dark")                            # grille
    p.box((2.1, 1.5, 0.6), (0, 0.35, 1.0), "concrete_bleached")                     # cab lower
    for x in (-0.98, 0.98):
        for y, tilt in ((-0.32, -0.08), (1.0, 0.3)):
            p.box((0.1, 0.12, 0.9), (x, y, 1.72), "concrete_bleached", rot=(tilt, 0, 0))
    p.box((2.1, 1.35, 0.14), (0, 0.28, 2.16), "concrete_bleached")                  # roof
    for x in (-0.98, 0.98):
        p.box((0.12, 1.8, 0.55), (x, -1.35, 1.0), "rust_dull")                      # bed sides
    p.box((2.0, 0.1, 0.5), (0.1, -2.45, 0.72), "rust_dull", rot=(0.5, 0, 0.04))     # dropped tailgate
    wheel(p, (-1.08, 1.6, 0.42))
    wheel(p, (1.08, 1.6, 0.34))
    wheel(p, (-1.08, -1.55, 0.42))
    wheel(p, (1.9, -2.2, 0.16), flat=True)
    p.rock((0.2, -0.2, 0.0), (3.8, 5.8, 0.55), "sand_drift", 21)
    return p


def wreck_hauler(name):
    """Rolled water hauler: tank on a broken chassis, the farm's last load."""
    p = Piece(name)
    p.box((1.6, 5.6, 0.3), (0.2, 0, 0.5), "iron_dark", rot=(0, -0.22, 0))
    p.limb((0, -2.4, 1.35), (0, 1.0, 1.35), 1.0, 1.0, "concrete_bleached", 12)
    for y in (-2.0, -0.7, 0.6):
        p.limb((0, y - 0.08, 1.35), (0, y + 0.08, 1.35), 1.05, 1.05, "rust_dull", 12)
    p.box((2.1, 1.6, 1.5), (0.1, 2.25, 1.3), "rust_dull", rot=(0.05, -0.18, 0.04))
    p.box((1.8, 0.08, 0.55), (0.22, 3.07, 1.65), "iron_dark", rot=(0.05, -0.18, 0.04))
    for y in (-2.0, -0.9, 2.3):
        wheel(p, (-0.95, y, 0.5), 0.55)
    wheel(p, (1.7, 0.4, 0.2), 0.55, flat=True)
    p.rock((0, 0, 0.0), (3.6, 6.8, 0.6), "sand_drift", 33)
    return p


def build():
    pieces = [
        culvert_segment("culvert_segment_a", 4, False),
        culvert_segment("culvert_segment_b", 12, True),
        silt_patch("silt_patch", 6),
        shaft_panel("shaft_panel", 2),
        road_deck("road_deck_broken", 5),
        light_grate("light_grate"),
        cliff_face("cliff_face_a", 7),
        cliff_face("cliff_face_b", 19),
        boulders("ridge_boulders_a", 3, 1.2),
        boulders("ridge_boulders_b", 14, 0.7),
        dead_brush("dead_brush_a", 2, 14, 1.1),
        dead_brush("dead_brush_b", 8, 10, 0.7),
        fence_run("fence_posts_run", 9),
        dead_field("dead_field_tile", 11),
        wreck_pickup("wreck_pickup"),
        wreck_hauler("wreck_hauler"),
    ]
    for i, p in enumerate(pieces):
        p.export(i * 14.0)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "walks_kit.blend"))


build()
