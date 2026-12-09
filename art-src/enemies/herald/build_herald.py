"""Builds the Herald (support enemy): a 3.5 m gaunt preacher on piston stilts, stiff bone-white tarpaulin, crown of loudspeaker horns.

Made FROM the Claw's old procedural builders (loft / tube / bake / export), like the Pouncer: this script loads
`../jackal_pouncer/claw_builders_legacy.py` (minus its main; #438 moved it there) and swaps palette, pivots and parts.
Rigid parts, NO skeleton, pivots at the joints:
  body > horn_crown, horn_crown_broken (hidden by default), tarp_l, tarp_r, tarp_front, tarp_back ; stilt_l, stilt_r
Run: `node scripts/agent-tools.mjs blender` with .swarm/blender.json { "script": "art-src/enemies/herald/build_herald.py" }.
`-- --nobake` (or .swarm/nobake) = fast geometry-only pass. Blender space: Z up, faces +Y (Godot -Z), `_l` on -X.
The inside and lip of the loudspeaker horns are the only amber (#ffb21f, the weakpoint); no cyan, rage red or acid green.
"""
import math
import os
import sys
import traceback

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))

with open(os.path.join(ROOT, "art-src", "enemies", "jackal_pouncer", "claw_builders_legacy.py"), encoding="utf8") as fh:
    SRC = fh.read()
SRC = SRC[:SRC.index("\ntry:\n    main()")]
head_src, rest = SRC.split("def paint_material", 1)
paint_src, tail_src = rest.split("def make_object", 1)
paint_src = paint_src.replace('"mask"', '"amber"').replace("1.45, 0.2, 0.0, 0.8", "3.4, 0.3, 0.0, 0.8")
SRC = head_src + "def paint_material" + paint_src + "def make_object" + tail_src
SRC = SRC.replace("jackal_claw", "herald")
ns = {"__file__": os.path.join(HERE, "build_herald.py"), "__name__": "claw_builders"}
exec(compile(SRC, "build_jackal_claw.py(as herald)", "exec"), ns)

V, Part, loft, tube, cyl, superellipse = (ns[k] for k in ("V", "Part", "loft", "tube", "cyl", "superellipse"))

# ---------------------------------------------------------------- palette (sRGB)
COLORS = {
    "tarp": "#d8cfc0", "tarp_shade": "#a79b86", "stilt": "#262124", "rust": "#956544",
    "metal": "#4a4247", "strap": "#5a4b3b", "amber": "#ffb21f",
}
ROUGH = {"tarp": 0.9, "tarp_shade": 0.95, "stilt": 0.6, "rust": 0.75, "metal": 0.5, "strap": 0.9, "amber": 0.5}
METAL = {"stilt": 0.15, "rust": 0.15, "metal": 0.2}
ns["COLORS"], ns["ROUGH"], ns["METAL"] = COLORS, ROUGH, METAL
ns["IDS"] = IDS = list(COLORS)
ns["SCALE"] = SCALE = 1.0  # real-world metres, 3.5 m tall

HIP_Z, SH_Z, HUB = 1.85, 2.86, V(0.0, 0.20, 2.95)
PIVOTS = {
    "body": V(0.0, 0.0, HIP_Z),
    "stilt_l": V(-0.20, 0.0, HIP_Z),
    "stilt_r": V(0.20, 0.0, HIP_Z),
    "horn_crown": HUB.copy(),
    "horn_crown_broken": HUB.copy(),
    "tarp_l": V(-0.42, 0.20, SH_Z),
    "tarp_r": V(0.42, 0.20, SH_Z),
    "tarp_front": V(0.0, 0.43, SH_Z),
    "tarp_back": V(0.0, -0.02, SH_Z),
}
PARENT = {k: "body" for k in PIVOTS if k.startswith(("horn_", "tarp_"))}
ns["PIVOTS"] = PIVOTS


# ---------------------------------------------------------------- helpers
def sheet(part, P, nu, nv, th, row_mat):
    """Thick stiff tarpaulin panel: P(u, v) -> point, u across, v top(0) to hem(1). Closed quad shell."""
    G = [[Vector(P(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
    verts, faces, mats = [], [], []
    ix = lambda side, i, j: side * (nu + 1) * (nv + 1) + i * (nv + 1) + j
    for side in (0, 1):
        for i in range(nu + 1):
            for j in range(nv + 1):
                a, b = G[max(i - 1, 0)][j], G[min(i + 1, nu)][j]
                c, d = G[i][max(j - 1, 0)], G[i][min(j + 1, nv)]
                n = (b - a).cross(d - c)
                n = n.normalized() if n.length > 1e-9 else V(0, 1, 0)
                verts.append(G[i][j] + n * th * (0.5 if side == 0 else -0.5))
    for i in range(nu):
        for j in range(nv):
            faces.append([ix(0, i, j), ix(0, i + 1, j), ix(0, i + 1, j + 1), ix(0, i, j + 1)])
            faces.append([ix(1, i, j + 1), ix(1, i + 1, j + 1), ix(1, i + 1, j), ix(1, i, j)])
            mats += [row_mat(j), row_mat(j)]
    for i in range(nu):
        for j in (0, nv):
            faces.append([ix(0, i, j), ix(0, i + 1, j), ix(1, i + 1, j), ix(1, i, j)])
            mats.append("tarp_shade")
    for j in range(nv):
        for i in (0, nu):
            faces.append([ix(0, i, j), ix(0, i, j + 1), ix(1, i, j + 1), ix(1, i, j)])
            mats.append("tarp_shade")
    part.add(verts, faces, mats)


def row_mat(nv, straps=(), hem=2):
    def f(j):
        if j in straps:
            return "strap"
        return "tarp_shade" if j >= nv - hem else "tarp"
    return f


def frames(pts, up):
    out = []
    up = Vector(up)
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        side = d.cross(up)
        if side.length < 1e-3:
            side = d.cross(Vector((1, 0, 0)))
        side.normalize()
        out.append((side, side.cross(d).normalized()))
    return out


def horn(part, base, d, length, R, bend=0.0, tmax=1.0, lip="amber"):
    """Loudspeaker horn: exponential flare, black outside with a rust band, amber lip and amber inside. base = throat."""
    d = Vector(d).normalized()
    r0 = 0.030
    ts_out = [0.0, 0.10, 0.20, 0.31, 0.42, 0.53, 0.64, 0.74, 0.83, 0.91, 1.0]
    ts_out = [t * tmax for t in ts_out]
    ts_in = [1.0, 0.88, 0.74, 0.60, 0.45, 0.30, 0.16, 0.05]
    ts_in = [t * tmax for t in ts_in]
    pos = lambda t: base + d * length * t + V(0, 0, -1) * bend * t * t
    rad = lambda t: r0 * (R / r0) ** (t ** 1.25)
    path = [pos(t) for t in ts_out]
    fr = frames(path + [pos(t) for t in ts_in[1:]], (0, 0, 1) if abs(d.z) < 0.9 else (0, 1, 0))
    centres = [pos(t) for t in ts_out + ts_in]
    # make the frames follow the outward path for the inner rings too
    fr_out = frames([pos(t) for t in ts_out], (0, 0, 1) if abs(d.z) < 0.9 else (0, 1, 0))
    n = 20
    rings = []
    for k, t in enumerate(ts_out):
        s, o = fr_out[k]
        r = rad(t)
        rings.append([pos(t) + s * u + o * v for u, v in superellipse(n, r, r * 0.9, 2.0)])
    last_s, last_o = fr_out[-1]
    for t in ts_in:
        r = max(rad(t) * 0.87 - 0.005, 0.012)
        rings.append([pos(t) + last_s * u + last_o * v for u, v in superellipse(n, r, r * 0.9, 2.0)])
    no = len(ts_out)

    def pick(i, j):
        if i == no - 2 or i == no - 1:
            return lip  # outer rim band and the lip
        if i >= no:
            return lip  # inside
        return "rust" if i in (4, 5) else "stilt"

    loft(part, rings, pick)
    # driver canister behind the throat and its mount
    cyl(part, base - d * 0.15, base - d * 0.01, 0.052, "metal", n=10, bevel=0.0)
    tube(part, [base - d * 0.10, base - d * 0.07], [0.062, 0.062], "rust", n=10)
    return base - d * 0.15


HORNS = [  # direction (x, y, z), length, mouth radius: mismatched on purpose; two or more mouths face every side
    ((0.00, 0.80, 0.60), 0.34, 0.215),
    ((0.94, 0.08, 0.30), 0.46, 0.235),
    ((-0.90, 0.16, 0.36), 0.40, 0.200),
    ((0.12, -0.84, 0.46), 0.36, 0.185),
    ((0.52, 0.80, 0.14), 0.32, 0.165),
]


def build_hub(p):
    cyl(p, HUB + V(0, 0, -0.02), HUB + V(0, 0, 0.17), 0.085, "metal", n=12, bevel=0.0)
    for z in (0.03, 0.13):
        tube(p, [HUB + V(0, 0, z - 0.012), HUB + V(0, 0, z + 0.012)], [0.098, 0.098], "rust", n=12)


def build_crown(p):
    build_hub(p)
    for d, L, R in HORNS:
        d = Vector(d).normalized()
        base = HUB + V(0, 0, 0.08) + d * 0.22
        back = horn(p, base, d, L, R)
        cyl(p, HUB + V(0, 0, 0.09), back, 0.016, "rust", n=8, bevel=0.0)  # strut hub -> driver


def build_crown_broken(p):
    """Same hub; two horns bent down and hanging, three torn stubs. Amber survives only inside the hanging horns."""
    build_hub(p)
    for k, (d, L, R) in enumerate(HORNS):
        d = Vector(d).normalized()
        base = HUB + V(0, 0, 0.08) + d * 0.22
        if k in (1, 3):  # hanging
            back = horn(p, base, d, L * 0.9, R, bend=0.40)
        else:  # stub: torn off about a third of the way, rim is bare rust metal
            back = horn(p, base, d, L, R, tmax=0.38, lip="rust")
        cyl(p, HUB + V(0, 0, 0.09), back, 0.016, "rust", n=8, bevel=0.0)


def tri(x):
    """Triangle wave 0..1, period 1 (ragged cuts)."""
    return abs((x % 1.0) - 0.5) * 2.0


def build_head(p):
    """Hooded, masked head pushed forward of the shoulders (hunched), under the crown."""
    hz = [2.74, 2.84, 2.96, 3.08, 3.17]
    hA = [0.15, 0.175, 0.17, 0.12, 0.04]
    hB = [0.15, 0.20, 0.19, 0.14, 0.05]
    hY = [0.30, 0.36, 0.42, 0.41, 0.36]
    rings = []
    for k, z in enumerate(hz):
        ring = []
        for u, v in superellipse(16, hA[k], hB[k], 2.4):
            ring.append(V(u, hY[k] + v, z))
        rings.append(ring)
    loft(p, rings, lambda i, j: "stilt")
    # bone mask on the face, two eye slits and a strap
    mask = [V(0, 0.55, 2.76), V(0, 0.60, 2.87), V(0, 0.61, 3.00), V(0, 0.57, 3.12)]
    tube(p, mask, [(0.10, 0.04), (0.135, 0.05), (0.13, 0.05), (0.08, 0.03)], "tarp", n=12, e=2.2, up=(0, 1, 0))
    for sx in (-1, 1):
        cyl(p, V(sx * 0.055, 0.640, 2.99), V(sx * 0.055, 0.660, 2.99), 0.026, "stilt", n=8, bevel=0.0)
    cyl(p, V(0, 0.665, 2.80), V(0, 0.675, 3.10), 0.014, "strap", n=8, bevel=0.0)
    # forward lean: collar from the shoulders to the hood
    tube(p, [V(0, 0.18, 2.86), V(0, 0.30, 2.90)], [(0.10, 0.09), (0.12, 0.11)], "rust", n=12, e=2.2)


def build_body(p):
    # hip yoke
    cyl(p, V(-0.27, 0, HIP_Z), V(0.27, 0, HIP_Z), 0.075, "metal", n=12)
    for s in (-1, 1):
        cyl(p, V(s * 0.20 + s * 0.05, 0, HIP_Z), V(s * 0.20 - s * 0.05, 0, HIP_Z), 0.10, "rust", n=12)
    # gaunt, hunched torso (under the robe) and shoulder yoke
    spine = [V(0, -0.02, 1.88), V(0, -0.01, 2.05), V(0, 0.03, 2.30), V(0, 0.10, 2.55), V(0, 0.18, 2.75), V(0, 0.22, 2.90)]
    tube(p, spine, [(0.15, 0.10), (0.14, 0.10), (0.16, 0.11), (0.20, 0.13), (0.24, 0.14), (0.20, 0.12)], "stilt",
         n=16, e=2.2, up=(0, 1, 0))
    cyl(p, V(-0.44, 0.20, SH_Z + 0.01), V(0.44, 0.20, SH_Z + 0.01), 0.05, "metal", n=12)
    for s in (-1, 1):
        cyl(p, V(s * 0.44, 0.13, SH_Z), V(s * 0.44, 0.27, SH_Z), 0.075, "rust", n=12)
    # neck column to the crown hub
    tube(p, [V(0, 0.21, SH_Z), V(0, 0.20, 2.96)], [0.085, 0.07], "metal", n=12, e=2.4)
    tube(p, [V(0, 0.20, 2.93), V(0, 0.20, 2.96)], [0.11, 0.11], "rust", n=12)
    # robe: stiff folded tarpaulin sheath, narrow at the shoulders, flaring to a ragged hem between the stilts
    zs = [2.86, 2.72, 2.48, 2.22, 1.95, 1.75, 1.62]
    A = [0.19, 0.22, 0.25, 0.31, 0.39, 0.46, 0.53]
    B = [0.12, 0.18, 0.29, 0.27, 0.27, 0.30, 0.34]
    Y = [0.34, 0.26, 0.12, 0.04, 0.0, -0.01, 0.0]
    def dense(seq, m=2):
        out = []
        for a, b in zip(seq, seq[1:]):
            out += [a + (b - a) * i / m for i in range(m)]
        return out + [seq[-1]]
    zs, A, B, Y = dense(zs), dense(A), dense(B), dense(Y)
    n = 40
    rings = []
    for k, z in enumerate(zs):
        amp = 0.015 + 0.055 * (k / (len(zs) - 1)) ** 1.4
        last = k == len(zs) - 1
        ring = []
        for j in range(n):
            th = 2 * math.pi * (j + 0.5) / n
            f = 1 + amp * math.cos(5 * th + 0.5) + 0.6 * amp * math.cos(9 * th) + 0.25 * amp * math.cos(17 * th + 1)
            zz = z - (0.17 * tri(j / n * 7 + 0.3) * (0.5 + 0.5 * tri(j / n * 2.3)) + 0.02 if last else 0.0)
            ring.append(V(A[k] * f * math.cos(th), Y[k] + B[k] * f * math.sin(th), zz))
        rings.append(ring)
    loft(p, rings, lambda i, j: "tarp_shade" if i >= len(zs) - 3 else "tarp")
    # mantle: a second, shorter layer over the shoulders with a torn edge; the hump of the hunched back
    mz = [3.00, 2.92, 2.80, 2.64, 2.50]
    mA = [0.13, 0.26, 0.37, 0.40, 0.41]
    mB = [0.12, 0.20, 0.25, 0.25, 0.24]
    mY = [0.32, 0.26, 0.15, 0.09, 0.08]
    rings = []
    for k, z in enumerate(mz):
        last = k == len(mz) - 1
        ring = []
        for j in range(32):
            th = 2 * math.pi * (j + 0.5) / 32
            f = 1 + 0.04 * math.cos(4 * th + 1.0) + 0.02 * math.cos(11 * th)
            zz = z - (0.15 * tri(j / 32 * 6 + 0.1) * (0.4 + 0.6 * tri(j / 32 * 2.7 + 0.2)) if last else 0.0)
            ring.append(V(mA[k] * f * math.cos(th), mY[k] + mB[k] * f * math.sin(th), zz))
        rings.append(ring)
    loft(p, rings, lambda i, j: "tarp_shade" if i >= 2 else "strap")
    build_head(p)
    # arms: thin and bare, reaching forward; a cable spool on each forearm
    for s in (-1, 1):
        arm = [V(s * 0.44, 0.20, SH_Z - 0.02), V(s * 0.52, 0.28, 2.45), V(s * 0.45, 0.50, 2.30), V(s * 0.38, 0.66, 2.24)]
        pts = ns["spline"]([tuple(q) for q in arm], 8)
        tube(p, [V(*q) for q in pts], [0.050, 0.046, 0.043, 0.040, 0.037, 0.034, 0.032, 0.030], "stilt", n=12)
        e = V(s * 0.50, 0.34, 2.40)
        cyl(p, e + V(s * 0.09, 0, 0), e - V(s * 0.09, 0, 0), 0.115, "metal", n=16)
        for dx in (0.095, -0.095):
            cyl(p, e + V(s * dx, 0, 0), e + V(s * (dx + 0.02 * (1 if dx > 0 else -1)), 0, 0), 0.14, "rust", n=16)
        cyl(p, V(s * 0.38, 0.66, 2.24), V(s * 0.355, 0.78, 2.20), 0.034, "rust", n=10, bevel=0.0)  # cable nozzle


def build_stilt(p, s):
    k = 1.4  # chunky: a 0.1 m rod is 3 px at 30 m
    x = s * 0.20
    H, K, A = V(x, 0, HIP_Z), V(x * 1.05, -0.30, 1.05), V(x * 1.12, 0.06, 0.21)
    lerp = lambda a, b, t: a + (b - a) * t
    cyl(p, H + V(s * 0.06, 0, 0), H - V(s * 0.06, 0, 0), 0.085 * k, "metal", n=12)  # hip ball
    tube(p, [H, lerp(H, K, 0.62)], [0.088 * k, 0.072 * k], "stilt", n=16, e=2.2)  # sleeve
    tube(p, [lerp(H, K, 0.60), lerp(H, K, 0.64)], [0.092 * k, 0.092 * k], "rust", n=12)
    tube(p, [lerp(H, K, 0.58), K], [0.040 * k, 0.044 * k], "metal", n=12)  # exposed piston rod
    cyl(p, K + V(s * 0.12, 0, 0), K - V(s * 0.12, 0, 0), 0.105 * k, "rust", n=14)  # knee
    shin = [K, lerp(K, A, 0.33), lerp(K, A, 0.66), A]
    tube(p, shin, [0.070 * k, 0.066 * k, 0.056 * k, 0.045 * k], "stilt", n=16, e=2.2)
    dirn = (A - K).normalized()
    for t in (0.30, 0.62):
        c = lerp(K, A, t)
        r = (0.078 - 0.016 * t) * k
        tube(p, [c - dirn * 0.02, c + dirn * 0.02], [r, r], "rust", n=12)
    # knee piston: a fat gas-spring in front of the bent leg, seen against the sky at 30 m
    P1 = lerp(H, K, 0.26) + V(s * 0.17, 0.15, 0)
    P2 = lerp(K, A, 0.50) + V(s * 0.17, 0.15, 0)
    Pm = lerp(P1, P2, 0.52)
    pd = (P2 - P1).normalized()
    cyl(p, P1, Pm, 0.078, "rust", n=12, bevel=0.0)
    cyl(p, Pm - pd * 0.02, P2, 0.044, "metal", n=10, bevel=0.0)
    for a, b in ((P1, lerp(H, K, 0.26)), (P2, lerp(K, A, 0.50))):  # mounts back to the leg
        cyl(p, a, b, 0.03, "rust", n=8, bevel=0.0)
    for t in (0.18, 0.40):
        c = lerp(P1, Pm, t)
        tube(p, [c - pd * 0.015, c + pd * 0.015], [0.096, 0.096], "metal", n=12)
    cyl(p, A + V(s * 0.08, 0, 0), A - V(s * 0.08, 0, 0), 0.065 * k, "rust", n=12)  # ankle
    fx = A.x
    foot = [V(fx, -0.10, 0.07), V(fx, 0.04, 0.06), V(fx, 0.19, 0.05), V(fx, 0.32, 0.035)]
    tube(p, foot, [(0.095, 0.07), (0.135, 0.06), (0.14, 0.05), (0.11, 0.035)], "stilt", n=12, e=2.8, up=(0, 0, 1))
    tube(p, [V(fx, 0.22, 0.05), V(fx, 0.33, 0.035)], [(0.145, 0.055), (0.115, 0.04)], "rust", n=12, e=2.8, up=(0, 0, 1))


RZ = [1.20, 1.62, 1.95, 2.22, 2.48, 2.72, 2.86]  # robe silhouette (bottom to top), for the layered panels
RFRONT = [0.34, 0.34, 0.27, 0.29, 0.41, 0.44, 0.46]
RBACK = [-0.34, -0.34, -0.27, -0.23, -0.17, 0.08, 0.22]


def prof(z, tab):
    import numpy as np
    return float(np.interp(z, RZ, tab))


def build_tarp(p, name):
    straps = (7, 8, 15, 16)
    nv = 22
    rm = row_mat(nv, straps, hem=2)
    H = 1.25

    def cut(u, k):
        return 0.03 + 0.14 * tri(u * k + 0.3) * (0.55 + 0.45 * tri(u * 1.7 + 0.2))

    def drop(u, v, k):
        w = max(0.0, (v - 0.7) / 0.3) ** 2
        return H * v - cut(u, k) * w

    if name in ("tarp_l", "tarp_r"):
        s = -1 if name == "tarp_l" else 1
        # cape side flap: hangs from the shoulder, bows outward and flares to a torn hem
        sheet(p, lambda u, v: V(s * (0.40 + 0.26 * v ** 1.3 + 0.07 * (2 * u - 1) ** 2 * v + 0.03 * math.sin(u * math.pi * 2.5) * v),
                                0.30 - 0.52 * u - 0.10 * v * u + 0.03 * math.sin(v * 5 + u * 4),
                                SH_Z - 0.02 - drop(u, v, 4.0)), 16, nv, 0.014, rm)
    elif name == "tarp_front":
        sheet(p, lambda u, v: V((u - 0.5) * (0.40 + 0.40 * v) + 0.03 * math.sin(u * math.pi * 3 + v * 3) * v,
                                prof(SH_Z - 0.04 - drop(u, v, 5.0) * 0.98, RFRONT) + 0.03 - 0.05 * (2 * u - 1) ** 2 * (0.4 + v),
                                SH_Z - 0.04 - drop(u, v, 5.0) * 0.98), 20, nv, 0.014, rm)
    else:
        sheet(p, lambda u, v: V((u - 0.5) * (0.46 + 0.50 * v) + 0.03 * math.sin(u * math.pi * 3.5 + v * 2) * v,
                                prof(SH_Z - 0.04 - drop(u, v, 4.5) * 1.02, RBACK) - 0.03 + 0.05 * (2 * u - 1) ** 2 * (0.4 + v),
                                SH_Z - 0.04 - drop(u, v, 4.5) * 1.02), 20, nv, 0.014, rm)


def make_all():
    parts = {n: Part(n) for n in PIVOTS}
    build_body(parts["body"])
    build_crown(parts["horn_crown"])
    build_crown_broken(parts["horn_crown_broken"])
    for suffix, s in (("l", -1), ("r", 1)):
        build_stilt(parts["stilt_" + suffix], s)
    for n in ("tarp_l", "tarp_r", "tarp_front", "tarp_back"):
        build_tarp(parts[n], n)
    return parts


def preview(by_name):
    import mathutils
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "MATERIAL" if False else "TEXTURE"
    sc.render.resolution_x, sc.render.resolution_y = 700, 900
    sc.world = bpy.data.worlds.new("w")
    sc.world.color = (0.55, 0.55, 0.55)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    bpy.context.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens = 50
    shots = {"front": (0, 9.0), "side": (90, 9.0), "q34": (40, 9.0), "crown": (30, 3.4)}
    for name, (az, dist) in shots.items():
        a = math.radians(az)
        tz = 1.75 if name != "crown" else 3.2
        cam.location = (math.sin(a) * dist, math.cos(a) * dist, tz + (0.4 if name == "crown" else 0.2))
        tgt = Vector((0, 0, tz))
        cam.rotation_euler = (tgt - cam.location).to_track_quat("-Z", "Y").to_euler()
        for o in by_name.values():
            o.hide_render = o.name == "horn_crown_broken"
        sc.render.filepath = os.path.join(ROOT, ".swarm", "herald_%s.png" % name)
        bpy.ops.render.render(write_still=True)
    by_name["horn_crown"].hide_render = True
    by_name["horn_crown_broken"].hide_render = False
    cam.location = (math.sin(0.5) * 3.4, math.cos(0.5) * 3.4, 3.6)
    cam.rotation_euler = (Vector((0, 0, 3.2)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    sc.render.filepath = os.path.join(ROOT, ".swarm", "herald_broken.png")
    bpy.ops.render.render(write_still=True)
    by_name["horn_crown"].hide_render = False


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = [ns["paint_material"](n) for n in IDS]
    parts = make_all()
    objs = [ns["make_object"](parts[n], mats) for n in PIVOTS]
    by_name = {o.name: o for o in objs}
    bpy.context.view_layer.update()
    for child, parent in PARENT.items():
        c, par = by_name[child], by_name[parent]
        c.parent = par
        c.matrix_parent_inverse = Matrix.Identity(4)
        c.location = (PIVOTS[child] - PIVOTS[parent]) * SCALE
    bpy.context.view_layer.update()

    total, quads, faces, ngons, open_edges = 0, 0, 0, 0, 0
    amber_i = IDS.index("amber")
    shown = [o for o in objs if o.name != "horn_crown_broken"]
    for o in objs:
        o.data.calc_loop_triangles()
        tris = len(o.data.loop_triangles)
        if o in shown:
            total += tris
        quads += sum(1 for f in o.data.polygons if len(f.vertices) == 4)
        faces += len(o.data.polygons)
        amber = sum(1 for f in o.data.polygons if f.material_index == amber_i)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        ngons += sum(1 for f in bm.faces if len(f.verts) > 4)
        open_edges += sum(1 for e in bm.edges if not e.is_manifold)
        bm.free()
        print("PART %-18s tris=%5d faces=%5d amber_faces=%4d pivot(godot)=(%.2f, %.2f, %.2f)"
              % (o.name, tris, len(o.data.polygons), amber, PIVOTS[o.name].x, PIVOTS[o.name].z, -PIVOTS[o.name].y))
        assert (amber > 0) == o.name.startswith("horn_crown"), "amber must be only on the crown: " + o.name
    pts = [o.matrix_world @ v.co for o in shown for v in o.data.vertices]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    print("TOTAL hygiene ngons=%d non_manifold_edges=%d" % (ngons, open_edges))
    print("TOTAL (shown, without broken crown) tris=%d quads=%.1f%% size x=%.2f y=%.2f z=%.2f zmin=%.3f zmax=%.3f"
          % (total, 100 * quads / faces, hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], lo[2], hi[2]))

    nobake = "--nobake" in sys.argv or os.path.exists(os.path.join(ROOT, ".swarm", "nobake"))
    if nobake:
        for name, m in zip(IDS, mats):
            m.node_tree.nodes.clear()
            out = m.node_tree.nodes.new("ShaderNodeOutputMaterial")
            bsdf = m.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
            bsdf.inputs["Base Color"].default_value = ns["lin"](COLORS[name])
            m.node_tree.links.new(bsdf.outputs[0], out.inputs[0])
    else:
        ns["unwrap"](objs)
        albedo, normal, orm = ns["texture_set"](objs, mats)
        body_mat = ns["game_material"]("herald", albedo, normal, orm, False)
        horn_mat = ns["game_material"]("herald_horn", albedo, normal, orm, True)
        for o in objs:
            glow = [f.material_index == amber_i for f in o.data.polygons]
            o.data.materials.clear()
            o.data.materials.append(body_mat)
            if any(glow):
                o.data.materials.append(horn_mat)
            o.data.polygons.foreach_set("material_index", [int(g) for g in glow])
        for m in mats:
            bpy.data.materials.remove(m)

    if "--preview" in sys.argv or os.path.exists(os.path.join(ROOT, ".swarm", "preview")):
        preview(by_name)
    by_name["horn_crown_broken"].hide_viewport = True
    by_name["horn_crown_broken"].hide_render = True
    blend, glb = ns["BLEND"], ns["GLB"]
    os.makedirs(os.path.dirname(blend), exist_ok=True)
    os.makedirs(os.path.dirname(glb), exist_ok=True)
    if not nobake:
        bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
        bpy.ops.file.make_paths_relative()
        bpy.ops.wm.save_mainfile(compress=True)
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", export_yup=True, export_apply=True,
                              export_attributes=False, use_visible=False)
    print("EXPORTED", glb, os.path.getsize(glb))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    sys.stdout.flush()
    raise
