"""Builds the Jackal Claw (fodder A): quad cage, UVs, 2K texture set, .blend and .glb.

Run from the repo root with `node scripts/agent-tools.mjs blender` (.swarm/blender.json points at this script),
or `blender -b --factory-startup --python <this file>`. Add `-- --nobake` (or create .swarm/nobake) for a fast geometry-only pass (flat colours, no texture bake).

Blender space: Z up, the Jackal faces +Y (Godot -Z). `claw_l` / `leg_l` are on -X.
Every part is a closed quad loft or a thick quad shell laid out on the concept's design lines.
"""
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
BLEND = os.path.join(ROOT, "art-src", "enemies", "jackal_claw", "jackal_claw.blend")
TEXDIR = os.path.join(ROOT, "art-src", "enemies", "jackal_claw", "textures")
GLB = os.path.join(ROOT, "game", "art", "enemies", "jackal_claw", "jackal_claw.glb")
NOBAKE = "--nobake" in sys.argv or os.path.exists(os.path.join(ROOT, ".swarm", "nobake"))
RES = 2048
SCALE = 0.962  # ear tips at the placeholder height, mask on the MaskHitbox sphere

# Colour IDs (sRGB). `mask` is the only amber; no cyan / rage red / acid green anywhere.
COLORS = {
    "skin": "#c08560", "armor": "#ad2f5f", "armor_dark": "#612439", "leather": "#40262a",
    "teal": "#3f8582", "mane": "#b4622a", "bronze": "#8c6a45", "metal": "#2b2428",
    "ivory": "#cdbf9f", "mask": "#ffb21f", "ink": "#141012",
}
ROUGH = {"skin": 0.85, "armor": 0.6, "armor_dark": 0.7, "leather": 0.85, "teal": 0.6, "mane": 0.9,
         "bronze": 0.5, "metal": 0.55, "ivory": 0.6, "mask": 0.55, "ink": 0.9}
METAL = {"armor": 0.15, "armor_dark": 0.15, "teal": 0.15, "bronze": 0.2, "metal": 0.2}
IDS = list(COLORS)

PIVOTS = {
    "body": Vector((0.0, -0.02, 0.80)),
    "head": Vector((0.0, 0.20, 1.33)),
    "mask": Vector((0.0, 0.30, 1.34)),
    "claw_l": Vector((-0.50, -0.05, 1.38)),
    "claw_r": Vector((0.50, -0.05, 1.38)),
    "leg_l": Vector((-0.17, -0.03, 0.76)),
    "leg_r": Vector((0.17, -0.03, 0.76)),
}
PARENT = {"head": "body", "mask": "head", "claw_l": "body", "claw_r": "body"}


def V(*a):
    return Vector(a)


class Part:
    """Collects quad pieces (world space) for one exported object."""

    def __init__(self, name):
        self.name = name
        self.verts, self.faces, self.mats, self.tips = [], [], [], []

    def add(self, verts, faces, mats, tips=None, flip=False, bevel=0.0):
        bm = bmesh.new()
        tip_layer = bm.verts.layers.float.new("tip")
        bv = [bm.verts.new(v) for v in verts]
        for i, v in enumerate(bv):
            v[tip_layer] = tips[i] if tips else 0.0
        for f, m in zip(faces, mats):
            face = bm.faces.new([bv[i] for i in f])
            face.material_index = IDS.index(m)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel > 0.0:  # chamfer hard-surface corners so the ink lines and bands have a facet
            edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > math.radians(50)]
            bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, profile=0.5, affect="EDGES",
                            clamp_overlap=True)
            todo = [f for f in bm.faces if len(f.verts) > 4]
            while todo:  # cut the chamfer corner n-gons into quads (plus one tri if odd)
                f = todo.pop()
                v = list(f.verts)
                new, _ = bmesh.utils.face_split(f, v[0], v[3])
                todo += [g for g in (f, new) if len(g.verts) > 4]
        bm.verts.index_update()
        base = len(self.verts)
        for v in bm.verts:
            self.verts.append(v.co.copy())
            self.tips.append(v[tip_layer])
        for f in bm.faces:
            idx = [base + v.index for v in f.verts]
            self.faces.append(idx[::-1] if flip else idx)
            self.mats.append(f.material_index)
        bm.free()


def cap_faces(ring):
    """All-quad cap of an even-sided ring (strip fill, no centre pole)."""
    n = len(ring)
    return [[ring[i], ring[i + 1], ring[n - 2 - i], ring[n - 1 - i]] for i in range(n // 2 - 1)]


def loft(part, rings, mat, bevel=0.0, caps=True, tips=None):
    """rings: list of equal-length point lists. mat: name, or f(ring_i, side_j) -> name."""
    n = len(rings[0])
    pick = mat if callable(mat) else (lambda i, j: mat)
    verts = [p for r in rings for p in r]
    faces, mats, vt = [], [], []
    for r in range(len(rings)):
        vt += [tips[r] if tips else 0.0] * n
    for i in range(len(rings) - 1):
        for j in range(n):
            a, b = i * n + j, i * n + (j + 1) % n
            faces.append([a, b, b + n, a + n])
            mats.append(pick(i, j))
    if caps:
        for ri, mi in ((0, 0), (len(rings) - 1, len(rings) - 2)):
            for f in cap_faces([ri * n + j for j in range(n)]):
                faces.append(f)
                mats.append(pick(mi, 0))
    part.add(verts, faces, mats, vt, bevel=bevel)


def superellipse(n, a, b, e):
    out = []
    for j in range(n):
        t = 2 * math.pi * (j + 0.5) / n
        c, s = math.cos(t), math.sin(t)
        out.append((a * math.copysign(abs(c) ** (2 / e), c), b * math.copysign(abs(s) ** (2 / e), s)))
    return out


def tube(part, pts, radii, mat, n=10, e=2.0, bevel=0.0, up=(0, 1, 0), tips=None, bulge=None):
    """Sweep a superellipse along a polyline. radii: per point, r or (a, b)."""
    pts = [Vector(p) for p in pts]
    up = Vector(up)
    if n >= 10:
        n = max(8, 2 * round(n * 0.35))  # budget pass; stays even for the quad caps
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = d.cross(up)
        if side.length < 1e-3:
            side = d.cross(Vector((1, 0, 0)))
        side.normalize()
        other = side.cross(d).normalized()
        r = radii[i] if isinstance(radii[i], (tuple, list)) else (radii[i], radii[i])
        ring = []
        for j, (u, v) in enumerate(superellipse(n, r[0], r[1], e)):
            q = p + side * u + other * v
            if bulge:
                q += (q - p) * bulge(i, j)
            ring.append(q)
        rings.append(ring)
    loft(part, rings, mat, bevel=bevel, tips=tips)


def cyl(part, a, b, r, mat, n=12, bevel=0.006, e=2.0):
    a, b = Vector(a), Vector(b)
    tube(part, [a, b], [r, r], mat, n=n, e=e, bevel=bevel if r >= 0.05 else 0.0)


def stud(part, centre, normal, r, mat="bronze", h=0.02, n=8):
    c, d = Vector(centre), Vector(normal).normalized()
    tube(part, [c - d * h * 0.5, c + d * h * 0.5, c + d * h], [r, r, r * 0.55], mat, n=n)


def spline(pts, n):
    """Catmull-Rom resample of control tuples (any dimension) into n samples."""
    p = [np.array(q, float) for q in pts]
    p = [2 * p[0] - p[1]] + p + [2 * p[-1] - p[-2]]
    out = []
    segs = len(p) - 3
    for k in range(n):
        t = k / (n - 1) * segs
        i = min(int(t), segs - 1)
        u = t - i
        a, b, c, d = p[i], p[i + 1], p[i + 2], p[i + 3]
        out.append(0.5 * ((2 * b) + (-a + c) * u + (2 * a - 5 * b + 4 * c - d) * u * u
                          + (-a + 3 * b - 3 * c + d) * u ** 3))
    return out


# --------------------------------------------------------------------------- torso surface
# z, y-centre, half width, front depth, back depth
TORSO = [(0.74, -0.04, 0.140, 0.100, 0.110), (0.82, -0.03, 0.168, 0.118, 0.125),
         (0.90, -0.02, 0.150, 0.112, 0.108), (0.98, -0.01, 0.152, 0.122, 0.108),
         (1.07, 0.01, 0.195, 0.140, 0.130), (1.16, 0.03, 0.265, 0.172, 0.160),
         (1.25, 0.04, 0.300, 0.180, 0.185), (1.32, 0.03, 0.285, 0.145, 0.190),
         (1.39, 0.01, 0.200, 0.100, 0.155), (1.44, 0.03, 0.085, 0.060, 0.080)]


def torso_ctrl(z):
    z = min(max(z, TORSO[0][0]), TORSO[-1][0])
    for i in range(len(TORSO) - 1):
        a, b = TORSO[i], TORSO[i + 1]
        if a[0] <= z <= b[0]:
            u = (z - a[0]) / (b[0] - a[0])
            return [a[k] + (b[k] - a[k]) * u for k in range(1, 5)]


def gauss(v, c, w):
    return math.exp(-((v - c) / w) ** 2)


def torso_point(th, z, off=0.0):
    """th = angle around the body, 0 = front (+Y), +pi/2 = +X."""
    yc, w, f, b = torso_ctrl(z)
    s, c = math.sin(th), math.cos(th)
    x = w * math.copysign(abs(s) ** 0.85, s)
    depth = f if c >= 0 else b
    y = yc + depth * math.copysign(abs(c) ** 0.85, c)
    if c > 0:  # pecs, abdominals, centre groove
        k = c ** 0.5
        y += k * (0.030 * (gauss(x, 0.12, 0.08) + gauss(x, -0.12, 0.08)) * gauss(z, 1.215, 0.055))
        y += k * sum(0.016 * (gauss(x, 0.045, 0.030) + gauss(x, -0.045, 0.030)) * gauss(z, h, 0.024)
                     for h in (0.935, 1.000, 1.065))
        y -= k * 0.014 * gauss(x, 0.0, 0.016) * gauss(z, 1.08, 0.18)
    else:  # spine groove and shoulder blades
        y += 0.016 * gauss(x, 0.0, 0.025) * gauss(z, 1.12, 0.18)
        y -= 0.022 * (gauss(x, 0.13, 0.07) + gauss(x, -0.13, 0.07)) * gauss(z, 1.25, 0.08)
    p = Vector((x, y, z))
    if off:
        out = Vector((x / max(w, 1e-3) ** 2, (y - yc) / max(depth, 1e-3) ** 2, 0.0)).normalized()
        p += out * off
    return p


def shell(part, th0, th1, zlo, zhi, nu, nv, off, thick, mat, closed=False, bevel=0.0):
    """Armour plate / garment laid on the torso surface. zlo/zhi: f(theta). Design lines = its borders."""
    cols = nu if closed else nu + 1
    verts, faces, mats = [], [], []
    for layer in (off + thick, off - 0.004):
        for i in range(cols):
            th = th0 + (th1 - th0) * i / nu
            lo, hi = zlo(th), zhi(th)
            for j in range(nv + 1):
                verts.append(torso_point(th, lo + (hi - lo) * j / nv, layer))
    step = nv + 1
    back = cols * step

    def idx(layer, i, j):
        return layer * back + (i % cols) * step + j

    pick = mat if callable(mat) else (lambda i, j: mat)
    for layer in (0, 1):
        for i in range(nu):
            for j in range(nv):
                faces.append([idx(layer, i, j), idx(layer, i + 1, j), idx(layer, i + 1, j + 1), idx(layer, i, j + 1)])
                mats.append(pick(i, j))
    for i in range(nu):
        for j in (0, nv):
            faces.append([idx(0, i, j), idx(0, i + 1, j), idx(1, i + 1, j), idx(1, i, j)])
            mats.append(pick(i, min(j, nv - 1)))
    if not closed:
        for j in range(nv):
            for i in (0, nu):
                faces.append([idx(0, i, j), idx(0, i, j + 1), idx(1, i, j + 1), idx(1, i, j)])
                mats.append(pick(min(i, nu - 1), j))
    part.add(verts, faces, mats, bevel=bevel)


# --------------------------------------------------------------------------- body
def build_body(p):
    n = 24
    zs = [r[0] for r in spline([(t[0],) for t in TORSO], 16)]
    loft(p, [[torso_point(2 * math.pi * j / n, z) for j in range(n)] for z in zs], "skin")

    # trousers, belt with the V dip, chest plate with its trim, back plate
    shell(p, 0, 2 * math.pi, lambda t: 0.69, lambda t: 0.855 - 0.05 * max(0.0, math.cos(t)) ** 6,
          24, 3, 0.010, 0.006, "leather", closed=True)
    shell(p, 0, 2 * math.pi, lambda t: 0.838 - 0.052 * max(0.0, math.cos(t)) ** 6,
          lambda t: 0.892 - 0.048 * max(0.0, math.cos(t)) ** 6, 24, 1, 0.020, 0.012, "armor", closed=True)
    vee = lambda t: 1.075 + 0.15 * min(1.0, abs(t) / 0.70)
    neck = lambda t: 1.335 - 0.04 * max(0.0, 1 - abs(t) / 0.35)
    shell(p, -0.72, 0.72, vee, neck, 10, 6, 0.022, 0.016,
          lambda i, j: "armor" if i in (0, 9) or j in (0, 5) else "armor_dark")
    shell(p, -0.40, 0.40, lambda t: 1.125 + 0.14 * abs(t), lambda t: 1.262, 6, 3, 0.044, 0.012, "leather", bevel=0.004)
    shell(p, math.pi - 0.9, math.pi + 0.9, lambda t: 1.09 + 0.1 * abs(t - math.pi), lambda t: 1.37,
          10, 5, 0.016, 0.022, lambda i, j: "armor" if j in (0, 4) else "armor_dark")
    # side straps and shoulder straps
    shell(p, 0.86, 2.30, lambda t: 1.125, lambda t: 1.175, 6, 1, 0.012, 0.010, "metal")
    shell(p, -2.30, -0.86, lambda t: 1.125, lambda t: 1.175, 6, 1, 0.012, 0.010, "metal")
    for s in (-1, 1):
        tube(p, [torso_point(s * 0.62, 1.30, 0.03), torso_point(s * 0.75, 1.375, 0.025), V(s * 0.17, 0.0, 1.43),
                 torso_point(s * 2.45, 1.36, 0.03)], [(0.034, 0.011)] * 4, "armor_dark", n=8, e=4, up=(0, 0, 1))
        stud(p, torso_point(s * 0.62, 1.30, 0.042), torso_point(s * 0.62, 1.30, 1) - torso_point(s * 0.62, 1.30), 0.022)
        stud(p, torso_point(s * 0.80, 1.155, 0.024), (s * 0.7, 0.7, 0), 0.018)
        # harness yoke out to the machine-arm shoulder
        tube(p, [(s * 0.10, -0.17, 1.33), (s * 0.25, -0.17, 1.40), (s * 0.40, -0.09, 1.39), (s * 0.47, -0.05, 1.38)],
             [(0.065, 0.075), (0.060, 0.060), (0.050, 0.050), (0.055, 0.055)], "armor_dark", n=12, e=3.5,
             bevel=0.006, up=(0, 0, 1))
        cyl(p, (s * 0.16, -0.20, 1.20), (s * 0.34, -0.14, 1.36), 0.022, "metal", n=8)
        cyl(p, (s * 0.15, -0.205, 1.19), (s * 0.23, -0.18, 1.262), 0.036, "teal", n=10)
        build_arm(p, s)
    # spine cylinders on the back
    cyl(p, (0, -0.215, 1.12), (0, -0.215, 1.36), 0.045, "metal", n=12)
    for z in (1.14, 1.24, 1.34):
        cyl(p, (0, -0.215, z - 0.014), (0, -0.215, z + 0.014), 0.058, "bronze", n=12)


def build_arm(p, s):
    ctrl = [(0.245, 0.02, 1.285, 0.070), (0.315, 0.02, 1.265, 0.100), (0.370, 0.02, 1.185, 0.078),
            (0.405, 0.015, 1.100, 0.082), (0.435, 0.01, 1.000, 0.052), (0.438, 0.055, 0.940, 0.068),
            (0.425, 0.115, 0.860, 0.055), (0.410, 0.170, 0.780, 0.034)]
    path = spline(ctrl, 14)
    tube(p, [(s * q[0], q[1], q[2]) for q in path], [float(q[3]) for q in path], "skin", n=12, up=(0, 1, 0))
    wrist = V(s * 0.410, 0.170, 0.780)
    fwd = V(-s * 0.04, 0.45, -0.90).normalized()
    across = V(s * 0.45, 0.85, 0.30).normalized()
    palm = wrist + fwd * 0.085
    tube(p, [wrist - fwd * 0.01, wrist + fwd * 0.045, palm], [(0.026, 0.034), (0.026, 0.056), (0.020, 0.058)],
         "skin", n=10, e=2.8, up=across)
    for k, off in enumerate((-0.040, -0.013, 0.014, 0.041)):
        b = palm + across * off - fwd * 0.008
        length = (0.085, 0.102, 0.098, 0.074)[k]
        side = fwd.cross(across).normalized() * s
        m = b + fwd * length * 0.55 + side * 0.012
        t = m + (fwd * 0.6 + side * 0.55).normalized() * length * 0.45
        tube(p, [b, m, t], [0.016, 0.0135, 0.006], "skin", n=6, up=across)
    tb = wrist + fwd * 0.03 + across * 0.045
    tube(p, [tb, tb + fwd * 0.04 + across * 0.032, tb + fwd * 0.095 + across * 0.036], [0.023, 0.017, 0.007],
         "skin", n=6)


# --------------------------------------------------------------------------- head and mask
def build_head(p):
    tube(p, [(0, 0.05, 1.31), (0, 0.17, 1.345), (0, 0.27, 1.35)], [0.10, 0.082, 0.075], "skin", n=14, up=(0, 0, 1))
    # the face under the mask: what is left when a weakpoint kill pops it
    tube(p, [(0, 0.22, 1.36), (0, 0.27, 1.365), (0, 0.34, 1.36), (0, 0.40, 1.34)],
         [(0.070, 0.070), (0.095, 0.085), (0.082, 0.070), (0.050, 0.040)], "leather", n=14, up=(0, 0, 1))
    tube(p, [(0, 0.38, 1.318), (0, 0.50, 1.300), (0, 0.585, 1.292)],
         [(0.050, 0.030), (0.034, 0.022), (0.018, 0.012)], "leather", n=10, e=3, up=(0, 0, 1))
    tube(p, [(0, 0.30, 1.27), (0, 0.42, 1.185), (0, 0.55, 1.165)],
         [(0.070, 0.028), (0.046, 0.022), (0.020, 0.012)], "leather", n=10, e=3, up=(0, 0, 1))
    for s in (-1, 1):
        stud(p, (s * 0.066, 0.355, 1.375), (s * 0.7, 0.7, 0.1), 0.018, "ivory", h=0.012)
        for y, h, r in ((0.535, 0.062, 0.012), (0.49, 0.036, 0.009), (0.445, 0.032, 0.009)):
            x = s * (0.014 + (0.56 - y) * 0.20)
            top = 1.29 + (0.54 - y) * 0.12
            tube(p, [(x, y, top), (x, y + 0.006, top - h * 0.6), (x, y - 0.002, top - h)], [r, r * 0.7, 0.0015],
                 "ivory", n=6)
            low = 1.172 + (0.55 - y) * 0.12
            tube(p, [(x * 0.85, y - 0.02, low), (x * 0.85, y - 0.018, low + h * 0.7)], [r * 0.85, 0.0015], "ivory", n=6)
    build_mane(p)


def build_mane(p):
    # root (x, y, z), mid, tip, width. Swept up and back like flames; mirrored for x != 0.
    locks = [
        ((0.000, 0.315, 1.45), (0.000, 0.22, 1.65), (0.000, 0.00, 1.74), 0.062),
        ((0.000, 0.24, 1.45), (0.000, 0.06, 1.62), (0.000, -0.22, 1.63), 0.070),
        ((0.000, 0.17, 1.42), (0.000, -0.04, 1.50), (0.000, -0.30, 1.43), 0.065),
        ((0.060, 0.31, 1.445), (0.130, 0.20, 1.62), (0.150, -0.03, 1.665), 0.055),
        ((0.085, 0.26, 1.43), (0.190, 0.13, 1.54), (0.250, -0.08, 1.60), 0.060),
        ((0.100, 0.24, 1.37), (0.220, 0.10, 1.43), (0.300, -0.10, 1.53), 0.056),
        ((0.095, 0.23, 1.31), (0.200, 0.09, 1.31), (0.285, -0.12, 1.40), 0.050),
        ((0.050, 0.19, 1.43), (0.100, -0.02, 1.58), (0.120, -0.26, 1.55), 0.062),
        ((0.070, 0.17, 1.37), (0.140, -0.03, 1.43), (0.190, -0.27, 1.45), 0.056),
        ((0.085, 0.22, 1.28), (0.150, 0.14, 1.21), (0.230, 0.02, 1.22), 0.042),
    ]
    for k, (a, m, t, w) in enumerate(locks):
        for s in ((1,) if a[0] == 0 else (-1, 1)):
            flick = V(t[0], t[1] - 0.06, t[2] + 0.07)
            grow = lambda q: tuple(a[i] + (q[i] - a[i]) * 1.12 for i in range(3))
            path = spline([a, grow(m), grow(t), grow(tuple(flick))], 7)
            radii = [(w * 1.35 * f, w * 0.60 * f) for f in (0.75, 1.0, 1.02, 0.84, 0.60, 0.32, 0.03)]
            tube(p, [(s * q[0], q[1], q[2]) for q in path], radii, "mane", n=6, e=1.4, up=(0, 0, 1),
                 tips=[i / 6 for i in range(7)])


# y, half width, top z, bottom z, section exponent
MASK = [(0.300, 0.112, 1.440, 1.300, 2.4), (0.345, 0.128, 1.462, 1.272, 2.6), (0.400, 0.126, 1.462, 1.262, 2.8),
        (0.440, 0.104, 1.432, 1.258, 3.0), (0.468, 0.078, 1.396, 1.256, 3.0), (0.520, 0.064, 1.372, 1.262, 3.2),
        (0.580, 0.056, 1.358, 1.270, 3.2), (0.635, 0.050, 1.348, 1.278, 3.0), (0.668, 0.036, 1.332, 1.288, 2.4)]


def mask_point(y, ang, off=0.0):
    """ang: 0 = +X side, pi/2 = top of the mask section at depth y."""
    for i in range(len(MASK) - 1):
        a, b = MASK[i], MASK[i + 1]
        if a[0] <= y <= b[0]:
            u = (y - a[0]) / (b[0] - a[0])
            w, top, bot, e = [a[k] + (b[k] - a[k]) * u for k in range(1, 5)]
            break
    c, s = math.cos(ang), math.sin(ang)
    return Vector(((w + off) * math.copysign(abs(c) ** (2 / e), c), y,
                   (top + bot) / 2 + ((top - bot) / 2 + off) * math.copysign(abs(s) ** (2 / e), s)))


def mask_patch(p, y0, y1, a0, a1, s, off, thick, mat, nu=6, nv=2, width=None):
    """Raised panel on the mask surface (brow, cheek, eye rim), mirrored by s."""
    verts, faces, mats = [], [], []
    for layer in (off + thick, off - 0.006):
        for i in range(nu + 1):
            y = y0 + (y1 - y0) * i / nu
            w = width(i / nu) if width else 1.0
            mid = (a0(i / nu) + a1(i / nu)) / 2
            lo, hi = mid + (a0(i / nu) - mid) * w, mid + (a1(i / nu) - mid) * w
            for j in range(nv + 1):
                q = mask_point(y, lo + (hi - lo) * j / nv, layer)
                q.x *= s
                verts.append(q)
    step, back = nv + 1, (nu + 1) * (nv + 1)
    for layer in (0, 1):
        for i in range(nu):
            for j in range(nv):
                a = layer * back + i * step + j
                faces.append([a, a + step, a + step + 1, a + 1])
    for i in range(nu):
        for j in (0, nv):
            a = i * step + j
            faces.append([a, a + step, back + a + step, back + a])
    for j in range(nv):
        for i in (0, nu):
            a = i * step + j
            faces.append([a, a + 1, back + a + 1, back + a])
    p.add(verts, faces, [mat] * len(faces))


def build_mask(p):
    n = 20
    ys = [r[0] for r in MASK]
    ys = ys[:5] + [0.494] + ys[5:]
    loft(p, [[mask_point(y, 2 * math.pi * j / n) for j in range(n)] for y in ys], "mask", bevel=0.004)
    d = math.radians
    for s in (-1, 1):
        # brow ridge, running down into the bridge of the snout
        mask_patch(p, 0.352, 0.505, lambda u: d(40 + 20 * u), lambda u: d(66 + 20 * u), s, 0.004, 0.022, "mask",
                   nu=7, width=lambda u: 1.0 - 0.45 * u)
        # slanted almond eye: ink rim, then a smaller dark lens (gas-mask read)
        mask_patch(p, 0.372, 0.466, lambda u: d(0 + 20 * (1 - u)), lambda u: d(36 + 14 * (1 - u)), s, 0.016, 0.008,
                   "ink", width=lambda u: max(0.15, math.sin(math.pi * u) ** 0.7))
        mask_patch(p, 0.390, 0.448, lambda u: d(10 + 18 * (1 - u)), lambda u: d(28 + 14 * (1 - u)), s, 0.022, 0.006,
                   "metal", width=lambda u: max(0.2, math.sin(math.pi * u)))
        # cheek plate and snout side plate
        mask_patch(p, 0.318, 0.455, lambda u: d(-48 + 6 * u), lambda u: d(2 - 8 * u), s, 0.004, 0.014, "mask",
                   width=lambda u: 1.0 - 0.5 * u)
        mask_patch(p, 0.480, 0.628, lambda u: d(-22), lambda u: d(24 - 10 * u), s, 0.001, 0.009, "mask")
        # mouth shadow line
        mask_patch(p, 0.462, 0.640, lambda u: d(-52), lambda u: d(-38), s, 0.001, 0.003, "ink", nu=5, nv=1)
        stud(p, (s * 0.122, 0.352, 1.352), (s, 0.15, 0), 0.026, "metal", h=0.016, n=10)
        # tall ear with a dark inner face
        base, tip = V(s * 0.082, 0.345, 1.43), V(s * 0.142, 0.300, 1.755)
        pts = [base.lerp(tip, t) + V(s * 0.012 * math.sin(math.pi * t), 0, 0) for t in (0, 0.22, 0.5, 0.78, 1)]
        radii = [(0.048, 0.036), (0.050, 0.030), (0.036, 0.022), (0.019, 0.013), (0.003, 0.003)]
        tube(p, pts, radii, "mask", n=10, e=2.2, up=(0, 1, 0))
        inner = [q + V(0, r[1] * 0.80, 0) for q, r in zip(pts[1:4], radii[1:4])]
        tube(p, inner, [(0.024, 0.008), (0.018, 0.007), (0.006, 0.004)], "armor_dark", n=8, up=(0, 1, 0))
    # nose, forehead crest, lower jaw guard
    tube(p, [(0, 0.640, 1.330), (0, 0.668, 1.322), (0, 0.684, 1.312)], [(0.032, 0.022), (0.028, 0.019), (0.012, 0.009)],
         "ink", n=10, e=2.6, up=(0, 0, 1))
    tube(p, [(0, 0.330, 1.468), (0, 0.400, 1.470), (0, 0.470, 1.412), (0, 0.530, 1.378)],
         [(0.016, 0.014), (0.022, 0.016), (0.016, 0.012), (0.008, 0.007)], "mask", n=8, e=3, up=(0, 0, 1))
    tube(p, [(0, 0.345, 1.232), (0, 0.420, 1.168), (0, 0.500, 1.146), (0, 0.572, 1.150)],
         [(0.088, 0.017), (0.064, 0.019), (0.046, 0.015), (0.022, 0.010)], "mask", n=12, e=3, bevel=0.003, up=(0, 0, 1))
    for s in (-1, 1):
        tube(p, [(s * 0.104, 0.330, 1.325), (s * 0.095, 0.350, 1.235)], [(0.016, 0.024), (0.015, 0.020)], "mask",
             n=8, e=3, bevel=0.003)


# --------------------------------------------------------------------------- machine claw arm
def build_claw(p, s):
    X = lambda x, y, z: V(s * x, y, z)
    shoulder, elbow, wrist = X(0.52, -0.05, 1.38), X(0.725, -0.03, 1.145), X(0.775, 0.17, 0.745)
    # shoulder bearing and the swollen upper housing
    cyl(p, X(0.50, -0.145, 1.38), X(0.50, 0.045, 1.38), 0.082, "armor_dark", n=16, bevel=0.01)
    for y in (-0.152, 0.052):
        stud(p, X(0.50, y, 1.38), (0, 1 if y > 0 else -1, 0), 0.040, "metal", n=10)
    d = (elbow - shoulder).normalized()
    pts = [shoulder + d * t for t in (-0.035, 0.015, 0.075, 0.175, 0.215)]
    tube(p, pts, [(0.070, 0.070), (0.105, 0.098), (0.112, 0.104), (0.080, 0.078), (0.058, 0.058)], "armor", n=16,
         e=3.0, bevel=0.008)
    tube(p, [pts[2] - d * 0.012, pts[2] + d * 0.012], [(0.119, 0.111)] * 2, "armor_dark", n=16, e=3.0, bevel=0.004)
    side = d.cross(V(0, 1, 0)).normalized()
    for o in (-0.036, 0.036):
        cyl(p, shoulder + d * 0.19 + side * o, elbow + side * o, 0.018, "metal", n=10)
    # elbow block with end caps, canister standing up behind it
    cyl(p, elbow + V(0, -0.085, 0), elbow + V(0, 0.085, 0), 0.080, "armor", n=16, bevel=0.012, e=3.0)
    for y in (-1, 1):
        stud(p, elbow + V(0, y * 0.092, 0), (0, y, 0), 0.048, "armor_dark", h=0.026, n=12)
    can0, can1 = elbow + X(0.045, -0.02, 0.02), elbow + X(0.095, -0.045, 0.195)
    cd = (can1 - can0).normalized()
    cyl(p, can0, can1, 0.050, "teal", n=14, bevel=0.008)
    cyl(p, can0 + cd * 0.045, can0 + cd * 0.075, 0.058, "metal", n=14)
    cyl(p, can1, can1 + cd * 0.030, 0.036, "metal", n=12)
    cyl(p, can1 + cd * 0.030, can1 + cd * 0.065, 0.030, "bronze", n=12)
    # forearm: twin pistons into a flared hydraulic housing
    d = (wrist - elbow).normalized()
    side = d.cross(V(0, 1, 0)).normalized()
    for o in (-0.040, 0.040):
        cyl(p, elbow + d * 0.05 + side * o, elbow + d * 0.17 + side * o, 0.020, "metal", n=10)
    pts = [elbow + d * t for t in (0.135, 0.170, 0.235, 0.330, 0.400, 0.430)]
    tube(p, pts, [(0.066, 0.066), (0.095, 0.090), (0.077, 0.074), (0.092, 0.086), (0.114, 0.104), (0.092, 0.086)],
         "armor", n=16, e=2.8, bevel=0.007)
    tube(p, [elbow + d * 0.158, elbow + d * 0.190], [(0.102, 0.097)] * 2, "armor_dark", n=16, e=2.8, bevel=0.004)
    out = side if side.x * s > 0 else -side
    tube(p, [elbow + d * 0.22 + out * 0.082, elbow + d * 0.37 + out * 0.100], [(0.030, 0.014)] * 2, "armor_dark", n=8,
         e=4, bevel=0.004)
    cyl(p, elbow + d * 0.30 - out * 0.07, elbow + d * 0.30 - out * 0.17, 0.022, "metal", n=10)
    cyl(p, elbow + d * 0.30 - out * 0.17, elbow + d * 0.30 - out * 0.19, 0.030, "armor_dark", n=10)
    cyl(p, elbow + d * 0.42, elbow + d * 0.49, 0.052, "metal", n=14)
    # teal claw head: flat shield-shaped box with two studs and a raised knuckle plate
    d2 = V(s * 0.03, 0.55, -0.83).normalized()
    head = [wrist + d2 * t for t in (-0.015, 0.035, 0.120, 0.195, 0.225)]
    tube(p, head, [(0.070, 0.058), (0.118, 0.074), (0.108, 0.068), (0.084, 0.050), (0.062, 0.036)], "teal", n=16,
         e=4.0, bevel=0.008, up=(0, 1, 0.66))
    front = d2.cross(V(1, 0, 0)).normalized()
    if front.y < 0:
        front = -front
    tube(p, [wrist + d2 * 0.02 + front * 0.072, wrist + d2 * 0.09 + front * 0.080, wrist + d2 * 0.17 + front * 0.056],
         [(0.060, 0.012), (0.070, 0.014), (0.036, 0.010)], "teal", n=12, e=3.5, bevel=0.003, up=front)
    stud(p, wrist + d2 * 0.055 + front * 0.092, front, 0.030, h=0.022, n=10)
    stud(p, wrist + d2 * 0.130 + front * 0.088, front, 0.022, h=0.018, n=10)
    # two long hooked blades
    for o, tipz, tipy in ((-0.050, 0.150, 0.485), (0.050, 0.200, 0.520)):
        root = wrist + d2 * 0.19 + V(o, 0, 0)
        mid = root + V(o * 0.30, 0.135, -0.155)
        tip = V(root.x + o * 0.15, tipy, tipz)
        path = spline([tuple(root), tuple(mid), tuple(tip)], 10)
        radii = [(0.017 * f, 0.044 * f) for f in (0.85, 1.0, 1.0, 0.94, 0.85, 0.72, 0.57, 0.40, 0.22, 0.03)]
        tube(p, path, radii, "armor", n=8, e=1.5, up=(0, 1, 0.5), tips=[i / 9 for i in range(10)])
        cyl(p, root - d2 * 0.025, root + d2 * 0.025, 0.030, "metal", n=10)


# --------------------------------------------------------------------------- digitigrade leg
def build_leg(p, s):
    X = lambda x, y, z: V(s * x, y, z)
    thigh = spline([(0.145, -0.035, 0.79, 0.100), (0.200, 0.015, 0.70, 0.122), (0.248, 0.095, 0.585, 0.092),
                    (0.270, 0.150, 0.485, 0.066)], 9)
    tube(p, [X(*q[:3]) for q in thigh], [float(q[3]) for q in thigh], "leather", n=14)
    # side hip armour with its teal vent and stud
    tube(p, [X(0.250, -0.045, 0.795), X(0.300, 0.005, 0.715), X(0.312, 0.080, 0.610), X(0.310, 0.125, 0.545)],
         [(0.030, 0.062), (0.038, 0.105), (0.034, 0.085), (0.022, 0.040)], "armor_dark", n=12, e=3.2, bevel=0.006,
         up=(0, 1, 0.55))
    for k in range(4):
        z = 0.725 - k * 0.030
        tube(p, [X(0.337, -0.040 + k * 0.016, z), X(0.347, 0.045 + k * 0.016, z - 0.022)], [(0.007, 0.007)] * 2,
             "teal", n=6, e=3)
    stud(p, X(0.350, 0.095, 0.585), (s, 0.2, 0.1), 0.028, h=0.020, n=10)
    # knee cap
    tube(p, [X(0.270, 0.150, 0.555), X(0.275, 0.215, 0.505), X(0.276, 0.220, 0.440), X(0.272, 0.185, 0.405)],
         [(0.050, 0.024), (0.068, 0.034), (0.060, 0.032), (0.032, 0.018)], "armor_dark", n=12, e=3.4, bevel=0.005)
    stud(p, X(0.276, 0.248, 0.480), (0, 1, 0.1), 0.032, h=0.020, n=10)
    # reverse-bent shin guard, hock joint, cannon
    shin = [X(0.272, 0.140, 0.475), X(0.278, 0.060, 0.400), X(0.282, -0.040, 0.310), X(0.285, -0.110, 0.248)]
    tube(p, shin, [(0.052, 0.052), (0.064, 0.082), (0.052, 0.070), (0.044, 0.048)], "leather", n=12, e=3.0, bevel=0.006)
    tube(p, [q + V(0, 0.062, 0.030) for q in shin[1:3]], [(0.030, 0.016), (0.026, 0.013)], "armor_dark", n=8, e=4,
         bevel=0.003)
    cyl(p, X(0.225, -0.108, 0.245), X(0.348, -0.108, 0.245), 0.040, "metal", n=12)
    tube(p, [X(0.286, -0.108, 0.248), X(0.290, -0.055, 0.165), X(0.295, 0.005, 0.085)],
         [(0.040, 0.046), (0.044, 0.052), (0.056, 0.054)], "leather", n=12, e=3.0)
    # foot, trim strap, three teal talons and a heel spur
    tube(p, [X(0.295, -0.075, 0.052), X(0.298, 0.000, 0.063), X(0.300, 0.085, 0.050), X(0.302, 0.140, 0.036)],
         [(0.056, 0.048), (0.088, 0.060), (0.095, 0.046), (0.074, 0.032)], "leather", n=14, e=4.0, bevel=0.007,
         up=(0, 0, 1))
    tube(p, [X(0.299, 0.030, 0.066), X(0.300, 0.062, 0.058)], [(0.099, 0.059), (0.101, 0.054)], "armor", n=14, e=4,
         bevel=0.003, up=(0, 0, 1))
    for o, ln in ((-0.052, 0.105), (0.002, 0.125), (0.056, 0.100)):
        x = 0.300 + o
        tube(p, [X(x, 0.125, 0.040), X(x + o * 0.25, 0.185, 0.058), X(x + o * 0.45, 0.145 + ln, 0.036),
                 X(x + o * 0.55, 0.165 + ln, 0.002)], [(0.028, 0.030), (0.027, 0.028), (0.017, 0.018), (0.002, 0.002)],
             "teal", n=8, e=2.2, up=(0, 0, 1))
    tube(p, [X(0.295, -0.060, 0.050), X(0.295, -0.115, 0.035), X(0.295, -0.140, 0.004)], [0.024, 0.014, 0.002],
         "teal", n=6)


# --------------------------------------------------------------------------- scene assembly
def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1.0]


def paint_material(name):
    """Hand-paint look as a node recipe: cavity shade, top-down value shift, brush blotches, edge catch."""
    m = bpy.data.materials.new("id_" + name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    N = nt.nodes.new
    out = N("ShaderNodeOutputMaterial")
    emit = N("ShaderNodeEmission")
    nt.links.new(emit.outputs[0], out.inputs[0])
    m.diffuse_color = lin(COLORS[name])

    def mix(a, color, fac, mode="MIX"):
        node = N("ShaderNodeMix")
        node.data_type, node.blend_type = "RGBA", mode
        node.clamp_factor = True
        for sock, val in ((node.inputs[6], a), (node.inputs[7], color)):
            if isinstance(val, (list, tuple)):
                sock.default_value = val
            else:
                nt.links.new(val, sock)
        if isinstance(fac, float):
            node.inputs[0].default_value = fac
        else:
            nt.links.new(fac, node.inputs[0])
        return node.outputs[2]

    def remap(sock, a, b, c=0.0, d=1.0):
        node = N("ShaderNodeMapRange")
        node.clamp = True
        nt.links.new(sock, node.inputs[0])
        for i, v in ((1, a), (2, b), (3, c), (4, d)):
            node.inputs[i].default_value = v
        return node.outputs[0]

    base = lin(COLORS[name])
    if name == "ink":
        emit.inputs[0].default_value = base
        return m
    geo = N("ShaderNodeNewGeometry")
    sep = N("ShaderNodeSeparateXYZ")
    nt.links.new(geo.outputs["Position"], sep.inputs[0])
    col = mix(base, [x * 0.80 for x in base[:3]] + [1], remap(sep.outputs["Z"], 1.45, 0.2, 0.0, 0.8))
    noise = N("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 9.0
    noise.inputs["Detail"].default_value = 3.0
    nt.links.new(geo.outputs["Position"], noise.inputs["Vector"])
    warm = [min(1, base[0] * 1.30), min(1, base[1] * 1.18), base[2] * 1.05, 1]
    cool = [base[0] * 0.72, base[1] * 0.68, base[2] * 0.80, 1]
    strength = 0.35 if name == "mask" else 1.0
    col = mix(col, warm, remap(noise.outputs["Fac"], 0.55, 0.62, 0.0, 0.45 * strength))
    col = mix(col, cool, remap(noise.outputs["Fac"], 0.42, 0.35, 0.0, 0.45 * strength))
    if name == "armor":  # the concept's stippled paint
        vor = N("ShaderNodeTexVoronoi")
        vor.inputs["Scale"].default_value = 55.0
        vor.inputs["Randomness"].default_value = 0.15
        nt.links.new(geo.outputs["Position"], vor.inputs["Vector"])
        col = mix(col, [x * 0.55 for x in base[:3]] + [1], remap(vor.outputs["Distance"], 0.30, 0.22, 0.0, 0.55))
    if name in ("mane", "armor"):  # lighter toward lock / blade tips
        attr = N("ShaderNodeAttribute")
        attr.attribute_name = "tip"
        light = lin("#d8863a") if name == "mane" else lin("#e0607f")
        col = mix(col, light, remap(attr.outputs["Fac"], 0.35, 1.0, 0.0, 0.85))
    if name == "mane":  # painted strands
        wave = N("ShaderNodeTexNoise")
        wave.inputs["Scale"].default_value = 1.0
        mapping = N("ShaderNodeMapping")
        mapping.inputs["Scale"].default_value = (70.0, 8.0, 45.0)
        nt.links.new(geo.outputs["Position"], mapping.inputs["Vector"])
        nt.links.new(mapping.outputs[0], wave.inputs["Vector"])
        col = mix(col, [x * 0.5 for x in base[:3]] + [1], remap(wave.outputs["Fac"], 0.43, 0.36, 0.0, 0.6))
    ao = N("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.07
    ao.samples = 16
    shade = [base[0] * 0.38, base[1] * 0.28, base[2] * 0.38, 1]
    if name == "mask":
        shade = lin("#c9760f")  # stays inside the amber family
    col = mix(col, shade, remap(ao.outputs["AO"], 0.85, 0.35, 0.0, 0.85 if name != "mask" else 0.7))
    bev = N("ShaderNodeBevel")
    bev.inputs["Radius"].default_value = 0.010
    dot = N("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    nt.links.new(bev.outputs[0], dot.inputs[0])
    nt.links.new(geo.outputs["True Normal"], dot.inputs[1])
    if name != "skin":
        hi = [min(1, x * 1.7 + 0.04) for x in base[:3]] + [1]
        if name == "mask":
            hi = lin("#ffd072")
        col = mix(col, hi, remap(dot.outputs["Value"], 0.99, 0.90, 0.0, 0.6))
    nt.links.new(col, emit.inputs[0])
    return m


def make_object(part, mats):
    pivot = PIVOTS[part.name] * SCALE
    part.verts = [v * SCALE for v in part.verts]
    me = bpy.data.meshes.new(part.name)
    me.from_pydata([v - pivot for v in part.verts], [], part.faces)
    me.update()
    for m in mats:
        me.materials.append(m)
    me.polygons.foreach_set("material_index", part.mats)
    attr = me.attributes.new("tip", "FLOAT", "POINT")
    attr.data.foreach_set("value", part.tips)
    for poly in me.polygons:
        poly.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(50))
    ob = bpy.data.objects.new(part.name, me)
    bpy.context.collection.objects.link(ob)
    ob.location = pivot
    return ob


def select_all(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def unwrap(objs):
    select_all(objs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.0, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=0.004, margin_method="FRACTION", rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")
    for ob in objs:  # a hard edge needs a UV seam or the normal map splits there
        bm = bmesh.new()
        bm.from_mesh(ob.data)
        uv = bm.loops.layers.uv.active
        for e in bm.edges:
            if e.smooth or len(e.link_loops) != 2:
                continue
            ends = [{l.vert: l[uv].uv, l.link_loop_next.vert: l.link_loop_next[uv].uv} for l in e.link_loops]
            if all((ends[0][v] - ends[1][v]).length < 1e-5 for v in e.verts):
                e.smooth = True
        bm.to_mesh(ob.data)
        bm.free()


def image(name, colorspace):
    img = bpy.data.images.new(name, RES, RES, alpha=False)
    img.colorspace_settings.name = colorspace
    return img


def bake(objs, img, kind, mats, **kw):
    for m in mats:
        nt = m.node_tree
        node = nt.nodes.get("bake_target") or nt.nodes.new("ShaderNodeTexImage")
        node.name = "bake_target"
        node.image = img
        nt.nodes.active = node
    scene = bpy.context.scene
    scene.render.bake.use_selected_to_active = False
    for i, ob in enumerate(objs):
        select_all([ob])
        bpy.ops.object.bake(type=kind, margin=8, use_clear=(i == 0), **kw)
    print("baked", img.name)


def save(img, path):
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()


def texture_set(objs, mats):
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
        except Exception as exc:  # falls back to CPU
            print("gpu", backend, exc)
    os.makedirs(TEXDIR, exist_ok=True)
    albedo = image("jackal_claw_albedo", "sRGB")
    normal = image("jackal_claw_normal", "Non-Color")
    occl = image("jackal_claw_ao_tmp", "Non-Color")
    scene.cycles.samples = 24
    bake(objs, albedo, "EMIT", mats)
    save(albedo, os.path.join(TEXDIR, "jackal_claw_albedo.png"))
    scene.cycles.samples = 32
    bake(objs, occl, "AO", mats)
    # ids -> roughness / metallic, baked through emission
    for name, m in zip(IDS, mats):
        emit = next(n for n in m.node_tree.nodes if n.type == "EMISSION")
        for link in list(emit.inputs[0].links):
            m.node_tree.links.remove(link)
        emit.inputs[0].default_value = (0.0, ROUGH[name], METAL.get(name, 0.0), 1.0)
    orm = image("jackal_claw_orm", "Non-Color")
    scene.cycles.samples = 1
    bake(objs, orm, "EMIT", mats)
    a, o = np.empty(RES * RES * 4, np.float32), np.empty(RES * RES * 4, np.float32)
    occl.pixels.foreach_get(a)
    orm.pixels.foreach_get(o)
    o[0::4] = 0.55 + 0.45 * a[0::4]  # occlusion kept to crevices
    orm.pixels.foreach_set(o)
    save(orm, os.path.join(TEXDIR, "jackal_claw_orm.png"))
    # normal: rounded-edge normals from the bevel node on a plain BSDF
    for m in mats:
        nt = m.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        bsdf, bev = nt.nodes.new("ShaderNodeBsdfDiffuse"), nt.nodes.new("ShaderNodeBevel")
        bev.inputs["Radius"].default_value = 0.006
        bev.samples = 8
        nt.links.new(bev.outputs[0], bsdf.inputs["Normal"])
        nt.links.new(bsdf.outputs[0], out.inputs[0])
    scene.cycles.samples = 16
    bake(objs, normal, "NORMAL", mats)
    save(normal, os.path.join(TEXDIR, "jackal_claw_normal.png"))
    bpy.data.images.remove(occl)
    return albedo, normal, orm


def game_material(name, albedo, normal, orm, glow):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    def tex(img):
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        return node

    a = tex(albedo)
    nt.links.new(a.outputs[0], bsdf.inputs["Base Color"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex(normal).outputs[0], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    o = tex(orm)
    nt.links.new(o.outputs[0], sep.inputs[0])
    nt.links.new(sep.outputs[1], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs[2], bsdf.inputs["Metallic"])
    group = bpy.data.node_groups.get("glTF Material Output")
    if group is None:
        group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        group.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    g = nt.nodes.new("ShaderNodeGroup")
    g.node_tree = group
    nt.links.new(sep.outputs[0], g.inputs["Occlusion"])
    if glow:
        bsdf.inputs["Emission Color"].default_value = lin("#ffb21f")
        bsdf.inputs["Emission Strength"].default_value = 0.35
    return m


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = [paint_material(n) for n in IDS]
    parts = {n: Part(n) for n in PIVOTS}
    build_body(parts["body"])
    build_head(parts["head"])
    build_mask(parts["mask"])
    for suffix, s in (("l", -1), ("r", 1)):
        build_claw(parts["claw_" + suffix], s)
        build_leg(parts["leg_" + suffix], s)
    objs = [make_object(parts[n], mats) for n in PIVOTS]
    by_name = {o.name: o for o in objs}
    bpy.context.view_layer.update()
    for child, parent in PARENT.items():
        c, p = by_name[child], by_name[parent]
        c.parent = p
        c.matrix_parent_inverse = Matrix.Identity(4)
        c.location = (PIVOTS[child] - PIVOTS[parent]) * SCALE
    bpy.context.view_layer.update()

    total, quads, faces = 0, 0, 0
    for o in objs:
        o.data.calc_loop_triangles()
        tris = len(o.data.loop_triangles)
        total += tris
        quads += sum(1 for f in o.data.polygons if len(f.vertices) == 4)
        faces += len(o.data.polygons)
        print("PART %-7s tris=%5d faces=%5d pivot(godot)=(%.2f, %.2f, %.2f)"
              % (o.name, tris, len(o.data.polygons), PIVOTS[o.name].x * SCALE, PIVOTS[o.name].z * SCALE, -PIVOTS[o.name].y * SCALE))
    ngons, open_edges = 0, 0
    for o in objs:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        ngons += sum(1 for f in bm.faces if len(f.verts) > 4)
        open_edges += sum(1 for e in bm.edges if not e.is_manifold)
        bm.free()
    print("TOTAL hygiene ngons=%d non_manifold_edges=%d" % (ngons, open_edges))
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    print("TOTAL tris=%d quads=%.1f%% size x=%.2f y=%.2f z=%.2f zmin=%.3f zmax=%.3f"
          % (total, 100 * quads / faces, hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], lo[2], hi[2]))

    if NOBAKE:
        for name, m in zip(IDS, mats):
            m.node_tree.nodes.clear()
            out = m.node_tree.nodes.new("ShaderNodeOutputMaterial")
            bsdf = m.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
            bsdf.inputs["Base Color"].default_value = lin(COLORS[name])
            m.node_tree.links.new(bsdf.outputs[0], out.inputs[0])
    else:
        unwrap(objs)
        albedo, normal, orm = texture_set(objs, mats)
        body_mat = game_material("jackal_claw", albedo, normal, orm, False)
        mask_mat = game_material("jackal_mask", albedo, normal, orm, True)
        for o in objs:
            glow = [o.name == "mask" and f.material_index == IDS.index("mask") for f in o.data.polygons]
            o.data.materials.clear()
            o.data.materials.append(body_mat)
            if any(glow):
                o.data.materials.append(mask_mat)
            o.data.polygons.foreach_set("material_index", [int(g) for g in glow])
        for m in mats:
            bpy.data.materials.remove(m)

    os.makedirs(os.path.dirname(BLEND), exist_ok=True)
    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    if not NOBAKE:
        bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
        bpy.ops.file.make_paths_relative()
        bpy.ops.wm.save_mainfile(compress=True)
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_yup=True, export_apply=True,
                              export_attributes=False)
    print("EXPORTED", GLB, os.path.getsize(GLB))


try:
    main()
except Exception:
    import traceback
    traceback.print_exc(file=sys.stdout)
    sys.stdout.flush()
    raise
