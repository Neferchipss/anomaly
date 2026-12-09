"""Builds the Scrap Kite (air enemy): hinged junk carrion bird with a slung lift core. Quad cage, UVs, 2K texture set, .blend, .glb.

Run from the repo root with `node scripts/agent-tools.mjs blender` (.swarm/blender.json points at this script),
or `blender -b --factory-startup --python <this file>`. Add `-- --nobake` (or create .swarm/nobake) for a fast geometry-only pass.

Blender space: Z up, the Kite faces +Y (Godot -Z), wings spread along X (`*_l_*` on -X). Origin = body centre.
Ten rigid parts, pivots at the joints; no skeleton. `lift_core` is the only amber area.
"""
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
BLEND = os.path.join(ROOT, "art-src", "enemies", "scrap_kite", "scrap_kite.blend")
TEXDIR = os.path.join(ROOT, "art-src", "enemies", "scrap_kite", "textures")
GLB = os.path.join(ROOT, "game", "art", "enemies", "scrap_kite", "scrap_kite.glb")
NOBAKE = "--nobake" in sys.argv or os.path.exists(os.path.join(ROOT, ".swarm", "nobake"))
RES = 2048
SCALE = 1.0

# Colour IDs (sRGB). `core` is the only amber; no cyan / rage red / acid green anywhere.
COLORS = {"sail": "#312b2d", "patch": "#4b4244", "bone": "#d8cfc0", "rust": "#956544",
          "metal": "#2b2428", "core": "#ffb21f", "ink": "#141012"}
ROUGH = {"sail": 0.9, "patch": 0.9, "bone": 0.75, "rust": 0.8, "metal": 0.55, "core": 0.5, "ink": 0.9}
METAL = {"rust": 0.15, "metal": 0.2}
IDS = list(COLORS)

PIVOTS = {
    "body": Vector((0.0, 0.0, 0.0)),
    "head": Vector((0.0, 0.30, 0.06)),
    "wing_l_inner": Vector((-0.16, 0.10, 0.12)),
    "wing_l_outer": Vector((-0.72, 0.18, 0.20)),
    "wing_r_inner": Vector((0.16, 0.10, 0.12)),
    "wing_r_outer": Vector((0.72, 0.18, 0.20)),
    "tail": Vector((0.0, -0.38, 0.04)),
    "harpoon_winch": Vector((0.0, 0.26, -0.17)),
    "harpoon": Vector((0.0, 0.26, -0.27)),
    "lift_core": Vector((0.0, 0.05, -0.68)),
}
PARENT = {"head": "body", "wing_l_inner": "body", "wing_r_inner": "body", "wing_l_outer": "wing_l_inner",
          "wing_r_outer": "wing_r_inner", "tail": "body", "harpoon_winch": "body", "harpoon": "harpoon_winch",
          "lift_core": "body"}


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




def stud(part, centre, normal, r, mat="metal", h=0.02, n=8):
    c, d = Vector(centre), Vector(normal).normalized()
    tube(part, [c - d * h * 0.5, c + d * h * 0.5, c + d * h], [r, r, r * 0.55], mat, n=n)


# --------------------------------------------------------------------------- helpers
def lerp(a, b, t):
    return a + (b - a) * t


def notch_frac(u, notches):
    """1.0 = full chord. Each notch (centre, half_width, depth) is a ragged triangular bite."""
    f = 1.0
    for c, w, d in notches:
        f -= d * max(0.0, 1.0 - abs(u - c) / w)
    return f


def panel(part, f, nu, nv, thick, matfn):
    """Thin closed quad shell over a grid. f(u, v) -> Vector (mid surface); u across, v from edge a to edge b."""
    h = Vector((0, 0, thick * 0.5))
    verts, top, bot = [], {}, {}
    for i in range(nu + 1):
        for j in range(nv + 1):
            p = f(i / nu, j / nv)
            top[i, j] = len(verts)
            verts.append(p + h)
    for i in range(nu + 1):
        for j in range(nv + 1):
            bot[i, j] = len(verts)
            verts.append(f(i / nu, j / nv) - h)
    faces, mats = [], []
    for i in range(nu):
        for j in range(nv):
            m = matfn(i, j)
            faces.append([top[i, j], top[i + 1, j], top[i + 1, j + 1], top[i, j + 1]])
            faces.append([bot[i, j], bot[i, j + 1], bot[i + 1, j + 1], bot[i + 1, j]])
            mats += [m, m]
    for i in range(nu):
        for j, k in ((0, 0), (nv, nv - 1)):
            faces.append([top[i, j], top[i + 1, j], bot[i + 1, j], bot[i, j]])
            mats.append(matfn(i, k))
    for j in range(nv):
        for i, k in ((0, 0), (nu, nu - 1)):
            faces.append([top[i, j], top[i, j + 1], bot[i, j + 1], bot[i, j]])
            mats.append(matfn(k, j))
    part.add(verts, faces, mats)


def hoop(part, centre, r, tr, mat, plane="xy", n=18):
    """A ring (open torus-ish sweep) of radius r and tube radius tr around `centre` in a world plane."""
    c = Vector(centre)
    pts = []
    for k in range(n):
        t = 2 * math.pi * k / n * 0.97
        a, b = math.cos(t) * r, math.sin(t) * r
        pts.append(c + {"xy": Vector((a, b, 0)), "xz": Vector((a, 0, b)), "yz": Vector((0, a, b))}[plane])
    tube(part, pts, [tr] * n, mat, n=8, up={"xy": (0, 0, 1), "xz": (0, 1, 0), "yz": (1, 0, 0)}[plane])


def plate(part, centre, hx, hy, hz, mat, axis="z"):
    """Chunky rounded-box plate: a squarish sweep along `axis`."""
    c = Vector(centre)
    if axis == "z":
        tube(part, [c - V(0, 0, hz), c + V(0, 0, hz)], [(hx, hy)] * 2, mat, n=8, e=6.0, up=(0, 1, 0))
    elif axis == "x":
        tube(part, [c - V(hx, 0, 0), c + V(hx, 0, 0)], [(hy, hz)] * 2, mat, n=8, e=6.0, up=(0, 0, 1))
    else:
        tube(part, [c - V(0, hy, 0), c + V(0, hy, 0)], [(hx, hz)] * 2, mat, n=8, e=6.0, up=(0, 0, 1))


def spike(part, a, b, r, mat, n=6):
    tube(part, [Vector(a), Vector(b)], [r, r * 0.12], mat, n=n)


# --------------------------------------------------------------------------- wings
WING = {
    # lead start, lead end, trail start, trail end (x is the outward magnitude; y forward; z up)
    "inner": dict(ls=(0.16, 0.10, 0.12), le=(0.72, 0.18, 0.20), ts=(0.16, -0.32, 0.08), te=(0.72, -0.40, 0.14),
                  notches=[(0.30, 0.10, 0.34), (0.62, 0.12, 0.42), (0.88, 0.07, 0.28)], nu=18, nv=7,
                  patches=[(3, 6, 1, 4), (11, 14, 2, 6)], ribs=[0.22, 0.46, 0.70, 0.92]),
    "outer": dict(ls=(0.72, 0.18, 0.20), le=(1.25, 0.04, 0.33), ts=(0.72, -0.40, 0.14), te=(1.24, -0.12, 0.31),
                  notches=[(0.22, 0.09, 0.40), (0.50, 0.10, 0.46), (0.78, 0.09, 0.50)], nu=16, nv=7,
                  patches=[(2, 5, 2, 5), (9, 11, 1, 3)], ribs=[0.16, 0.40, 0.64, 0.88]),
}


def build_wing(p, s, kind):
    w = WING[kind]

    def X(t):
        return V(t[0] * s, t[1], t[2])

    ls, le, ts, te = X(w["ls"]), X(w["le"]), X(w["ts"]), X(w["te"])
    notches = w["notches"]

    def surf(u, v, frac=True):
        lead, trail = ls.lerp(le, u), ts.lerp(te, u)
        k = notch_frac(u, notches) if frac else 1.0
        q = lead.lerp(trail, v * k)
        q.z += 0.028 * math.sin(math.pi * min(v * k, 1.0)) * (1.0 - 0.35 * u) + 0.006 * math.sin(u * 9.0 + v * 4.0)
        return q

    patches = w["patches"]

    def matfn(i, j):
        for a, b, c, d in patches:
            if a <= i < b and c <= j < d:
                return "patch"
        return "sail"

    panel(p, surf, w["nu"], w["nv"], 0.014, matfn)
    # leading-edge bone, slightly bowed
    pts = [lerp_pt(ls, le, t / 7) + V(0, 0.018 * math.sin(math.pi * t / 7), 0.012) for t in range(8)]
    rad = [(0.032, 0.028)] * 8 if kind == "inner" else [(0.026, 0.022), (0.024, 0.02), (0.022, 0.018), (0.02, 0.016),
                                                          (0.017, 0.014), (0.014, 0.012), (0.011, 0.01), (0.008, 0.008)]
    tube(p, pts, rad, "bone", n=8, up=(0, 0, 1))
    # ribs over the sail; outer ribs poke past the ragged edge like finger bones
    for ru in w["ribs"]:
        reach = 1.16 if kind == "outer" else 0.98
        rib = []
        for t in range(6):
            q = surf(ru, t / 5 * reach * 0.86, frac=False)
            q.z += 0.014
            rib.append(q)
        tube(p, rib, [0.012, 0.011, 0.011, 0.01, 0.008, 0.005], "bone", n=6, up=(0, 0, 1))
    # joint hardware: rust hinge barrel along Y at the pivot, bolts
    piv = PIVOTS["wing_%s_%s" % ("l" if s < 0 else "r", kind)]
    cyl(p, piv + V(0, -0.06, 0), piv + V(0, 0.08, 0), 0.05, "rust", n=12)
    plate(p, piv + V(s * 0.05, 0.0, 0.0) if kind == "inner" else piv + V(s * 0.06, 0.0, 0.01), 0.05, 0.045, 0.012, "rust")
    for dy in (-0.03, 0.05):
        stud(p, piv + V(0, dy, 0.012), (0, 0, 1), 0.014, "metal", 0.015, 6)
    # junk: riveted scrap plates and a hanging chain loop on the sail
    for (u, v, hx, hy) in ((0.38, 0.45, 0.07, 0.05), (0.80, 0.32, 0.05, 0.04)):
        c = surf(u, v, frac=False) + V(0, 0, 0.018)
        plate(p, c, hx, hy, 0.007, "rust")
        for sx in (-1, 1):
            stud(p, c + V(sx * hx * 0.65, 0, 0.006), (0, 0, 1), 0.009, "metal", 0.012, 6)
    if kind == "inner":
        c = surf(0.55, 0.9)
        hoop(p, c + V(0, 0, -0.03), 0.03, 0.006, "metal", plane="yz", n=12)
    else:  # trailing tip spars: three bone spikes past the ragged edge
        for ru in (0.3, 0.55, 0.8):
            a = surf(ru, 0.95)
            b = a + V(s * 0.02, -0.14, 0.02)
            spike(p, a + V(0, 0, 0.012), b, 0.012, "bone")


def lerp_pt(a, b, t):
    return a.lerp(b, t)


# --------------------------------------------------------------------------- body, head, tail
BODY_Y = [-0.40, -0.30, -0.15, 0.0, 0.15, 0.28, 0.34]
BODY_R = [(0.04, 0.04), (0.09, 0.10), (0.13, 0.14), (0.14, 0.16), (0.12, 0.13), (0.085, 0.085), (0.05, 0.05)]


def body_r(y):
    return (float(np.interp(y, BODY_Y, [r[0] for r in BODY_R])), float(np.interp(y, BODY_Y, [r[1] for r in BODY_R])))


def build_body(p):
    pts = [V(0, y, 0) for y in BODY_Y]
    tube(p, pts, BODY_R, lambda i, j: "rust" if i in (1, 4) else "metal", n=12, e=2.6)
    # spine
    spine = [V(0, y, body_r(y)[1] + 0.012) for y in np.linspace(-0.38, 0.28, 8)]
    tube(p, spine, [0.02] * 8, "bone", n=8, up=(1, 0, 0))
    # exposed rib cage hanging under and around the torso
    for y in (-0.24, -0.12, 0.0, 0.12):
        a, b = body_r(y)
        arc = []
        for k in range(11):
            t = math.pi * (0.9 + 1.2 * k / 10)
            arc.append(V(math.cos(t) * (a + 0.028), y, math.sin(t) * (b + 0.028)))
        tube(p, arc, [0.014] * 11, "bone", n=8, up=(0, 1, 0))
    # shoulder gussets and the sling struts holding the lift core
    for s in (-1, 1):
        plate(p, V(s * 0.12, 0.10, 0.10), 0.035, 0.07, 0.03, "rust", axis="z")
        tube(p, [V(s * 0.10, 0.05, -0.12), V(s * 0.115, 0.05, -0.27), V(s * 0.10, 0.05, -0.39)],
             [0.026, 0.022, 0.026], "rust", n=8, up=(0, 1, 0))
        for z in (-0.16, -0.36):
            stud(p, V(s * 0.125, 0.05, z), (s, 0, 0), 0.016, "metal", 0.014, 6)
    plate(p, V(0, 0.05, -0.15), 0.12, 0.035, 0.012, "rust", axis="y")
    # belly plates and hanging scraps (junk look)
    plate(p, V(0, -0.02, -0.15), 0.06, 0.09, 0.01, "metal", axis="y")
    for dy, dx in ((-0.18, -0.07), (-0.26, 0.06)):
        spike(p, V(dx, dy, -0.10), V(dx * 1.4, dy - 0.05, -0.28), 0.018, "sail")


def build_head(p):
    tube(p, [V(0, 0.22, 0.08), V(0, 0.36, 0.115), V(0, 0.46, 0.115)], [0.075, 0.058, 0.058], "bone", n=10)
    tube(p, [V(0, 0.30, 0.10), V(0, 0.33, 0.108)], [0.072, 0.072], "rust", n=10)  # neck ring
    tube(p, [V(0, 0.43, 0.115), V(0, 0.52, 0.12), V(0, 0.60, 0.10)], [(0.062, 0.07), (0.078, 0.082), (0.05, 0.05)],
         "metal", n=12)
    tube(p, [V(0, 0.54, 0.10), V(0, 0.66, 0.092), V(0, 0.76, 0.068), V(0, 0.83, 0.02)],
         [(0.042, 0.05), (0.03, 0.04), (0.017, 0.024), (0.004, 0.006)], "bone", n=10)
    tube(p, [V(0, 0.54, 0.05), V(0, 0.66, 0.048), V(0, 0.75, 0.04)], [(0.03, 0.02), (0.02, 0.014), (0.005, 0.004)],
         "rust", n=8)
    for s in (-1, 1):
        stud(p, V(s * 0.072, 0.53, 0.14), (s, 0, 0), 0.02, "ink", 0.014, 8)
    for k in range(6):  # ragged scrap collar
        t = math.pi * (0.15 + 0.14 * k) + (math.pi if k > 2 else 0) * 0.0
        t = 2 * math.pi * k / 6
        c = V(0, 0.26, 0.08)
        spike(p, c + V(math.cos(t) * 0.07, 0, math.sin(t) * 0.07), c + V(math.cos(t) * 0.14, -0.11, math.sin(t) * 0.14),
              0.022, "sail")
    for dx, dz in ((0, 0.34), (-0.05, 0.28), (0.05, 0.28)):  # crest
        spike(p, V(dx * 0.4, 0.46, 0.18), V(dx, 0.34, 0.17 + dz * 0.5), 0.018, "bone")


def build_tail(p):
    base_z = 0.04
    for rot, length, dz in ((0.0, 0.40, 0.0), (0.52, 0.32, -0.012), (-0.52, 0.32, -0.012)):
        def f(u, v, rot=rot, length=length, dz=dz):
            hw = 0.05 + 0.10 * v
            x, y = (u - 0.5) * 2 * hw, -0.40 - v * length * notch_frac(u, [(0.5, 0.13, 0.28), (0.12, 0.08, 0.2), (0.88, 0.08, 0.2)])
            c, s_ = math.cos(rot), math.sin(rot)
            # rotate about the tail root (0, -0.38)
            yy = y + 0.38
            return V(x * c - yy * s_, x * s_ + yy * c - 0.38, base_z + dz + 0.012 * math.sin(math.pi * v))
        panel(p, f, 8, 5, 0.012, lambda i, j: "patch" if (i in (3, 4) and j < 3) else "sail")
        a = V(0, -0.38, base_z + dz + 0.012)
        b = V(-math.sin(rot) * (length + 0.06), -0.38 - math.cos(rot) * (length + 0.06), base_z + dz + 0.012)
        tube(p, [a, a.lerp(b, 0.5), b], [0.012, 0.01, 0.005], "bone", n=6, up=(0, 0, 1))
    cyl(p, V(-0.08, -0.40, base_z), V(0.08, -0.40, base_z), 0.035, "rust", n=12)
    plate(p, V(0, -0.45, base_z + 0.02), 0.05, 0.04, 0.008, "rust")


def build_winch(p):
    c = PIVOTS["harpoon_winch"]
    cyl(p, c + V(-0.09, 0, 0), c + V(0.09, 0, 0), 0.055, "rust", n=12)
    cyl(p, c + V(-0.075, 0, 0), c + V(0.075, 0, 0), 0.064, "metal", n=12)
    for sx in (-1, 1):
        cyl(p, c + V(sx * 0.095, 0, 0), c + V(sx * 0.108, 0, 0), 0.085, "metal", n=12)
        plate(p, c + V(sx * 0.122, 0, 0.065), 0.01, 0.04, 0.06, "rust", axis="z")
    cyl(p, c + V(0.108, 0, 0), c + V(0.17, 0, 0), 0.014, "metal", n=8)
    tube(p, [c + V(0.17, 0, 0), c + V(0.17, 0.02, 0.085)], [0.012, 0.012], "bone", n=6)
    stud(p, c + V(0.17, 0.02, 0.085), (1, 0, 0), 0.02, "rust", 0.03, 8)


def build_harpoon(p):
    z, y0, y1 = -0.27, -0.10, 0.90
    tube(p, [V(0, y0, z), V(0, y1, z)], [0.014, 0.014], "metal", n=8, up=(0, 0, 1))
    for y in (0.15, 0.45, 0.75):  # rust lashings
        tube(p, [V(0, y - 0.015, z), V(0, y + 0.015, z)], [0.021, 0.021], "rust", n=8, up=(0, 0, 1))
    tube(p, [V(0, y1 - 0.02, z), V(0, 1.12, z)], [0.036, 0.002], "metal", n=8, up=(0, 0, 1))
    for sx, sz in ((1, 0), (-1, 0), (0, 1), (0, -1)):  # four swept barbs, 0.3 m across
        tip = V(sx * 0.15 if sx else 0, 0.80, z + sz * 0.09)
        tube(p, [V(0, 0.95, z), V(sx * 0.05, 0.90, z + sz * 0.03), tip], [0.016, 0.014, 0.003], "metal", n=6, up=(0, 0, 1))
    hoop(p, V(0, y0, z), 0.03, 0.006, "rust", plane="yz", n=12)
    tube(p, [V(0, 0.26, -0.22), V(0, 0.10, -0.262), V(0, y0, z)], [0.006] * 3, "metal", n=6, up=(1, 0, 0))


def cube_sphere(part, centre, r, N, mat):
    c = Vector(centre)
    index, verts, faces = {}, [], []

    def vid(q):
        key = tuple(round(x, 4) for x in q)
        if key not in index:
            index[key] = len(verts)
            verts.append(c + Vector(q).normalized() * r)
        return index[key]

    for axis in range(3):
        for sign in (-1, 1):
            for i in range(N):
                for j in range(N):
                    quad = []
                    for di, dj in ((0, 0), (1, 0), (1, 1), (0, 1)):
                        a, b = -1 + 2 * (i + di) / N, -1 + 2 * (j + dj) / N
                        q = [0, 0, 0]
                        q[axis], q[(axis + 1) % 3], q[(axis + 2) % 3] = sign, a, b
                        quad.append(vid(q))
                    faces.append(quad)
    part.add(verts, faces, [mat] * len(faces))


def build_core(p):
    c = PIVOTS["lift_core"]
    cube_sphere(p, c, 0.30, 10, "core")
    hoop(p, c, 0.309, 0.013, "rust", plane="xy", n=22)
    hoop(p, c, 0.309, 0.013, "rust", plane="yz", n=22)
    hoop(p, c + V(0, 0, 0.12), 0.28, 0.011, "rust", plane="xy", n=20)
    cyl(p, c + V(0, 0, 0.29), c + V(0, 0, 0.34), 0.065, "rust", n=12)
    cyl(p, c + V(0, 0, -0.31), c + V(0, 0, -0.36), 0.045, "metal", n=10)


BUILD = {"body": build_body, "head": build_head, "tail": build_tail, "harpoon_winch": build_winch,
         "harpoon": build_harpoon, "lift_core": build_core}


# --------------------------------------------------------------------------- materials
def lin(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    return [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c] + [1.0]


def paint_material(name):
    """Hand-paint look as a node recipe: cavity shade, top-down shift, blotches, scratches/pits, edge catch."""
    m = bpy.data.materials.new("id_" + name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    N = nt.nodes.new
    out, emit = N("ShaderNodeOutputMaterial"), N("ShaderNodeEmission")
    nt.links.new(emit.outputs[0], out.inputs[0])
    m.diffuse_color = lin(COLORS[name])
    base = lin(COLORS[name])

    def mix(a, color, fac):
        node = N("ShaderNodeMix")
        node.data_type, node.blend_type = "RGBA", "MIX"
        node.clamp_factor = True
        for sock, val in ((node.inputs[6], a), (node.inputs[7], color)):
            if isinstance(val, (list, tuple)):
                sock.default_value = val
            else:
                nt.links.new(val, sock)
        nt.links.new(fac, node.inputs[0])
        return node.outputs[2]

    def remap(sock, a, b, c=0.0, d=1.0):
        node = N("ShaderNodeMapRange")
        node.clamp = True
        nt.links.new(sock, node.inputs[0])
        for i, v in ((1, a), (2, b), (3, c), (4, d)):
            node.inputs[i].default_value = v
        return node.outputs[0]

    if name == "ink":
        emit.inputs[0].default_value = base
        return m
    geo = N("ShaderNodeNewGeometry")
    noise = N("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 14.0
    noise.inputs["Detail"].default_value = 4.0
    nt.links.new(geo.outputs["Position"], noise.inputs["Vector"])
    strength = 0.3 if name == "core" else 1.0
    warm = [min(1, base[0] * 1.30), min(1, base[1] * 1.18), base[2] * 1.05, 1]
    cool = [base[0] * 0.70, base[1] * 0.66, base[2] * 0.78, 1]
    col = mix(base, warm, remap(noise.outputs["Fac"], 0.52, 0.62, 0.0, 0.5 * strength))
    col = mix(col, cool, remap(noise.outputs["Fac"], 0.45, 0.35, 0.0, 0.5 * strength))
    if name in ("sail", "patch"):  # stitched / torn weave: fine voronoi darkening
        vor = N("ShaderNodeTexVoronoi")
        vor.inputs["Scale"].default_value = 42.0
        nt.links.new(geo.outputs["Position"], vor.inputs["Vector"])
        col = mix(col, [x * 0.7 for x in base[:3]] + [1], remap(vor.outputs["Distance"], 0.25, 0.1, 0.0, 0.5))
    if name == "rust":  # pitted rust, darker flecks and a paler flaking tone
        vor = N("ShaderNodeTexVoronoi")
        vor.inputs["Scale"].default_value = 60.0
        vor.inputs["Randomness"].default_value = 0.9
        nt.links.new(geo.outputs["Position"], vor.inputs["Vector"])
        col = mix(col, [base[0] * 0.45, base[1] * 0.4, base[2] * 0.4, 1], remap(vor.outputs["Distance"], 0.22, 0.1, 0.0, 0.7))
    if name == "bone":  # age stains toward the joints
        col = mix(col, lin("#b9a98c"), remap(noise.outputs["Fac"], 0.55, 0.7, 0.0, 0.55))
    ao = N("ShaderNodeAmbientOcclusion")
    ao.inputs["Distance"].default_value = 0.06
    ao.samples = 16
    shade = lin("#c9760f") if name == "core" else [base[0] * 0.38, base[1] * 0.3, base[2] * 0.38, 1]
    col = mix(col, shade, remap(ao.outputs["AO"], 0.85, 0.35, 0.0, 0.7 if name == "core" else 0.85))
    if name == "core":  # darker amber toward the bottom, hot yellow-amber top (still the amber family)
        sep = N("ShaderNodeSeparateXYZ")
        nt.links.new(geo.outputs["Position"], sep.inputs[0])
        col = mix(col, lin("#ffd072"), remap(sep.outputs["Z"], -0.75, -0.45, 0.0, 0.5))
    bev = N("ShaderNodeBevel")
    bev.inputs["Radius"].default_value = 0.008
    dot = N("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    nt.links.new(bev.outputs[0], dot.inputs[0])
    nt.links.new(geo.outputs["True Normal"], dot.inputs[1])
    if name not in ("core",):
        hi = [min(1, x * 1.6 + 0.04) for x in base[:3]] + [1]
        col = mix(col, hi, remap(dot.outputs["Value"], 0.99, 0.90, 0.0, 0.55))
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
    albedo = image("scrap_kite_albedo", "sRGB")
    normal = image("scrap_kite_normal", "Non-Color")
    occl = image("scrap_kite_ao_tmp", "Non-Color")
    scene.cycles.samples = 24
    bake(objs, albedo, "EMIT", mats)
    save(albedo, os.path.join(TEXDIR, "scrap_kite_albedo.png"))
    scene.cycles.samples = 32
    bake(objs, occl, "AO", mats)
    # ids -> roughness / metallic, baked through emission
    for name, m in zip(IDS, mats):
        emit = next(n for n in m.node_tree.nodes if n.type == "EMISSION")
        for link in list(emit.inputs[0].links):
            m.node_tree.links.remove(link)
        emit.inputs[0].default_value = (0.0, ROUGH[name], METAL.get(name, 0.0), 1.0)
    orm = image("scrap_kite_orm", "Non-Color")
    scene.cycles.samples = 1
    bake(objs, orm, "EMIT", mats)
    a, o = np.empty(RES * RES * 4, np.float32), np.empty(RES * RES * 4, np.float32)
    occl.pixels.foreach_get(a)
    orm.pixels.foreach_get(o)
    o[0::4] = 0.55 + 0.45 * a[0::4]  # occlusion kept to crevices
    orm.pixels.foreach_set(o)
    save(orm, os.path.join(TEXDIR, "scrap_kite_orm.png"))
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
    save(normal, os.path.join(TEXDIR, "scrap_kite_normal.png"))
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
    for s_name, s in (("l", -1), ("r", 1)):
        for kind in ("inner", "outer"):
            build_wing(parts["wing_%s_%s" % (s_name, kind)], s, kind)
    for name, fn in BUILD.items():
        fn(parts[name])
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
        print("PART %-14s tris=%5d faces=%5d pivot(godot)=(%.2f, %.2f, %.2f)"
              % (o.name, tris, len(o.data.polygons), PIVOTS[o.name].x, PIVOTS[o.name].z, -PIVOTS[o.name].y))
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
        body_mat = game_material("scrap_kite", albedo, normal, orm, False)
        core_mat = game_material("kite_core", albedo, normal, orm, True)
        core_id = IDS.index("core")
        for o in objs:
            glow = [f.material_index == core_id for f in o.data.polygons]
            o.data.materials.clear()
            o.data.materials.append(body_mat)
            if any(glow):
                o.data.materials.append(core_mat)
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
