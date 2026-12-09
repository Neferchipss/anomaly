"""Builds the Brute (centaur gunner): quad-cage parts, 2K texture set, brute.blend and brute.glb.

Made FROM the Jackal Claw's builders (same trick as the Pouncer): `../jackal_claw/build_jackal_claw.py` is loaded
minus its main, with the palette swapped. Run: `node scripts/agent-tools.mjs blender` with .swarm/blender.json
{ "script": "art-src/enemies/brute/build_brute.py" }.  `-- --nobake` (or .swarm/nobake) = fast flat-colour pass.

Blender space: Z up, the Brute faces +Y (Godot -Z), `_l` parts on -X.  Feet on z = 0, shoulder line ~3.05 m.
Source (NEFER 2026-12-09): the team's Brute.fbx is ONE torso armour plate. It is retopologized here (`plate_cage`:
a raycast-conformed quad shell, rim included), placed on the chest, and its normals + AO are baked from the 327k
sculpt onto that cage. Everything else is built from the slide-11 concept (centaur body, gatling arm, shoulder
feed drum, rear fuel tank, mohawk head).  Rigid parts, pivots at the joints, exact names:
  body > torso > head, gatling_arm > gatling_barrel, feed_drum, feed_drum_stump ; body > leg_fl/fr/rl/rr,
  rear_tank, rear_tank_burst.   Only feed_drum and rear_tank are amber (#ffb21f).
"""
import math
import os
import sys
import traceback

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))

with open(os.path.join(ROOT, "art-src", "enemies", "jackal_claw", "build_jackal_claw.py"), encoding="utf8") as fh:
    SRC = fh.read()
SRC = SRC[:SRC.index("\ntry:\n    main()")]
head_src, rest = SRC.split("def paint_material", 1)
paint_src, tail_src = rest.split("def make_object", 1)
paint_src = paint_src.replace('"mask"', '"amber"')
SRC = head_src + "def paint_material" + paint_src + "def make_object" + tail_src
SRC = SRC.replace("jackal_claw", "brute")
SRC = SRC.replace("n = max(8, 2 * round(n * 0.35))  # budget pass; stays even for the quad caps", "n += n % 2")
SRC = SRC.replace("SCALE = 0.962", "SCALE = 1.0")
SRC = SRC.replace("RES = 2048", "RES = 2048")
ns = {"__file__": os.path.join(HERE, "build_brute.py"), "__name__": "claw_builders"}
exec(compile(SRC, "build_jackal_claw.py(as brute)", "exec"), ns)
V, Part, loft, _tube, cyl, stud, spline = (ns[k] for k in ("V", "Part", "loft", "tube", "cyl", "stud", "spline"))
DENSITY = 1.3


def tube(part, pts, radii, mat, n=10, **kw):
    """The Claw's tube with our own side count (density pass keeps it even for the quad caps)."""
    return _tube(part, pts, radii, mat, n=max(6, int(round(n * DENSITY / 2.0)) * 2), **kw)


ns["tube"] = tube

# ---------------------------------------------------------------- palette (sRGB). `amber` = weakpoint colour only.
COLORS = {
    "skin": "#d09a74", "armor": "#6e3d36", "armor_dark": "#4b2f2e", "hide": "#3a2c30", "plate": "#77716a",
    "mohawk": "#b4622a", "bronze": "#8c6a45", "metal": "#2b2a30", "ivory": "#cdbf9f", "amber": "#ffb21f",
    "ink": "#141012", "steel": "#5c5a60",
}
ROUGH = {"skin": 0.85, "armor": 0.6, "armor_dark": 0.7, "hide": 0.85, "plate": 0.55, "mohawk": 0.9, "bronze": 0.5,
         "metal": 0.55, "ivory": 0.6, "amber": 0.55, "ink": 0.9, "steel": 0.5}
METAL = {"armor": 0.15, "armor_dark": 0.15, "plate": 0.15, "bronze": 0.2, "metal": 0.2, "steel": 0.2}
ns["COLORS"], ns["ROUGH"], ns["METAL"] = COLORS, ROUGH, METAL
ns["IDS"] = IDS = list(COLORS)
BLEND, TEXDIR, GLB = ns["BLEND"], ns["TEXDIR"], ns["GLB"]
RES = ns["RES"]
NOBAKE = "--nobake" in sys.argv or os.path.exists(os.path.join(ROOT, ".swarm", "nobake"))
FBX = os.path.join(ROOT, "art-src", "enemies", "brute", "team_sculpt", "Brute.fbx")

PIVOTS = {
    "body": V(0.0, -0.25, 1.75),
    "torso": V(0.0, 0.40, 2.00),
    "head": V(0.0, 0.66, 3.25),
    "gatling_arm": V(0.82, 0.52, 2.95),
    "gatling_barrel": V(0.74, 1.72, 2.45),
    "feed_drum": V(0.82, 0.50, 3.20),
    "feed_drum_stump": V(0.82, 0.50, 3.20),
    "leg_fl": V(-0.50, 0.32, 1.48),
    "leg_fr": V(0.50, 0.32, 1.48),
    "leg_rl": V(-0.52, -1.02, 1.48),
    "leg_rr": V(0.52, -1.02, 1.48),
    "rear_tank": V(0.0, -1.52, 2.40),
    "rear_tank_burst": V(0.0, -1.52, 2.40),
}
PARENT = {"torso": "body", "head": "torso", "gatling_arm": "torso", "gatling_barrel": "gatling_arm",
          "feed_drum": "torso", "feed_drum_stump": "torso", "leg_fl": "body", "leg_fr": "body", "leg_rl": "body",
          "leg_rr": "body", "rear_tank": "body", "rear_tank_burst": "body"}
ns["PIVOTS"] = PIVOTS
HIDDEN = ("feed_drum_stump", "rear_tank_burst")


# ---------------------------------------------------------------- the team plate, retopologized
PLATE_TILT = math.radians(12)   # top leans forward a little so the chest reads as a barrel chest
PLATE_CENTRE = Vector((0.0, 0.0, 2.84))
NX, NZ = 40, 14                 # cage cells across / up the plate; (NX*NZ*2 + rim) quads


def plate_matrix(ypc):
    """local plate space (x across, y depth with -y outward, z up) -> world: face +Y, tilt, place on the chest."""
    return (Matrix.Translation(Vector((0.0, ypc, PLATE_CENTRE.z))) @ Matrix.Rotation(PLATE_TILT, 4, "X")
            @ Matrix.Rotation(math.pi, 4, "Z"))


def import_plate():
    """The FBX plate as a metre-scale, centred mesh object (local plate space)."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=FBX)
    ob = [o for o in bpy.data.objects if o not in before and o.type == "MESH"][0]
    me = ob.data
    me.transform(Matrix.Scale(100, 4) @ ob.matrix_world)
    ob.matrix_world = Matrix.Identity(4)
    for o in [o for o in bpy.data.objects if o not in before and o is not ob]:
        bpy.data.objects.remove(o)
    c = sum((v.co for v in me.vertices), Vector()) / len(me.vertices)
    me.transform(Matrix.Translation(-c))
    ob.name = "plate_high"
    return ob


def plate_cage(high):
    """Quad shell conformed to the sculpt: a NX x NZ grid per face (front and back sheets), border stitched shut.
    Design lines = the silhouette (rim), the neck tab, the belly notch, the two embossed panels (the grid rows and
    columns run across them); the raised pads and panel relief are bake detail (normal + AO from the sculpt)."""
    me = high.data
    tree = BVHTree.FromBMesh(_bm(me))
    xs = [v.co.x for v in me.vertices]
    xm = max(xs) * 0.996
    cols = [(-xm + 2 * xm * i / NX) for i in range(NX + 1)]
    front, back = [], []
    for x in cols:
        zs = []
        for k in range(160):
            z = -0.30 + k * 0.0042
            hit = tree.ray_cast(Vector((x, -1.0, z)), Vector((0, 1, 0)))[0]
            if hit is not None:
                zs.append(z)
        zlo, zhi = min(zs) + 0.004, max(zs) - 0.004
        for j in range(NZ + 1):
            t = j / NZ
            z = zlo + (zhi - zlo) * t
            f = tree.ray_cast(Vector((x, -1.0, z)), Vector((0, 1, 0)))[0]
            b = tree.ray_cast(Vector((x, 1.0, z)), Vector((0, -1, 0)))[0]
            if f is None:
                f = tree.find_nearest(Vector((x, -0.05, z)))[0]
            if b is None:
                b = tree.find_nearest(Vector((x, 0.05, z)))[0]
            front.append(f.copy())
            back.append(b.copy())
    step = NZ + 1
    n = len(front)
    verts = front + back
    faces = []
    for sheet, flip in ((0, False), (n, True)):
        for i in range(NX):
            for j in range(NZ):
                a = sheet + i * step + j
                q = [a, a + step, a + step + 1, a + 1]
                faces.append(q[::-1] if flip else q)
    for i in range(NX):  # bottom and top rim
        for j, flip in ((0, False), (NZ, True)):
            a, b = i * step + j, (i + 1) * step + j
            q = [a, b, n + b, n + a]
            faces.append(q[::-1] if flip else q)
    for i, flip in ((0, True), (NX, False)):  # left and right rim
        for j in range(NZ):
            a, b = i * step + j, i * step + j + 1
            q = [a, b, n + b, n + a]
            faces.append(q[::-1] if flip else q)
    return verts, faces


def _bm(me):
    bm = bmesh.new()
    bm.from_mesh(me)
    return bm


def build_plate_part(part, high, ypc):
    verts, faces = plate_cage(high)
    m = plate_matrix(ypc)
    part.add([m @ v for v in verts], faces, ["plate"] * len(faces))


# ---------------------------------------------------------------- helpers for the build
def X(s, x, y, z):
    return V(s * x, y, z)


def ring_bulge(seed, amp):
    """Jagged torn edge for the broken parts: alternate sides push out and in."""
    def f(i, j):
        return amp * (0.5 + 0.5 * math.sin(j * 2.7 + seed)) if i == ring_bulge.last else 0.0
    return f


def band(p, a, b, r, mat, n=16, e=2.0, bevel=0.01):
    tube(p, [Vector(a), Vector(b)], [r, r], mat, n=n, e=e, bevel=bevel)


# ---------------------------------------------------------------- body (the centaur barrel)
def build_body(p, plate_ypc):
    ctrl = [(-1.42, 0.40, 0.42, 1.86), (-1.25, 0.58, 0.56, 1.84), (-0.70, 0.70, 0.62, 1.80), (-0.10, 0.74, 0.65, 1.80),
            (0.40, 0.72, 0.66, 1.86), (0.70, 0.55, 0.55, 1.96), (0.82, 0.36, 0.36, 2.02)]
    path = [(0.0, c[0], c[3]) for c in ctrl]
    radii = [(c[1], c[2]) for c in ctrl]
    tube(p, path, radii, "hide", n=16, e=2.6, up=(0, 0, 1))
    # armour ribs, saddle plate and chest cowl
    for y, r in ((-1.05, (0.64, 0.58)), (-0.45, (0.72, 0.64)), (0.15, (0.76, 0.67))):
        zc = 1.80 if y < 0.1 else 1.83
        tube(p, [(0, y - 0.10, zc), (0, y + 0.10, zc)], [r, r], "armor_dark", n=16, e=2.6, bevel=0.008, up=(0, 0, 1))
    tube(p, [(0, -1.15, 2.35), (0, -0.60, 2.45), (0, 0.00, 2.47), (0, 0.45, 2.50)],
         [(0.40, 0.10), (0.48, 0.14), (0.50, 0.14), (0.42, 0.12)], "armor", n=12, e=3.0, bevel=0.01, up=(0, 0, 1))
    tube(p, [(0, 0.46, 1.78), (0, 0.66, 1.90), (0, 0.80, 2.02)], [(0.62, 0.60), (0.55, 0.52), (0.40, 0.38)],
         "armor", n=16, e=3.0, bevel=0.01, up=(0, 0, 1))
    # rump cap with a ring and the tank cradle
    tube(p, [(0, -1.48, 1.88), (0, -1.38, 1.88)], [(0.43, 0.44), (0.47, 0.47)], "armor_dark", n=16, e=2.4, up=(0, 0, 1))
    for s in (-1, 1):  # flank plates and haunch armour
        tube(p, [X(s, 0.70, -0.85, 2.00), X(s, 0.75, -0.40, 2.02), X(s, 0.72, 0.05, 2.02)],
             [(0.06, 0.26), (0.07, 0.30), (0.06, 0.26)], "armor", n=10, e=3.0, bevel=0.01, up=(0, 0, 1))
        for y in (-0.85, -0.30):
            stud(p, X(s, 0.78, y, 2.0), (s, 0, 0), 0.05, "bronze", h=0.03)
        # cable on each flank from hip to chest
        tube(p, [X(s, 0.66, -0.90, 1.62), X(s, 0.74, -0.30, 1.60), X(s, 0.74, 0.30, 1.66), X(s, 0.60, 0.62, 1.74)],
             [0.035] * 4, "metal", n=8, up=(0, 0, 1))


# ---------------------------------------------------------------- legs
def build_leg(p, key):
    front = key in ("fl", "fr")
    s = -1 if key.endswith("l") else 1
    hip = PIVOTS["leg_" + key]
    hx, hy, hz = abs(hip.x), hip.y, hip.z
    P = lambda dx, dy, dz: V(s * (hx + dx), hy + dy, hz + dz)
    # hip armour block + thigh
    tube(p, [P(0.00, 0.0, 0.28), P(0.04, 0.0, 0.0), P(0.06, 0.02, -0.30)], [(0.30, 0.34), (0.32, 0.34), (0.26, 0.28)],
         "armor", n=14, e=2.8, bevel=0.01, up=(0, 1, 0))
    if front:
        knee, fet = P(0.05, 0.08, -0.65), P(0.05, 0.02, -1.17)
        tube(p, [P(0.05, 0.0, -0.20), P(0.05, 0.04, -0.45), knee], [(0.24, 0.26), (0.22, 0.24), (0.19, 0.20)], "hide",
             n=14, e=2.4, up=(0, 1, 0))
        tube(p, [P(0.05, 0.0, -0.30), P(0.05, 0.06, -0.55)], [(0.28, 0.29), (0.27, 0.27)], "armor_dark", n=14, e=2.8,
             bevel=0.008, up=(0, 1, 0))
    else:  # reverse-bent hind leg: stifle forward, hock back
        stif, knee, fet = P(0.05, 0.26, -0.50), P(0.05, -0.24, -0.90), P(0.05, -0.10, -1.17)
        tube(p, [P(0.04, 0.0, -0.18), stif, knee], [(0.25, 0.26), (0.22, 0.24), (0.18, 0.18)], "hide", n=14, e=2.4,
             up=(0, 1, 0))
        tube(p, [P(0.05, 0.14, -0.38), P(0.05, 0.26, -0.60)], [(0.28, 0.27), (0.26, 0.26)], "armor_dark", n=14, e=2.8,
             bevel=0.008, up=(0, 1, 0))
    # knee / hock cap, cannon, fetlock, hoof with claws
    kx = V(s * (hx + 0.05), knee.y, knee.z)
    cyl(p, kx + V(-0.20, 0, 0), kx + V(0.20, 0, 0), 0.17, "armor", n=14, bevel=0.012)
    for sx in (-1, 1):
        stud(p, kx + V(0.22 * sx, 0, 0), (sx, 0, 0), 0.07, "bronze", h=0.03)
    tube(p, [knee + V(0, 0, -0.10), (knee + fet) * 0.5, fet], [(0.15, 0.16), (0.13, 0.14), (0.14, 0.15)], "armor_dark",
         n=12, e=2.6, bevel=0.006, up=(0, 1, 0))
    tube(p, [fet + V(0, 0, 0.0), fet + V(0, 0.0, -0.08)], [(0.20, 0.22), (0.20, 0.22)], "metal", n=12, e=2.4)
    foot = fet + V(0, 0, -0.16)
    tube(p, [foot + V(0, -0.14, 0.06), foot + V(0, 0.02, 0.04), foot + V(0, 0.20, 0.0)],
         [(0.20, 0.17), (0.25, 0.20), (0.21, 0.11)], "metal", n=12, e=2.2, up=(0, 0, 1))
    for o in (-0.11, 0.0, 0.11):  # three heavy toe claws
        t0 = foot + V(o, 0.20, 0.02)
        tube(p, [t0, t0 + V(o * 0.3, 0.09, -0.01), t0 + V(o * 0.4, 0.17, -0.05)], [(0.045, 0.05), (0.03, 0.035), (0.004, 0.004)],
             "ivory", n=8, e=2.0, up=(0, 0, 1))


# ---------------------------------------------------------------- torso, left arm
def build_torso(p, plate_high, ypc):
    # (z, y centre, half width, half depth)
    ctrl = [(1.96, 0.40, 0.44, 0.34), (2.25, 0.43, 0.50, 0.36), (2.55, 0.50, 0.58, 0.37), (2.85, 0.55, 0.66, 0.33),
            (3.05, 0.57, 0.72, 0.30), (3.17, 0.60, 0.46, 0.26), (3.30, 0.62, 0.20, 0.18)]
    path = [(0.0, c[1], c[0]) for c in ctrl]
    tube(p, path, [(c[2], c[3]) for c in ctrl], "skin", n=16, e=2.4, up=(0, 1, 0))
    build_plate_part(p, plate_high, ypc)
    # belt and waist armour
    tube(p, [(0, 0.40, 1.94), (0, 0.41, 2.10)], [(0.47, 0.37), (0.50, 0.38)], "armor_dark", n=16, e=2.6, bevel=0.008,
         up=(0, 1, 0))
    # back hump (spine armour) and pauldrons
    tube(p, [(0, 0.28, 2.20), (0, 0.22, 2.60), (0, 0.24, 3.00)], [(0.18, 0.10), (0.26, 0.14), (0.20, 0.10)], "armor",
         n=10, e=3.0, bevel=0.008, up=(0, 1, 0))
    for s in (-1, 1):
        tube(p, [X(s, 0.50, 0.56, 3.08), X(s, 0.82, 0.55, 3.12), X(s, 0.98, 0.54, 2.92)],
             [(0.20, 0.34), (0.26, 0.38), (0.20, 0.32)], "armor", n=14, e=2.4, bevel=0.012, up=(0, 1, 0))
        stud(p, X(s, 0.88, 0.76, 3.12), (s * 0.4, 1, 0.3), 0.045, "bronze", h=0.03)
    # drum cradle on the right shoulder (a bracket under the amber drum)
    tube(p, [(0.82, 0.30, 3.06), (0.82, 0.70, 3.06)], [(0.30, 0.10), (0.30, 0.10)], "armor_dark", n=12, e=3.0,
         bevel=0.008, up=(0, 0, 1))
    # left arm hanging, bracer and fist
    sh, el, wr = V(-0.84, 0.54, 2.95), V(-0.98, 0.70, 2.38), V(-0.92, 0.98, 1.92)
    tube(p, [sh, (sh + el) * 0.5 + V(-0.03, 0, 0), el], [(0.23, 0.22), (0.20, 0.20), (0.17, 0.17)], "skin", n=12,
         up=(0, 1, 0))
    tube(p, [el, el + (wr - el) * 0.5, wr], [(0.17, 0.17), (0.17, 0.17), (0.13, 0.13)], "skin", n=12, up=(0, 1, 0))
    tube(p, [el + (wr - el) * 0.15, el + (wr - el) * 0.75], [(0.21, 0.21), (0.19, 0.19)], "armor", n=12, e=2.8,
         bevel=0.008, up=(0, 1, 0))
    tube(p, [wr + V(0, 0, 0.04), wr + V(0, 0.06, -0.14), wr + V(0, 0.12, -0.28)],
         [(0.15, 0.14), (0.19, 0.18), (0.13, 0.12)], "metal", n=10, e=2.4, bevel=0.008, up=(0, 1, 0))
    stud(p, el + V(-0.08, 0.15, 0.0), (-0.4, 1, 0.0), 0.05, "bronze", h=0.03)


# ---------------------------------------------------------------- head with the mohawk
def build_head(p):
    c = [(0.46, 0.20, 0.22, 3.46), (0.62, 0.26, 0.28, 3.50), (0.78, 0.25, 0.27, 3.50), (0.92, 0.20, 0.22, 3.43),
         (1.02, 0.13, 0.14, 3.36)]
    tube(p, [(0, y, z) for y, a, b, z in c], [(a, b) for y, a, b, z in c], "skin", n=14, e=2.4, up=(0, 0, 1))
    tube(p, [(0, 0.60, 3.34), (0, 0.62, 3.58)], [(0.23, 0.20), (0.25, 0.26)], "armor_dark", n=14, up=(0, 1, 0))  # helmet
    tube(p, [(0, 0.55, 3.55), (0, 0.80, 3.67), (0, 0.98, 3.52)], [(0.27, 0.12), (0.28, 0.13), (0.20, 0.10)],
         "armor", n=12, e=2.8, bevel=0.008, up=(0, 0, 1))
    # visor slit, jaw guard, tusks
    tube(p, [(0, 0.88, 3.50), (0, 0.97, 3.49)], [(0.205, 0.07), (0.17, 0.065)], "metal", n=12, e=3.0, up=(0, 0, 1))
    tube(p, [(0, 0.70, 3.32), (0, 0.92, 3.26), (0, 1.02, 3.28)], [(0.20, 0.06), (0.14, 0.06), (0.10, 0.05)], "armor_dark",
         n=12, e=3.0, up=(0, 0, 1))
    for s in (-1, 1):
        tube(p, [X(s, 0.07, 1.00, 3.30), X(s, 0.08, 1.06, 3.40)], [0.028, 0.004], "ivory", n=6)
    # tall mohawk crest, swept back
    crest = [(0, 1.00, 3.60), (0, 0.84, 3.84), (0, 0.55, 3.98), (0, 0.22, 3.84), (0, 0.02, 3.52)]
    path = spline(crest, 9)
    tube(p, [tuple(q) for q in path], [(0.055, 0.19 * f) for f in (0.7, 1, 1.1, 1.05, 0.9, 0.75, 0.55, 0.35, 0.08)],
         "mohawk", n=6, e=1.6, up=(0, 0, 1), tips=[i / 8 for i in range(9)])
    # neck
    tube(p, [(0, 0.60, 3.24), (0, 0.62, 3.42)], [(0.22, 0.20), (0.18, 0.18)], "skin", n=12, up=(0, 1, 0))


# ---------------------------------------------------------------- gatling arm, barrel cluster
def build_gatling_arm(p):
    sh, el, wr = V(0.82, 0.52, 2.95), V(0.95, 0.78, 2.46), V(0.76, 1.08, 2.46)
    tube(p, [sh, (sh + el) * 0.5, el], [(0.24, 0.23), (0.21, 0.21), (0.18, 0.18)], "skin", n=12, up=(0, 1, 0))
    tube(p, [sh + (el - sh) * 0.25, sh + (el - sh) * 0.85], [(0.25, 0.25), (0.23, 0.23)], "armor", n=12, e=2.8,
         bevel=0.01, up=(0, 1, 0))
    cyl(p, el + V(-0.2, 0, 0), el + V(0.2, 0, 0), 0.19, "armor_dark", n=14, bevel=0.012)
    tube(p, [el, (el + wr) * 0.5, wr], [(0.17, 0.17), (0.18, 0.18), (0.22, 0.22)], "armor", n=12, e=2.8, bevel=0.01,
         up=(0, 0, 1))
    # gun housing (boxy), top feed block, side ammo chute, muzzle collar
    tube(p, [(0.74, 0.94, 2.45), (0.74, 1.30, 2.45), (0.74, 1.62, 2.45)],
         [(0.26, 0.24), (0.27, 0.25), (0.25, 0.23)], "armor_dark", n=12, e=4.0, bevel=0.012, up=(0, 0, 1))
    tube(p, [(0.74, 0.98, 2.64), (0.74, 1.28, 2.66)], [(0.17, 0.12), (0.16, 0.12)], "steel", n=8, e=4.0, bevel=0.008,
         up=(0, 0, 1))
    tube(p, [(0.74, 1.60, 2.45), (0.74, 1.72, 2.45)], [(0.30, 0.28), (0.29, 0.27)], "metal", n=14, e=2.4, bevel=0.01,
         up=(0, 0, 1))
    for z in (2.31, 2.59):
        stud(p, (0.74, 1.12, z), (0, 0, 1 if z > 2.45 else -1), 0.04, "bronze", h=0.03)
    # belt feed from the drum down into the breech: ribbed hose
    path = spline([(0.82, 0.62, 3.00), (0.98, 0.76, 2.90), (0.98, 0.96, 2.76), (0.84, 1.08, 2.66)], 9)
    tube(p, [tuple(q) for q in path], [(0.06, 0.09)] * 9, "metal", n=8, e=2.6, up=(0, 0, 1))
    for q in path[1:8:2]:
        tube(p, [Vector(q) + V(0, -0.02, 0), Vector(q) + V(0, 0.02, 0)], [(0.085, 0.115)] * 2, "steel", n=8, e=2.6,
             up=(0, 0, 1))


def build_gatling_barrel(p):
    c = Vector((0.74, 1.72, 2.45))
    for k in range(6):
        t = 2 * math.pi * k / 6
        o = V(0.135 * math.cos(t), 0, 0.135 * math.sin(t))
        tube(p, [c + o + V(0, 0.0, 0), c + o + V(0, 0.85, 0)], [(0.055, 0.055)] * 2, "metal", n=8, e=2.0, bevel=0.004,
             up=(0, 0, 1))
        tube(p, [c + o + V(0, 0.85, 0), c + o + V(0, 0.92, 0)], [(0.062, 0.062), (0.048, 0.048)], "steel", n=8, e=2.0,
             up=(0, 0, 1))
    tube(p, [c, c + V(0, 0.9, 0)], [(0.09, 0.09)] * 2, "armor_dark", n=10, up=(0, 0, 1))
    for y, r, m in ((0.06, 0.24, "armor_dark"), (0.50, 0.23, "steel"), (0.80, 0.23, "armor_dark")):
        tube(p, [c + V(0, y - 0.035, 0), c + V(0, y + 0.035, 0)], [(r, r)] * 2, m, n=18, e=2.0, bevel=0.006, up=(0, 0, 1))


# ---------------------------------------------------------------- feed drum and the broken stump
def build_feed_drum(p):
    c = Vector((0.82, 0.50, 3.20))
    tube(p, [c + V(0, -0.23, 0), c + V(0, 0.23, 0)], [(0.34, 0.34)] * 2, "amber", n=20, e=2.0, bevel=0.01, up=(0, 0, 1))
    for y, r in ((-0.17, 0.355), (0.17, 0.355)):
        tube(p, [c + V(0, y - 0.025, 0), c + V(0, y + 0.025, 0)], [(r, r)] * 2, "metal", n=20, e=2.0, bevel=0.005,
             up=(0, 0, 1))
    tube(p, [c + V(0, 0.25, 0), c + V(0, 0.31, 0)], [(0.13, 0.13), (0.10, 0.10)], "metal", n=12, up=(0, 0, 1))
    for k in range(4):  # strap bolts around the front rim
        t = 2 * math.pi * (k + 0.5) / 4
        stud(p, c + V(0.28 * math.cos(t), 0.245, 0.28 * math.sin(t)), (0, 1, 0), 0.032, "bronze", h=0.02)


def build_feed_drum_stump(p):
    c = Vector((0.82, 0.50, 3.20))
    tube(p, [c + V(0, -0.23, 0), c + V(0, -0.14, 0)], [(0.34, 0.34), (0.33, 0.33)], "armor_dark", n=20, e=2.0,
         bevel=0.008, up=(0, 0, 1))
    tube(p, [c + V(0, -0.145, 0), c + V(0, -0.07, 0), c + V(0, 0.01, 0)], [(0.33, 0.33), (0.32, 0.32), (0.27, 0.27)],
         "metal", n=20, e=2.0, up=(0, 0, 1))
    ring_bulge.last = 2
    tube(p, [c + V(0, -0.07, 0), c + V(0, 0.01, 0), c + V(0, 0.07, 0)], [(0.30, 0.30), (0.28, 0.28), (0.20, 0.20)],
         "ink", n=20, e=2.0, up=(0, 0, 1), bulge=ring_bulge(1.3, 0.35))
    tube(p, [c + V(0, -0.24, 0), c + V(0, -0.20, 0)], [(0.36, 0.36)] * 2, "metal", n=20, e=2.0, up=(0, 0, 1))


# ---------------------------------------------------------------- rear tank and the burst tank
def build_rear_tank(p):
    c = Vector((0.0, -1.52, 2.40))
    zs = [-0.50, -0.46, -0.36, 0.36, 0.46, 0.50]
    rs = [0.18, 0.34, 0.41, 0.41, 0.34, 0.18]
    tube(p, [c + V(0, 0, z) for z in zs], [(r, r) for r in rs], "amber", n=18, e=2.0, bevel=0.0, up=(0, 1, 0))
    for z in (-0.26, 0.26):  # strap bands
        tube(p, [c + V(0, 0, z - 0.04), c + V(0, 0, z + 0.04)], [(0.425, 0.425)] * 2, "metal", n=18, e=2.0, bevel=0.005,
             up=(0, 1, 0))
        stud(p, c + V(0.0, 0.43, z), (0, 1, 0), 0.04, "bronze", h=0.025)
    tube(p, [c + V(0, 0, 0.48), c + V(0, 0, 0.62)], [(0.10, 0.10), (0.07, 0.07)], "metal", n=10, up=(0, 1, 0))  # valve
    cyl(p, c + V(-0.09, 0, 0.58), c + V(0.09, 0, 0.58), 0.035, "bronze", n=8)
    path = spline([tuple(c + V(0.0, 0.34, -0.40)), tuple(c + V(0.0, 0.52, -0.55)), (0.0, -0.95, 2.05)], 6)  # hose to body
    tube(p, [tuple(q) for q in path], [(0.05, 0.05)] * 6, "metal", n=8, up=(1, 0, 0))


def build_rear_tank_burst(p):
    c = Vector((0.0, -1.52, 2.40))
    tube(p, [c + V(0, 0, -0.50), c + V(0, 0, -0.46), c + V(0, 0, -0.36), c + V(0, 0, -0.05)],
         [(0.18, 0.18), (0.34, 0.34), (0.41, 0.41), (0.40, 0.40)], "armor_dark", n=18, e=2.0, up=(0, 1, 0))
    ring_bulge.last = 4
    tube(p, [c + V(0, 0, -0.36), c + V(0, 0, -0.05), c + V(0, 0, 0.12), c + V(0, 0, 0.26), c + V(0, 0, 0.30)],
         [(0.38, 0.38), (0.39, 0.39), (0.37, 0.37), (0.30, 0.30), (0.22, 0.22)], "ink", n=18, e=2.0, up=(0, 1, 0),
         bulge=ring_bulge(0.4, 0.30))
    for z in (-0.26,):
        tube(p, [c + V(0, 0, z - 0.04), c + V(0, 0, z + 0.04)], [(0.425, 0.425)] * 2, "metal", n=18, e=2.0, up=(0, 1, 0))
    for k in range(4):  # peeled petals of the shell
        t = math.pi / 4 + math.pi / 2 * k
        d = V(math.cos(t), math.sin(t), 0)
        base = c + d * 0.38 + V(0, 0, 0.05)
        tube(p, [base, base + d * 0.12 + V(0, 0, 0.16), base + d * 0.30 + V(0, 0, 0.22)],
             [(0.12, 0.012), (0.10, 0.010), (0.03, 0.006)], "metal", n=6, e=3.0, up=(d.y, -d.x, 0))
    tube(p, [c + V(0, 0, 0.0), c + V(0, 0, 0.0)], [(0.01, 0.01)] * 2, "ink", n=4)


BUILDERS = {
    "gatling_arm": build_gatling_arm, "gatling_barrel": build_gatling_barrel, "feed_drum": build_feed_drum,
    "feed_drum_stump": build_feed_drum_stump, "rear_tank": build_rear_tank, "rear_tank_burst": build_rear_tank_burst,
    "head": build_head,
}


def make_all(plate_high, ypc):
    parts = {n: Part(n) for n in PIVOTS}
    build_body(parts["body"], ypc)
    build_torso(parts["torso"], plate_high, ypc)
    for n, fn in BUILDERS.items():
        fn(parts[n])
    hc = Vector((0.0, 0.66, 3.28))  # the head reads small under broad shoulders: scale it up about the neck
    parts["head"].verts = [hc + (v - hc) * 1.28 for v in parts["head"].verts]
    for k in ("fl", "fr", "rl", "rr"):
        build_leg(parts["leg_" + k], k)
    return parts


# ---------------------------------------------------------------- texture set (the Claw's, plus the plate's bake)
def texture_set(objs, mats, plate_high, plate_world):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for backend in ("OPTIX", "CUDA"):
        try:
            prefs.compute_device_type = backend
            prefs.get_devices()
            for dev in prefs.devices:
                dev.use = dev.type != "CPU"
            scene.cycles.device = "GPU"
            break
        except Exception as exc:
            print("gpu", backend, exc)
    os.makedirs(TEXDIR, exist_ok=True)
    image, bake, save, select_all = ns["image"], ns["bake"], ns["save"], ns["select_all"]
    albedo = image("brute_albedo", "sRGB")
    normal = image("brute_normal", "Non-Color")
    occl = image("brute_ao_tmp", "Non-Color")
    scene.cycles.samples = 24
    bake(objs, albedo, "EMIT", mats)
    save(albedo, os.path.join(TEXDIR, "brute_albedo.png"))
    scene.cycles.samples = 32
    bake(objs, occl, "AO", mats)
    for name, m in zip(IDS, mats):
        emit = next(n for n in m.node_tree.nodes if n.type == "EMISSION")
        for link in list(emit.inputs[0].links):
            m.node_tree.links.remove(link)
        emit.inputs[0].default_value = (0.0, ROUGH[name], METAL.get(name, 0.0), 1.0)
    orm = image("brute_orm", "Non-Color")
    scene.cycles.samples = 1
    bake(objs, orm, "EMIT", mats)
    for m in mats:
        nt = m.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        bsdf, bev = nt.nodes.new("ShaderNodeBsdfDiffuse"), nt.nodes.new("ShaderNodeBevel")
        bev.inputs["Radius"].default_value = 0.012
        bev.samples = 8
        nt.links.new(bev.outputs[0], bsdf.inputs["Normal"])
        nt.links.new(bsdf.outputs[0], out.inputs[0])
    scene.cycles.samples = 16
    bake(objs, normal, "NORMAL", mats)
    # --- the team plate: tangent normal + AO from the 327k sculpt onto the retopo cage's own UV island
    torso = next(o for o in objs if o.name == "torso")
    cage = torso.copy()
    cage.data = torso.data.copy()
    cage.name = "plate_cage_tmp"
    bpy.context.collection.objects.link(cage)
    plate_i = IDS.index("plate")
    bm = bmesh.new()
    bm.from_mesh(cage.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index != plate_i], context="FACES")
    bm.to_mesh(cage.data)
    bm.free()
    plate_high.matrix_world = plate_world
    plate_high.hide_set(False)
    plate_high.hide_render = False
    scene.render.bake.use_selected_to_active = True
    scene.render.bake.cage_extrusion = 0.04
    scene.render.bake.max_ray_distance = 0.08
    nmat = bpy.data.materials.new("plate_bake")
    nmat.use_nodes = True
    cage.data.materials.clear()
    for _ in IDS:
        cage.data.materials.append(nmat)
    node = nmat.node_tree.nodes.new("ShaderNodeTexImage")
    nmat.node_tree.nodes.active = node
    for kind, img, samples in (("NORMAL", normal, 32), ("AO", occl, 64)):
        node.image = img
        scene.cycles.samples = samples
        bpy.ops.object.select_all(action="DESELECT")
        plate_high.select_set(True)
        cage.select_set(True)
        bpy.context.view_layer.objects.active = cage
        bpy.ops.object.bake(type=kind, margin=8, use_clear=False)
        print("plate bake", kind)
    scene.render.bake.use_selected_to_active = False
    bpy.data.objects.remove(cage)
    save(normal, os.path.join(TEXDIR, "brute_normal.png"))
    import numpy as np
    a, o = np.empty(RES * RES * 4, np.float32), np.empty(RES * RES * 4, np.float32)
    occl.pixels.foreach_get(a)
    orm.pixels.foreach_get(o)
    o[0::4] = 0.55 + 0.45 * a[0::4]
    orm.pixels.foreach_set(o)
    # the comic shader has no occlusion input: lay a mild AO (the plate's comes from the sculpt) into the albedo
    c = np.empty(RES * RES * 4, np.float32)
    albedo.pixels.foreach_get(c)
    shade = 0.62 + 0.38 * a[0::4]
    for k in range(3):
        c[k::4] *= shade
    albedo.pixels.foreach_set(c)
    save(albedo, os.path.join(TEXDIR, "brute_albedo.png"))
    save(orm, os.path.join(TEXDIR, "brute_orm.png"))
    bpy.data.images.remove(occl)
    return albedo, normal, orm


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = [ns["paint_material"](n) for n in IDS]
    high = import_plate()
    # place the plate: its back surface at the chest front (y of the torso at plate height)
    ypc = 1.00
    parts = make_all(high, ypc)
    objs = [ns["make_object"](parts[n], mats) for n in PIVOTS]
    by_name = {o.name: o for o in objs}
    bpy.context.view_layer.update()
    for child, par in PARENT.items():
        c, pp = by_name[child], by_name[par]
        c.parent = pp
        c.matrix_parent_inverse = Matrix.Identity(4)
        c.location = PIVOTS[child] - PIVOTS[par]
    bpy.context.view_layer.update()

    amber_i = IDS.index("amber")
    total, quads, faces, ngons, open_edges = 0, 0, 0, 0, 0
    for o in objs:
        o.data.calc_loop_triangles()
        tris = len(o.data.loop_triangles)
        total += tris
        quads += sum(1 for f in o.data.polygons if len(f.vertices) == 4)
        faces += len(o.data.polygons)
        amber = sum(1 for f in o.data.polygons if f.material_index == amber_i)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        ngons += sum(1 for f in bm.faces if len(f.verts) > 4)
        open_edges += sum(1 for e in bm.edges if not e.is_manifold)
        bm.free()
        print("PART %-16s tris=%5d faces=%5d amber_faces=%4d pivot(godot)=(%.2f, %.2f, %.2f)"
              % (o.name, tris, len(o.data.polygons), amber, PIVOTS[o.name].x, PIVOTS[o.name].z, -PIVOTS[o.name].y))
        assert (amber > 0) == (o.name in ("feed_drum", "rear_tank")), "amber only on drum and tank: " + o.name
    pts = [o.matrix_world @ v.co for o in objs if o.name not in HIDDEN for v in o.data.vertices]
    lo = [min(q[i] for q in pts) for i in range(3)]
    hi = [max(q[i] for q in pts) for i in range(3)]
    print("TOTAL hygiene ngons=%d non_manifold_edges=%d" % (ngons, open_edges))
    print("TOTAL tris=%d (visible %d) quads=%.1f%% size x=%.2f y=%.2f z=%.2f zmin=%.3f zmax=%.3f"
          % (total, total - sum(len(by_name[n].data.loop_triangles) for n in HIDDEN), 100 * quads / faces,
             hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], lo[2], hi[2]))

    plate_world = plate_matrix(ypc)
    if NOBAKE:
        for name, m in zip(IDS, mats):
            m.node_tree.nodes.clear()
            out = m.node_tree.nodes.new("ShaderNodeOutputMaterial")
            bsdf = m.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
            bsdf.inputs["Base Color"].default_value = ns["lin"](COLORS[name])
            m.node_tree.links.new(bsdf.outputs[0], out.inputs[0])
    else:
        ns["unwrap"](objs)
        high.hide_set(True)
        albedo, normal, orm = texture_set(objs, mats, high, plate_world)
        body_mat = ns["game_material"]("brute", albedo, normal, orm, False)
        glow_mat = ns["game_material"]("brute_amber", albedo, normal, orm, True)
        for o in objs:
            glow = [f.material_index == amber_i for f in o.data.polygons]
            o.data.materials.clear()
            o.data.materials.append(body_mat)
            if any(glow):
                o.data.materials.append(glow_mat)
            o.data.polygons.foreach_set("material_index", [int(g) for g in glow])
        for m in mats:
            bpy.data.materials.remove(m)
    bpy.data.objects.remove(high)  # the 327k sculpt stays in team_sculpt/, not in the .blend
    for n in HIDDEN:
        by_name[n]["hidden_by_default"] = True
    for o in objs:
        o["part"] = o.name
    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    if not NOBAKE:
        bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
        bpy.ops.file.make_paths_relative()
        bpy.ops.wm.save_mainfile(compress=True)
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_yup=True, export_apply=True,
                              export_attributes=False, export_extras=True)
    print("EXPORTED", GLB, os.path.getsize(GLB))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    sys.stdout.flush()
    raise
