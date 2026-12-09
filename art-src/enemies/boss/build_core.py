"""Builds the final boss's Core (#561): a reactor heart on a stepped plinth, four armour petals, three vent valves, an eye-like iris.

Made FROM the Claw's builders (loft / tube / bake / export), like the Herald: this script loads
`../jackal_pouncer/claw_builders_legacy.py` (minus its main) and swaps palette, pivots and parts.
Rigid parts, NO skeleton, pivots at the hinges:
  body > petal_0..3, valve_0..2, valve_0..2_broken (hidden by default), iris > iris_lid_up, iris_lid_down
Run: `node scripts/agent-tools.mjs blender` with .swarm/blender.json { "script": "art-src/enemies/boss/build_core.py" }.
`-- --nobake` (or .swarm/nobake) = fast geometry-only pass. Blender space: Z up, the Core faces +Y (Godot -Z).
Petals sit on the diagonals (PETAL_AZ), so the front slit shows the iris. 8 m tall, origin at the plinth base centre.
Only the valve vents and the iris lens are amber (#ffb21f, the weakpoint); no cyan, rage red or acid green anywhere.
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
paint_src = paint_src.replace('"mask"', '"amber"').replace("1.45, 0.2, 0.0, 0.8", "7.5, 0.5, 0.0, 0.6")
paint_src = paint_src.replace('["Distance"].default_value = 0.07', '["Distance"].default_value = 0.30')
paint_src = paint_src.replace('inputs["Radius"].default_value = 0.010', 'inputs["Radius"].default_value = 0.03')
paint_src = paint_src.replace('inputs["Scale"].default_value = 9.0', 'inputs["Scale"].default_value = 3.0')
tail_src = tail_src.replace('inputs["Radius"].default_value = 0.006', 'inputs["Radius"].default_value = 0.02')
SRC = head_src + "def paint_material" + paint_src + "def make_object" + tail_src
SRC = SRC.replace("jackal_claw", "core")
ns = {"__file__": os.path.join(HERE, "build_core.py"), "__name__": "claw_builders"}
exec(compile(SRC, "build_jackal_claw.py(as core)", "exec"), ns)
ns["BLEND"] = os.path.join(HERE, "core.blend")
ns["TEXDIR"] = os.path.join(HERE, "core_textures")
ns["GLB"] = os.path.join(ROOT, "game", "art", "enemies", "boss", "core.glb")

V, Part, loft, tube, cyl, superellipse = (ns[k] for k in ("V", "Part", "loft", "tube", "cyl", "superellipse"))

# ---------------------------------------------------------------- palette (sRGB): steel / gunmetal / teal-grey / charcoal (no red or copper: those read as rage/amber)
COLORS = {
    "tan": "#9aa2a6", "crimson": "#4a545c", "teal": "#2f393b", "maroon": "#1c2024",
    "coral": "#6f7c86", "metal": "#34393d", "rust": "#555c60", "bronze": "#7d8082", "amber": "#ffb21f",
}
ROUGH = {"tan": 0.85, "crimson": 0.7, "teal": 0.65, "maroon": 0.8, "coral": 0.7, "metal": 0.5, "rust": 0.8,
         "bronze": 0.5, "amber": 0.5}
METAL = {"teal": 0.15, "metal": 0.2, "bronze": 0.2, "rust": 0.1}
ns["COLORS"], ns["ROUGH"], ns["METAL"] = COLORS, ROUGH, METAL
ns["IDS"] = IDS = list(COLORS)
ns["SCALE"] = SCALE = 1.0

C = V(0.0, 0.0, 4.6)       # heart centre
RH = 1.70                  # heart radius
RP = 2.15                  # petal shell radius
PETAL_AZ = [math.radians(a) for a in (45, 135, 225, 315)]
VALVE_AZ = [math.radians(a) for a in (90, 210, 330)]
VALVE_R, VALVE_Z = 1.05, 6.75
LID_R = 0.92
PETAL_HINGE_POL = math.radians(128)


def petal_pivot(k):
    a = PETAL_AZ[k]
    rho = RP * math.sin(PETAL_HINGE_POL)
    return V(rho * math.cos(a), rho * math.sin(a), C.z + RP * math.cos(PETAL_HINGE_POL))


def valve_pivot(k):
    a = VALVE_AZ[k]
    return V(VALVE_R * math.cos(a), VALVE_R * math.sin(a), VALVE_Z)


PIVOTS = {"body": V(0, 0, 0)}
PARENT = {}
for k in range(4):
    PIVOTS["petal_%d" % k] = petal_pivot(k)
    PARENT["petal_%d" % k] = "body"
for k in range(3):
    PIVOTS["valve_%d" % k] = valve_pivot(k)
    PIVOTS["valve_%d_broken" % k] = valve_pivot(k)
    PARENT["valve_%d" % k] = PARENT["valve_%d_broken" % k] = "body"
PIVOTS["iris"] = V(0.0, 1.50, C.z)
PIVOTS["iris_lid_up"] = V(0.0, 1.62, C.z + LID_R)
PIVOTS["iris_lid_down"] = V(0.0, 1.62, C.z - LID_R)
PARENT.update({"iris": "body", "iris_lid_up": "iris", "iris_lid_down": "iris"})
ns["PIVOTS"] = PIVOTS


def torus(part, c, r, rt, mat, n=24, plane="xy", nt=6):
    """Closed ring tube of radius rt around a circle (radius r) in the XY plane (axis Z) or the XZ plane (axis Y)."""
    axis = V(0, 0, 1) if plane == "xy" else V(0, 1, 0)
    rings = []
    for i in range(n):
        t = 2 * math.pi * i / n
        if plane == "xy":
            radial = V(math.cos(t), math.sin(t), 0)
        else:
            radial = V(math.cos(t), 0, math.sin(t))
        p = c + radial * r
        rings.append([p + radial * u + axis * v for u, v in superellipse(nt, rt, rt, 2.0)])
    rings.append(rings[0])
    loft(part, rings, mat, caps=False)


def revolve(part, prof, n, mat, cap=True, axis="z", centre=V(0, 0, 0)):
    """prof: list of (radius, height) along `axis`. mat: name or f(i, j)."""
    rings = []
    for r, h in prof:
        ring = []
        for j in range(n):
            t = 2 * math.pi * (j + 0.5) / n
            a, b = r * math.cos(t), r * math.sin(t)
            ring.append(centre + (V(a, b, h) if axis == "z" else V(a, h, b)))
        rings.append(ring)
    loft(part, rings, mat, caps=cap)


# ---------------------------------------------------------------- body: plinth, heart, crown
def build_body(p):
    steps = [(3.30, 0.00), (3.30, 0.45), (3.00, 0.50), (3.00, 1.05), (2.55, 1.10), (2.55, 1.70), (2.05, 1.75), (2.05, 2.30)]
    tube(p, [V(0, 0, z) for _, z in steps], [r for r, _ in steps], "teal", n=24, e=2.6, up=(0, 1, 0))
    tube(p, [V(0, 0, 0.47), V(0, 0, 0.58)], [3.34, 3.34], "tan", n=24, e=2.6)
    tube(p, [V(0, 0, 1.12), V(0, 0, 1.24)], [3.04, 3.04], "tan", n=24, e=2.6)
    tube(p, [V(0, 0, 2.32), V(0, 0, 2.52)], [2.12, 2.12], "crimson", n=24, e=2.6)
    tube(p, [V(0, 0, 2.50), V(0, 0, 2.85), V(0, 0, 3.05)], [1.55, 1.25, 1.00], "metal", n=24, e=2.2)
    for i in range(8):  # buttress ribs
        a = 2 * math.pi * (i + 0.5) / 8
        ca, sa = math.cos(a), math.sin(a)
        tube(p, [V(2.75 * ca, 2.75 * sa, 0.55), V(2.05 * ca, 2.05 * sa, 1.80), V(1.58 * ca, 1.58 * sa, 2.55)],
             [(0.22, 0.30), (0.17, 0.26), (0.14, 0.24)], "crimson", n=8, e=3.0, up=(0, 0, 1))
    for i in range(4):  # coolant risers
        a = math.radians(90 * i)
        ca, sa = math.cos(a), math.sin(a)
        tube(p, [V(2.62 * ca, 2.62 * sa, 1.20), V(2.62 * ca, 2.62 * sa, 1.75)], [0.13, 0.13], "bronze", n=10)
    # heart sphere shell, coral belt at the equator
    lats = [math.radians(a) for a in (4, 18, 34, 52, 70, 90, 110, 128, 146, 162, 176)]
    n = 28
    rings = []
    for th in lats:
        r = RH * math.sin(th)
        rings.append([V(r * math.cos(2 * math.pi * (j + 0.5) / n), r * math.sin(2 * math.pi * (j + 0.5) / n),
                        C.z + RH * math.cos(th)) for j in range(n)])
    loft(p, rings, lambda i, j: ("coral" if (j // 2) % 2 == 0 else "crimson") if i in (4, 5) else "crimson")
    for z, r in ((C.z + 1.12, 1.43), (C.z - 1.12, 1.43)):
        torus(p, V(0, 0, z), r, 0.07, "metal", n=24)
    torus(p, V(0, 0, C.z), RH + 0.06, 0.10, "tan", n=28)
    for k in range(4):  # hinge pins and brackets
        a = PETAL_AZ[k]
        pv = petal_pivot(k)
        tang = V(-math.sin(a), math.cos(a), 0)
        cyl(p, pv - tang * 0.52, pv + tang * 0.52, 0.11, "metal", n=10, bevel=0.0)
        low = V(1.45 * math.cos(a), 1.45 * math.sin(a), 2.70)
        tube(p, [low, pv - V(0, 0, 0.08)], [(0.20, 0.34), (0.15, 0.28)], "rust", n=8, e=3.0, up=(0, 0, 1))
    # crown manifold and valve feeds
    tube(p, [V(0, 0, 6.15), V(0, 0, 6.35), V(0, 0, 6.55), V(0, 0, 6.72)], [0.62, 1.00, 1.06, 0.92], "teal", n=24, e=2.2)
    tube(p, [V(0, 0, 6.40), V(0, 0, 6.48)], [1.12, 1.12], "rust", n=24, e=2.2)
    for k in range(3):
        a = VALVE_AZ[k]
        base = valve_pivot(k)
        mid = V(0.50 * math.cos(a), 0.50 * math.sin(a), 6.62)
        tube(p, [V(0.15 * math.cos(a), 0.15 * math.sin(a), 6.55), mid, base - V(0, 0, 0.02)], [0.20, 0.17, 0.15],
             "bronze", n=8)
    # iris socket
    torus(p, V(0, 1.52, C.z), 0.84, 0.10, "metal", n=24, plane="xz")
    torus(p, V(0, 1.58, C.z), 0.94, 0.07, "tan", n=24, plane="xz")
    for i in range(8):
        a = 2 * math.pi * (i + 0.5) / 8
        c = V(0.94 * math.cos(a), 1.50, C.z + 0.94 * math.sin(a))
        tube(p, [c, c + V(0, 0.07, 0), c + V(0, 0.12, 0)], [0.07, 0.07, 0.04], "bronze", n=6)


def build_petal(p, k):
    az = PETAL_AZ[k]
    nu, nv = 12, 25
    th0, th1 = math.radians(38), PETAL_HINGE_POL
    thick = 0.20
    pv = petal_pivot(k)

    def surf(u, v, off):  # u -1..1 across, v 0..1 top to hinge, off = radial offset
        pol = th0 + (th1 - th0) * v
        s = math.sin(math.pi * (0.04 + 0.92 * v ** 0.9))
        hw = math.radians(37) * max(s, 0.05) ** 0.55
        a = az + u * hw
        r = RP + off + 0.045 * ((v * 5) % 1.0) + 0.06 * math.exp(-(u / 0.22) ** 2) * (1 - 0.4 * v)
        return V(r * math.sin(pol) * math.cos(a), r * math.sin(pol) * math.sin(a), C.z + r * math.cos(pol))

    verts, faces, mats = [], [], []
    ix = lambda side, i, j: side * (nu + 1) * (nv + 1) + i * (nv + 1) + j
    for side, off in ((0, thick * 0.5), (1, -thick * 0.5)):
        for i in range(nu + 1):
            for j in range(nv + 1):
                verts.append(surf(-1 + 2 * i / nu, j / nv, off))
    for i in range(nu):
        for j in range(nv):
            faces.append([ix(0, i, j), ix(0, i, j + 1), ix(0, i + 1, j + 1), ix(0, i + 1, j)])
            mats.append("rust" if j % 5 == 0 else ("coral" if i in (nu // 2 - 1, nu // 2) else "crimson"))
            faces.append([ix(1, i, j), ix(1, i + 1, j), ix(1, i + 1, j + 1), ix(1, i, j + 1)])
            mats.append("maroon")
    for i in range(nu):
        for j in (0, nv):
            a, b = (ix(0, i, j), ix(0, i + 1, j)), (ix(1, i + 1, j), ix(1, i, j))
            faces.append([a[0], a[1], b[0], b[1]] if j == 0 else [a[1], a[0], b[1], b[0]])
            mats.append("metal")
    for j in range(nv):
        for i in (0, nu):
            a, b = (ix(0, i, j), ix(0, i, j + 1)), (ix(1, i, j + 1), ix(1, i, j))
            faces.append([a[0], a[1], b[0], b[1]] if i == 0 else [a[1], a[0], b[1], b[0]])
            mats.append("metal")
    p.add(verts, faces, mats)
    for j in (4, 9, 14, 19):  # rivets along the midrib
        pt = surf(0.0, j / nv, 0.11)
        ns["stud"](p, pt, (pt - C).normalized(), 0.06, "bronze", 0.05, 6)
    tang = V(-math.sin(az), math.cos(az), 0)
    cyl(p, pv - tang * 0.30, pv + tang * 0.30, 0.17, "bronze", n=10, bevel=0.0)


def build_valve(p, k, broken=False):
    a = VALVE_AZ[k]
    b = valve_pivot(k)
    up = V(0, 0, 1)
    out = V(math.cos(a), math.sin(a), 0)
    tan = V(-math.sin(a), math.cos(a), 0)
    cyl(p, b - up * 0.04, b + up * 0.16, 0.52, "metal", n=16, bevel=0.0)
    for i in range(6):
        t = 2 * math.pi * (i + 0.5) / 6
        c = b + up * 0.16 + (out * math.cos(t) + tan * math.sin(t)) * 0.42
        tube(p, [c, c + up * 0.05, c + up * 0.09], [0.06, 0.06, 0.04], "bronze", n=6)
    if not broken:
        tube(p, [b + up * 0.16, b + up * 0.55, b + up * 0.95], [0.36, 0.34, 0.30], "teal", n=16, e=2.2)
        tube(p, [b + up * 0.44, b + up * 0.52], [0.40, 0.40], "rust", n=16, e=2.2)
        stem0 = b + up * 0.66
        cyl(p, stem0, stem0 + out * 0.50, 0.05, "metal", n=8, bevel=0.0)
        hw_c = stem0 + out * 0.52
        rings = []
        for i in range(16):
            t = 2 * math.pi * i / 16
            radial = tan * math.cos(t) + up * math.sin(t)
            pc = hw_c + radial * 0.30
            rings.append([pc + radial * u + out * v for u, v in superellipse(6, 0.035, 0.035, 2.0)])
        rings.append(rings[0])
        loft(p, rings, "bronze", caps=False)
        for d in (tan, up):
            cyl(p, hw_c - d * 0.28, hw_c + d * 0.28, 0.022, "bronze", n=6, bevel=0.0)
        base = b + up * 0.95  # vent nozzle: black outside, amber lip and inside
        prof_out = [(0.30, 0.00), (0.34, 0.08), (0.42, 0.20), (0.52, 0.34), (0.56, 0.42)]
        prof_in = [(0.50, 0.40), (0.40, 0.30), (0.28, 0.20), (0.16, 0.12), (0.08, 0.08)]
        no = len(prof_out)
        revolve(p, prof_out + prof_in, 16, lambda i, j: "amber" if i >= no - 1 else ("rust" if i == 1 else "maroon"),
                centre=base)
    else:  # snapped: short barrel with a torn rim, the nozzle hanging off its stem, amber only inside the nozzle
        tube(p, [b + up * 0.16, b + up * 0.40, b + up * 0.55], [0.36, 0.34, 0.32], "teal", n=16, e=2.2)
        tube(p, [b + up * 0.54, b + up * 0.58], [0.33, 0.33], "rust", n=16, e=2.2)
        cyl(p, b + up * 0.50, b + up * 0.50 + out * 0.40, 0.05, "metal", n=8, bevel=0.0)
        c0 = b + up * 0.50 + out * 0.42
        axis = (out * 0.5 + up * -0.85).normalized()
        sd = axis.cross(tan).normalized()
        prof = [(0.32, 0.0), (0.38, 0.12), (0.46, 0.26), (0.50, 0.34), (0.44, 0.32), (0.32, 0.22), (0.18, 0.12), (0.08, 0.06)]
        rings = [[c0 + axis * h + (tan * math.cos(t) + sd * math.sin(t)) * r
                  for t in [2 * math.pi * (j + 0.5) / 12 for j in range(12)]] for r, h in prof]
        loft(p, rings, lambda i, j: "amber" if i >= 3 else ("rust" if i == 1 else "maroon"))


def build_iris(p):
    """Lens: amber dish with a dark pupil, set in the socket. Faces +Y."""
    prof = [(0.70, 1.46), (0.70, 1.58), (0.62, 1.69), (0.46, 1.76), (0.26, 1.80), (0.07, 1.82)]
    revolve(p, prof, 24, lambda i, j: "amber", axis="y", centre=V(0, 0, C.z))
    for i in range(8):  # eight leaf spokes
        a = 2 * math.pi * (i + 0.5) / 8
        d = V(math.cos(a), 0, math.sin(a))
        tube(p, [V(0, 1.82, C.z) + d * 0.10, V(0, 1.73, C.z) + d * 0.42, V(0, 1.58, C.z) + d * 0.68],
             [0.030, 0.034, 0.036], "maroon", n=6)
    revolve(p, [(0.17, 1.80), (0.17, 1.835), (0.09, 1.845)], 12, lambda i, j: "maroon", axis="y", centre=V(0, 0, C.z))


def build_lid(p, up_lid):
    sgn = 1 if up_lid else -1
    nu, nv = 10, 8
    th = 0.11
    pv = PIVOTS["iris_lid_up" if up_lid else "iris_lid_down"]
    R = LID_R

    def surf(u, v, off):  # v 0 at the hinge edge, 1 at the meeting line (z = C.z)
        z = C.z + sgn * R * (1 - v)
        w = max(R * math.sqrt(max(1 - (1 - v) ** 2, 0.0)), 0.02)
        x = u * w
        rr = math.hypot(x, z - C.z)
        return V(x, 1.56 + 0.34 * max(1 - (rr / R) ** 2, 0.0) + off, z)

    verts, faces, mats = [], [], []
    ix = lambda side, i, j: side * (nu + 1) * (nv + 1) + i * (nv + 1) + j
    for side, off in ((0, th * 0.5), (1, -th * 0.5)):
        for i in range(nu + 1):
            for j in range(nv + 1):
                verts.append(surf(-1 + 2 * i / nu, j / nv, off))
    for i in range(nu):
        for j in range(nv):
            f0 = [ix(0, i, j), ix(0, i + 1, j), ix(0, i + 1, j + 1), ix(0, i, j + 1)]
            f1 = [ix(1, i, j), ix(1, i, j + 1), ix(1, i + 1, j + 1), ix(1, i + 1, j)]
            if not up_lid:
                f0, f1 = f0[::-1], f1[::-1]
            faces += [f0, f1]
            mats += ["tan" if j >= nv - 2 else ("crimson" if (i + j) % 4 else "coral"), "maroon"]
    for i in range(nu):
        for j in (0, nv):
            f = [ix(0, i, j), ix(0, i + 1, j), ix(1, i + 1, j), ix(1, i, j)]
            faces.append(f if (j == 0) == up_lid else f[::-1])
            mats.append("metal")
    for j in range(nv):
        for i in (0, nu):
            f = [ix(0, i, j), ix(0, i, j + 1), ix(1, i, j + 1), ix(1, i, j)]
            faces.append(f if (i == 0) == up_lid else f[::-1])
            mats.append("metal")
    p.add(verts, faces, mats)
    cyl(p, pv + V(-0.40, 0.0, 0.0), pv + V(0.40, 0.0, 0.0), 0.07, "bronze", n=8, bevel=0.0)


def make_all():
    parts = {n: Part(n) for n in PIVOTS}
    build_body(parts["body"])
    for k in range(4):
        build_petal(parts["petal_%d" % k], k)
    for k in range(3):
        build_valve(parts["valve_%d" % k], k)
        build_valve(parts["valve_%d_broken" % k], k, broken=True)
    build_iris(parts["iris"])
    build_lid(parts["iris_lid_up"], True)
    build_lid(parts["iris_lid_down"], False)
    return parts


def preview(by_name):
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "TEXTURE"
    sc.render.resolution_x, sc.render.resolution_y = 800, 900
    sc.world = bpy.data.worlds.new("w")
    sc.world.color = (0.55, 0.55, 0.55)
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    bpy.context.collection.objects.link(cam)
    sc.camera = cam
    cam.data.lens = 50
    petals = ("petal_0", "petal_1", "petal_2", "petal_3")
    shots = {"front": (0, 22.0, 4.0, ()), "q34": (40, 22.0, 4.0, ()), "nopetals": (25, 18.0, 4.0, petals),
             "iris": (0, 9.0, 4.6, petals + ("iris_lid_up", "iris_lid_down"))}
    for name, (az, dist, tz, hide) in shots.items():
        a = math.radians(az)
        cam.location = (math.sin(a) * dist, math.cos(a) * dist, tz + 0.5)
        cam.rotation_euler = (Vector((0, 0, tz)) - cam.location).to_track_quat("-Z", "Y").to_euler()
        for o in by_name.values():
            o.hide_render = o.name.endswith("_broken") or o.name in hide
        sc.render.filepath = os.path.join(ROOT, ".swarm", "core_%s.png" % name)
        bpy.ops.render.render(write_still=True)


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
    shown = [o for o in objs if not o.name.endswith("_broken")]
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
        print("PART %-18s tris=%5d faces=%5d amber_faces=%4d" % (o.name, tris, len(o.data.polygons), amber))
        want = o.name.startswith(("valve", "iris")) and not o.name.startswith("iris_lid")
        assert (amber > 0) == want, "amber only on valves and the iris lens: " + o.name
    pts = [o.matrix_world @ v.co for o in shown for v in o.data.vertices]
    lo = [min(q[i] for q in pts) for i in range(3)]
    hi = [max(q[i] for q in pts) for i in range(3)]
    print("TOTAL hygiene ngons=%d non_manifold_edges=%d" % (ngons, open_edges))
    print("TOTAL (shown, without broken valves) tris=%d quads=%.1f%% size x=%.2f y=%.2f z=%.2f zmin=%.3f zmax=%.3f"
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
        body_mat = ns["game_material"]("core", albedo, normal, orm, False)
        glow_mat = ns["game_material"]("core_glow", albedo, normal, orm, True)
        for o in objs:
            glow = [f.material_index == amber_i for f in o.data.polygons]
            o.data.materials.clear()
            o.data.materials.append(body_mat)
            if any(glow):
                o.data.materials.append(glow_mat)
            o.data.polygons.foreach_set("material_index", [int(g) for g in glow])
        for m in mats:
            bpy.data.materials.remove(m)

    if "--preview" in sys.argv or os.path.exists(os.path.join(ROOT, ".swarm", "preview")):
        preview(by_name)
    for o in objs:
        if o.name.endswith("_broken"):
            o.hide_viewport = True
            o.hide_render = True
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
