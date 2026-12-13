"""Builds the opening cinematic's laboratory set (#2026): one glb per piece in game/art/cinematic/lab/glb/
and art-src/cinematic/lab/lab.blend.

    blender -b --factory-startup --python art-src/cinematic/lab/build_lab.py

All coordinates below are Godot ones (Y up, -Z away from the camera); g() converts them to Blender's Z up.
No textures: material names carry the look, game/art/cinematic/lab/lab_prop.gd maps them to the comic shader.
Every solid is bevelled or remeshed and smooth-shaded, so the inverted-hull ink line has no gaps.
"""
import math
import os
import random
import sys
import traceback

import bmesh
import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
OUT = os.path.join(ROOT, "game", "art", "cinematic", "lab", "glb")
V = Vector
TAU = math.tau


def g(p):
    return Vector((p[0], -p[2], p[1]))


def mat(name):
    return bpy.data.materials.get(name) or bpy.data.materials.new(name)


def link(name, bm, m, parent=None, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(mat(m))
    for p in me.polygons:
        p.use_smooth = smooth
    if parent:
        ob.parent = parent
    return ob


def empty(name, pos=(0, 0, 0), parent=None):
    ob = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = g(pos)
    if parent:
        ob.parent = parent
    return ob


def apply_mods(ob):
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    old = ob.data
    ob.modifiers.clear()
    ob.data = me
    bpy.data.meshes.remove(old)


def box(name, c, s, m, bevel=0.008, seg=2, rot=None, parent=None):
    """rot = (axis, degrees) in Godot axes."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=(s[0], s[2], s[1]), verts=bm.verts)
    b = min(bevel, min(s) * 0.45)
    if b > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=b, segments=seg, profile=0.6, affect="EDGES")
    if rot:
        bmesh.ops.rotate(bm, verts=bm.verts, matrix=Matrix.Rotation(math.radians(rot[1]), 3, g(rot[0])))
    bmesh.ops.translate(bm, vec=g(c), verts=bm.verts)
    return link(name, bm, m, parent)


def tube(name, pts, radii, m, sides=8, closed=False, parent=None, caps=True):
    pts = [g(p) for p in pts]
    n = len(pts)
    if not isinstance(radii, (list, tuple)):
        radii = [radii] * n
    bm = bmesh.new()
    rings = []
    prev_u = None
    for i, q in enumerate(pts):
        if closed:
            d = (pts[(i + 1) % n] - pts[i - 1]).normalized()
        else:
            d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
        ref = prev_u if prev_u else (V((0, 0, 1)) if abs(d.z) < 0.9 else V((1, 0, 0)))
        u = (ref - d * ref.dot(d)).normalized()
        prev_u = u
        v = d.cross(u)
        rings.append([bm.verts.new(q + (u * math.cos(TAU * k / sides) + v * math.sin(TAU * k / sides)) * radii[i])
                      for k in range(sides)])
    for i in range(n if closed else n - 1):
        a, b = rings[i], rings[(i + 1) % n]
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    if not closed and caps:
        for ring, d in ((rings[0], pts[0] - pts[1]), (rings[-1], pts[-1] - pts[-2])):
            r = (ring[0].co - sum((x.co for x in ring), V()) / sides).length
            centre = sum((x.co for x in ring), V()) / sides + d.normalized() * r * 0.35
            tip = bm.verts.new(centre)
            for k in range(sides):
                bm.faces.new((ring[k], ring[(k + 1) % sides], tip))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return link(name, bm, m, parent)


def cyl(name, c, r, h, m, axis=(0, 1, 0), sides=24, bevel=0.004, parent=None, r2=None):
    """Capped cylinder (or cone, r2) centred on c along a Godot axis."""
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=sides, radius1=r, radius2=r if r2 is None else r2, depth=h)
    b = min(bevel, h * 0.4, r * 0.4)
    if b > 0:
        edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.9]
        bmesh.ops.bevel(bm, geom=edges, offset=b, segments=2, profile=0.6, affect="EDGES")
    bmesh.ops.rotate(bm, verts=bm.verts, matrix=V((0, 0, 1)).rotation_difference(g(axis).normalized()).to_matrix())
    bmesh.ops.translate(bm, vec=g(c), verts=bm.verts)
    return link(name, bm, m, parent)


def arc(c, r, a0, a1, n, plane="xy"):
    out = []
    for i in range(n):
        a = math.radians(a0 + (a1 - a0) * i / (n - 1))
        if plane == "xy":
            out.append((c[0] + r * math.cos(a), c[1] + r * math.sin(a), c[2]))
        elif plane == "xz":
            out.append((c[0] + r * math.cos(a), c[1], c[2] + r * math.sin(a)))
        else:
            out.append((c[0], c[1] + r * math.sin(a), c[2] + r * math.cos(a)))
    return out


def blob(name, capsules, m, voxel, target_tris, smooth_iters=4, parent=None):
    """Organic shape: capsules [(a, b, ra, rb)] fused by voxel remesh, smoothed, decimated."""
    bm = bmesh.new()
    for a, b, ra, rb in capsules:
        a, b = g(a), g(b)
        steps = max(2, int((b - a).length / (min(ra, rb) * 0.5)) + 1)
        for i in range(steps):
            t = i / (steps - 1)
            tmp = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=ra + (rb - ra) * t)
            bmesh.ops.translate(bm, vec=a.lerp(b, t), verts=tmp["verts"])
    ob = link(name, bm, m, parent)
    r = ob.modifiers.new("r", "REMESH")
    r.mode = "VOXEL"
    r.voxel_size = voxel
    apply_mods(ob)
    s = ob.modifiers.new("s", "SMOOTH")
    s.factor = 0.6
    s.iterations = smooth_iters
    apply_mods(ob)
    tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
    if tris > target_tris:
        d = ob.modifiers.new("d", "DECIMATE")
        d.ratio = target_tris / tris
        apply_mods(ob)
    for p in ob.data.polygons:
        p.use_smooth = True
    ob.data.materials.clear()
    ob.data.materials.append(mat(m))
    return ob


def rivet(name, c, r, m):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=r)
    bmesh.ops.translate(bm, vec=g(c), verts=bm.verts)
    return link(name, bm, m)


# --------------------------------------------------------------------------- beds
BED_Y = 0.70  # mattress top


def bed_frame():
    for sx in (-0.95, 0.95):
        for sz in (-0.34, 0.34):
            tube("leg", [(sx, 0.09, sz), (sx, 0.62, sz)], 0.028, "lab_steel")
            cyl("wheel", (sx, 0.055, sz), 0.055, 0.04, "lab_black", axis=(0, 0, 1))
            box("fork", (sx, 0.105, sz), (0.05, 0.05, 0.06), "lab_steel_dark")
        tube("end_bar", [(sx, 0.25, -0.34), (sx, 0.25, 0.34)], 0.018, "lab_steel")
    for sz in (-0.36, 0.36):
        box("rail", (0, 0.60, sz), (2.0, 0.06, 0.035), "lab_steel")
        tube("low_bar", [(-0.95, 0.25, sz * 0.94), (0.95, 0.25, sz * 0.94)], 0.014, "lab_steel_dark")
    box("deck", (0, 0.615, 0), (1.96, 0.025, 0.70), "lab_steel_dark")
    box("mattress", (0, BED_Y - 0.035, 0), (1.94, 0.075, 0.70), "lab_mattress", bevel=0.028, seg=3)
    for sx, top in ((-1.02, 1.02), (1.02, 0.86)):
        tube("board", [(sx, 0.55, -0.36), (sx, top - 0.08, -0.36), (sx, top, -0.28), (sx, top, 0.28),
                       (sx, top - 0.08, 0.36), (sx, 0.55, 0.36)], 0.022, "lab_steel")
        for sz in (-0.15, 0.0, 0.15):
            tube("slat", [(sx, 0.62, sz), (sx, top, sz)], 0.010, "lab_steel")


def sheet(x0, x1, height, hem=0.12, nx=72, nz=34):
    """Drapes a sheet over the mattress: height(x, z) is the body under it (or None)."""
    half = 0.37
    zs = [-half - hem + (2 * (half + hem)) * j / (nz - 1) for j in range(nz)]
    xs = [x0 + (x1 - x0) * i / (nx - 1) for i in range(nx)]
    base = BED_Y + 0.010
    H = [[max(base, height(x, z) or 0.0) for z in zs] for x in xs]
    for _ in range(5):  # cloth tents between high points instead of hugging them
        H = [[max(H[i][j], (H[max(i - 1, 0)][j] + H[min(i + 1, nx - 1)][j]
                            + H[i][max(j - 1, 0)] + H[i][min(j + 1, nz - 1)]) / 4.0)
              for j in range(nz)] for i in range(nx)]
    bm = bmesh.new()
    grid = []
    for i, x in enumerate(xs):
        row = []
        for j, z in enumerate(zs):
            y = H[i][j]
            zz = z
            over = abs(z) - half
            wr = noise.noise(V((x * 7.0, z * 9.0, 0.3))) * 0.008 + noise.noise(V((x * 17.0, z * 5.0, 2.0))) * 0.004
            if over > 0:  # hangs down the side
                fold = 0.012 * math.sin(x * 23.0) + 0.008 * math.sin(x * 41.0)
                zz = math.copysign(half + 0.012 + fold * min(1.0, over / hem), z)
                y = base - over * 1.5
            row.append(bm.verts.new(g((x, y + wr, zz))))
        grid.append(row)
    for i in range(nx - 1):
        for j in range(nz - 1):
            bm.faces.new((grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]))
    ob = link("sheet", bm, "lab_sheet")
    return ob


def bed_strap(x, top):
    pts = [(x, 0.58, -0.40)] + [(x, top(z) + 0.012, z) for z in [-0.37 + 0.74 * k / 14 for k in range(15)]] \
        + [(x, 0.58, 0.40)]
    bm = bmesh.new()
    rows = [[bm.verts.new(g((p[0] + dx, p[1], p[2]))) for dx in (-0.035, 0.035)] for p in pts]
    for a, b in zip(rows, rows[1:]):
        bm.faces.new((a[0], b[0], b[1], a[1]))
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=0.008)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    link("strap", bm, "lab_strap", smooth=False)
    box("buckle", (x, top(0.2) + 0.026, 0.2), (0.085, 0.018, 0.055), "lab_steel", bevel=0.005)


def build_bed():
    bed_frame()
    sheet(-0.45, 0.98, lambda x, z: None)
    box("pillow", (-0.75, BED_Y + 0.035, 0), (0.34, 0.085, 0.50), "lab_sheet", bevel=0.04, seg=4)
    for x in (-0.28, 0.25, 0.70):
        bed_strap(x, lambda z: BED_Y + 0.012)


def build_bed_covered():
    bed_frame()
    y = BED_Y
    body = blob("body", [
        ((-0.76, y + 0.10, 0), (-0.72, y + 0.11, 0), 0.105, 0.105),          # head
        ((-0.64, y + 0.07, 0), (-0.55, y + 0.08, 0), 0.055, 0.06),           # neck
        ((-0.48, y + 0.09, -0.13), (-0.48, y + 0.09, 0.13), 0.09, 0.09),     # shoulders
        ((-0.45, y + 0.10, 0), (-0.18, y + 0.09, 0), 0.14, 0.11),            # chest
        ((-0.18, y + 0.08, 0), (0.08, y + 0.09, 0), 0.10, 0.12),             # belly, hips
        ((0.10, y + 0.08, -0.10), (0.48, y + 0.08, -0.11), 0.088, 0.065),
        ((0.10, y + 0.08, 0.10), (0.48, y + 0.08, 0.11), 0.088, 0.065),
        ((0.48, y + 0.07, -0.11), (0.84, y + 0.05, -0.10), 0.062, 0.045),
        ((0.48, y + 0.07, 0.11), (0.84, y + 0.05, 0.10), 0.062, 0.045),
        ((0.86, y + 0.05, -0.10), (0.87, y + 0.16, -0.10), 0.045, 0.038),     # feet
        ((0.86, y + 0.05, 0.10), (0.87, y + 0.16, 0.10), 0.045, 0.038),
    ], "lab_sheet", 0.02, 4000)
    bvh = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())

    def h(x, z):
        hit = bvh.ray_cast(g((x, 2.0, z)), V((0, 0, -1)))[0]
        return hit.z + 0.012 if hit else None

    sheet(-0.97, 0.98, h, hem=0.16, nx=96, nz=40)
    bpy.data.objects.remove(body)
    for x in (-0.20, 0.36):
        bed_strap(x, lambda z, x=x: max(BED_Y + 0.012, (h(x, z) or 0) + 0.004))


# --------------------------------------------------------------------------- small props
def build_tray():
    box("base", (0, 0.004, 0), (0.34, 0.008, 0.22), "lab_steel", bevel=0.003)
    for s in (-1, 1):
        box("lip_z", (0, 0.020, s * 0.113), (0.35, 0.030, 0.007), "lab_steel", bevel=0.003, rot=((1, 0, 0), s * 14))
        box("lip_x", (s * 0.173, 0.020, 0), (0.007, 0.030, 0.225), "lab_steel", bevel=0.003, rot=((0, 0, 1), -s * 14))


def build_dropper():
    """Lies along X, 12 cm."""
    tube("glass", [(-0.035, 0.008, 0), (0.035, 0.008, 0), (0.048, 0.008, 0), (0.062, 0.008, 0)],
         [0.0065, 0.0065, 0.0030, 0.0018], "lab_vial", sides=12)
    cyl("collar", (-0.038, 0.008, 0), 0.0085, 0.010, "lab_black", axis=(1, 0, 0), sides=16, bevel=0.002)
    tube("bulb", [(-0.042, 0.008, 0), (-0.050, 0.008, 0), (-0.064, 0.008, 0), (-0.072, 0.008, 0)],
         [0.006, 0.0105, 0.0095, 0.003], "lab_rubber", sides=14)


def build_syringe():
    y = 0.011
    cyl("barrel", (0, y, 0), 0.0105, 0.085, "lab_vial", axis=(1, 0, 0), sides=18, bevel=0.002)
    for k in range(7):
        box("mark", (-0.028 + k * 0.009, y + 0.0105, 0), (0.001, 0.0006, 0.008 if k % 3 == 0 else 0.005), "lab_ink", bevel=0)
    cyl("nozzle", (0.049, y, 0), 0.0045, 0.014, "lab_steel", axis=(1, 0, 0), sides=12, bevel=0.001)
    tube("needle", [(0.055, y, 0), (0.112, y, 0)], 0.0011, "lab_steel", sides=6)
    box("flange", (-0.045, y, 0), (0.005, 0.022, 0.040), "lab_steel_dark", bevel=0.002)
    tube("rod", [(-0.047, y, 0), (-0.092, y, 0)], 0.0035, "lab_steel_dark", sides=8)
    cyl("thumb", (-0.095, y, 0), 0.011, 0.006, "lab_steel_dark", axis=(1, 0, 0), sides=18, bevel=0.002)


def reel(name, centre, parent):
    piv = empty(name, centre, parent)
    o = (0, 0, 0)
    cyl(name + "_tape", (0, 0.006, 0), 0.060, 0.008, "lab_tape", sides=40, parent=piv)
    for y in (0.000, 0.0135):
        tube(name + "_rim", arc((0, y, 0), 0.078, 0, 360 - 360 / 40, 40, "xz"), 0.0042, "lab_steel", sides=8,
             closed=True, parent=piv)
        for k in range(3):
            a = TAU * k / 3
            tube(name + "_spoke", [(math.cos(a) * 0.015, y, math.sin(a) * 0.015),
                                   (math.cos(a) * 0.076, y, math.sin(a) * 0.076)], 0.0075, "lab_steel", sides=6,
                 parent=piv)
    cyl(name + "_hub", (0, 0.008, 0), 0.022, 0.024, "lab_steel_dark", sides=24, parent=piv)
    cyl(name + "_pin", (0, 0.024, 0), 0.006, 0.012, "lab_steel", sides=12, parent=piv)
    box(name + "_key", (0, 0.022, 0), (0.030, 0.006, 0.006), "lab_ink", bevel=0.001, parent=piv)
    return o


def build_recorder():
    """Deck lying flat, reels on top, controls on the front (+Z) half: seen from above and in front."""
    box("case", (0, 0.060, 0), (0.46, 0.110, 0.34), "lab_rec_body", bevel=0.020, seg=3)
    box("face", (0, 0.117, -0.002), (0.43, 0.008, 0.31), "lab_rec_face", bevel=0.003)
    for x in (-0.19, 0.19):
        for z in (-0.13, 0.13):
            cyl("foot", (x, 0.006, z), 0.018, 0.014, "lab_black", sides=12)
    for name, x in (("reel_l", -0.108), ("reel_r", 0.108)):
        reel(name, (x, 0.128, -0.060), None)
    tube("tape_path", [(-0.168, 0.135, -0.04), (-0.10, 0.135, 0.050), (-0.035, 0.135, 0.062),
                       (0.035, 0.135, 0.062), (0.10, 0.135, 0.050), (0.168, 0.135, -0.04)],
         0.0025, "lab_tape", sides=6)
    for x in (-0.10, 0.10):
        cyl("roller", (x, 0.132, 0.055), 0.010, 0.026, "lab_steel", sides=16)
    box("head_block", (0, 0.130, 0.072), (0.085, 0.022, 0.028), "lab_steel_dark", bevel=0.006)
    for x in (-0.026, 0.0, 0.026):
        box("head", (x, 0.135, 0.056), (0.014, 0.018, 0.010), "lab_steel", bevel=0.002)
    # controls
    for x in (-0.135, -0.093, -0.051):
        box("key", (x, 0.130, 0.122), (0.034, 0.020, 0.046), "lab_black", bevel=0.005)
        box("key_cap", (x, 0.142, 0.122), (0.026, 0.004, 0.034), "lab_steel", bevel=0.0015)
    cyl("record_bezel", (0.004, 0.123, 0.122), 0.026, 0.008, "lab_steel", sides=28)
    cyl("record_button", (0.004, 0.134, 0.122), 0.018, 0.018, "lab_button", sides=28, bevel=0.007)
    cyl("meter_rim", (0.085, 0.123, 0.118), 0.031, 0.008, "lab_steel_dark", sides=28)
    cyl("meter_dial", (0.085, 0.128, 0.118), 0.026, 0.004, "lab_paper", sides=28, bevel=0.001)
    tube("needle", [(0.085, 0.132, 0.132), (0.097, 0.132, 0.103)], 0.0013, "lab_ink", sides=5)
    for k in range(5):
        a = math.radians(-50 + 25 * k)
        box("tick", (0.085 + math.sin(a) * 0.021, 0.131, 0.128 - math.cos(a) * 0.026), (0.0022, 0.001, 0.006),
            "lab_ink", bevel=0, rot=((0, 1, 0), -math.degrees(a)))
    for x in (0.145, 0.188):
        cyl("knob", (x, 0.130, 0.122), 0.017, 0.022, "lab_black", sides=20, bevel=0.005)
        box("knob_mark", (x, 0.142, 0.113), (0.003, 0.002, 0.012), "lab_paper", bevel=0)
    for x in (-0.20, 0.20):
        for z in (-0.14, 0.14):
            cyl("screw", (x, 0.122, z), 0.006, 0.004, "lab_steel_dark", sides=10, bevel=0.001)
    for k in range(6):
        box("vent", (-0.205 + 0.0, 0.122, -0.04 + k * 0.014), (0.016, 0.003, 0.006), "lab_ink", bevel=0.001)


def build_pen():
    """Chewed black pen, 14 cm along X: flattened, pitted end with tooth dents."""
    random.seed(9)
    xs = [-0.070 + 0.130 * i / 40 for i in range(41)]
    pts = [(x, 0.0058, 0) for x in xs]
    radii = []
    for x in xs:
        r = 0.0055
        if x < -0.035:
            r *= 1.0 - 0.30 * abs(math.sin(x * 520.0)) - random.random() * 0.22
        radii.append(r)
    tube("barrel", pts, radii, "lab_pen", sides=10)
    tube("tip", [(0.060, 0.0058, 0), (0.072, 0.0058, 0)], [0.0048, 0.0012], "lab_steel", sides=10)
    box("clip", (0.008, 0.0125, 0), (0.050, 0.0022, 0.0035), "lab_steel", bevel=0.0008)
    box("clip_root", (0.032, 0.0112, 0), (0.005, 0.004, 0.004), "lab_steel", bevel=0.001)


def build_clipboard():
    box("board", (0, 0.004, 0), (0.24, 0.008, 0.33), "lab_wood", bevel=0.003)
    box("paper", (0, 0.0095, 0.008), (0.21, 0.002, 0.29), "lab_paper", bevel=0.0006)
    box("title", (-0.035, 0.0108, -0.108), (0.09, 0.0008, 0.010), "lab_ink", bevel=0)
    rnd = random.Random(2026)
    for k in range(9):  # the form's nine lines
        z = -0.078 + k * 0.024
        box("line_%d" % k, (0.006, 0.0108, z + 0.006), (0.180, 0.0008, 0.0016), "lab_ink", bevel=0)
        box("tickbox_%d" % k, (-0.091, 0.0108, z), (0.008, 0.0008, 0.008), "lab_ink", bevel=0)
        x = -0.072
        for _w in range(rnd.randint(2, 4)):
            w = rnd.uniform(0.014, 0.034)
            box("word", (x + w / 2, 0.0108, z + 0.001), (w, 0.0008, 0.0035), "lab_ink_soft", bevel=0)
            x += w + 0.006
    box("clamp_base", (0, 0.014, -0.150), (0.11, 0.012, 0.030), "lab_steel", bevel=0.004)
    tube("clamp_loop", [(-0.035, 0.02, -0.150), (-0.02, 0.028, -0.172), (0.02, 0.028, -0.172),
                        (0.035, 0.02, -0.150)], 0.0035, "lab_steel", sides=8)


def build_tank():
    """50 cm tank on a ring foot. The liquid is its own node, scaled up from y=0.09 by the scene script."""
    cyl("foot", (0, 0.030, 0), 0.165, 0.060, "lab_steel_dark", sides=32, bevel=0.010)
    cyl("floor", (0, 0.075, 0), 0.142, 0.030, "lab_steel", sides=32)
    liquid = empty("liquid", (0, 0.092, 0))
    cyl("liquid_body", (0, 0.160, 0), 0.128, 0.320, "lab_amber", sides=32, bevel=0.012, parent=liquid)
    rnd = random.Random(5)
    for _k in range(14):
        a, r, y = rnd.uniform(0, TAU), rnd.uniform(0.02, 0.10), rnd.uniform(0.03, 0.30)
        cyl("bubble", (math.cos(a) * r, y + 0.0, math.sin(a) * r + 0.0), rnd.uniform(0.004, 0.009), 0.008,
            "lab_amber", sides=8, parent=liquid)
    cyl("glass", (0, 0.290, 0), 0.138, 0.400, "lab_glass", sides=40, bevel=0.01)
    for y in (0.095, 0.488):
        tube("ring", arc((0, y, 0), 0.142, 0, 360 - 9, 40, "xz"), 0.011, "lab_steel", closed=True)
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        tube("post", [(math.cos(a) * 0.150, 0.07, math.sin(a) * 0.150),
                      (math.cos(a) * 0.150, 0.51, math.sin(a) * 0.150)], 0.008, "lab_steel_dark")
        cyl("nut", (math.cos(a) * 0.150, 0.515, math.sin(a) * 0.150), 0.014, 0.016, "lab_steel", sides=6)
    cyl("lid", (0, 0.512, 0), 0.146, 0.035, "lab_steel_dark", sides=32, bevel=0.012)
    cyl("cap", (0, 0.548, 0), 0.055, 0.045, "lab_steel", sides=20, bevel=0.008)
    for side, pts in ((1, [(0.03, 0.56, 0), (0.07, 0.66, 0), (0.22, 0.62, 0.0), (0.27, 0.35, 0.02),
                           (0.24, 0.08, 0.10), (0.30, 0.02, 0.22)]),
                      (-1, [(-0.03, 0.56, 0), (-0.10, 0.70, -0.04), (-0.26, 0.55, -0.12), (-0.30, 0.20, -0.16),
                            (-0.40, 0.02, -0.14)])):
        sm = smooth_path(pts, 6)
        tube("hose", sm, 0.017, "lab_rubber", sides=10)
        for i in (2, len(sm) // 2):
            tube("clamp", [sm[i], sm[i + 1]], 0.021, "lab_steel", sides=10)
    for y in (0.20, 0.40):
        tube("strap", arc((0, y, 0), 0.155, 0, 360 - 9, 40, "xz"), 0.010, "lab_strap", sides=6, closed=True)
        box("strap_buckle", (0, y, 0.166), (0.05, 0.030, 0.014), "lab_steel")


def smooth_path(pts, sub):
    """Catmull-Rom through the points."""
    p = [V(pts[0])] + [V(q) for q in pts] + [V(pts[-1])]
    out = []
    for i in range(1, len(p) - 2):
        for k in range(sub):
            t = k / sub
            a, b, c, d = p[i - 1], p[i], p[i + 1], p[i + 2]
            out.append(tuple(0.5 * ((2 * b) + (-a + c) * t + (2 * a - 5 * b + 4 * c - d) * t * t
                                    + (-a + 3 * b - 3 * c + d) * t ** 3)))
    out.append(tuple(p[-2]))
    return out


def build_wrist_tag():
    """A band loop (axis X, 7 cm) with a plate on top reading 9."""
    pts = [(0, 0.032 + math.sin(TAU * k / 32) * 0.031, math.cos(TAU * k / 32) * 0.041) for k in range(32)]
    tube("band", pts, 0.0035, "lab_strap", sides=8, closed=True)
    box("plate", (0, 0.066, 0), (0.046, 0.005, 0.040), "lab_tag", bevel=0.0018)
    y = 0.0695
    # "9", read from +Z looking down
    for name, c, s in (("top", (0, -0.011), (0.018, 0.004)), ("mid", (0, 0.000), (0.018, 0.004)),
                       ("bot", (0, 0.011), (0.018, 0.004)), ("ul", (-0.007, -0.0055), (0.004, 0.014)),
                       ("ur", (0.007, -0.0055), (0.004, 0.014)), ("lr", (0.007, 0.0055), (0.004, 0.014))):
        box("nine_" + name, (c[0], y, c[1]), (s[0], 0.0014, s[1]), "lab_ink", bevel=0.0004)


def build_drum_table():
    """Oil drum with a board on top; table surface at y=0.75."""
    cyl("drum", (0, 0.355, 0), 0.29, 0.71, "lab_drum", sides=36, bevel=0.015)
    for y in (0.02, 0.24, 0.47, 0.70):
        tube("rib", arc((0, y, 0), 0.292, 0, 360 - 10, 36, "xz"), 0.014, "lab_rust", sides=8, closed=True)
    cyl("bung", (0.17, 0.715, 0.1), 0.035, 0.012, "lab_steel_dark", sides=12)
    box("top", (0, 0.732, 0), (0.92, 0.035, 0.66), "lab_wood", bevel=0.010)
    for z in (-0.11, 0.11):
        box("seam", (0, 0.7503, z), (0.90, 0.0008, 0.004), "lab_ink", bevel=0)


def build_lamp():
    """Swing-arm lamp: clamp at the origin, two arms reaching +X and forward (+Z), shade facing down."""
    box("clamp", (0, 0, 0), (0.09, 0.14, 0.07), "lab_steel_dark", bevel=0.012)
    tube("pole", [(0, -1.13, 0), (0, -0.05, 0)], 0.022, "lab_steel")
    cyl("foot", (0, -1.135, 0), 0.19, 0.03, "lab_steel_dark", sides=24, bevel=0.01)
    a, b, c = V((0.02, 0.03, 0.02)), V((0.40, 0.52, 0.22)), V((0.95, 0.34, 0.55))
    for p, q in ((a, b), (b, c)):
        for off in (-0.022, 0.022):
            tube("arm", [tuple(p + V((0, off, 0))), tuple(q + V((0, off, 0)))], 0.010, "lab_steel")
        tube("spring", smooth_path([tuple(p.lerp(q, 0.1)), tuple(p.lerp(q, 0.5) + V((0, 0.01, 0.015))),
                                    tuple(p.lerp(q, 0.9))], 6), 0.005, "lab_steel_dark", sides=6)
    for p in (a, b, c):
        cyl("joint", tuple(p), 0.034, 0.075, "lab_steel_dark", axis=(0, 0, 1), sides=16)
    tube("neck", [tuple(c), (1.01, 0.28, 0.58)], 0.016, "lab_steel")
    bm = bmesh.new()
    axis = V((0.25, -1.0, 0.1)).normalized()
    top = V((1.01, 0.28, 0.58))
    side = axis.orthogonal().normalized()
    other = axis.cross(side)
    profile = [(0.0, 0.030), (0.04, 0.055), (0.09, 0.105), (0.145, 0.135), (0.150, 0.150), (0.145, 0.128),
               (0.09, 0.095), (0.04, 0.045), (0.02, 0.0)]
    rings = [[bm.verts.new(g(tuple(top + axis * d + (side * math.cos(TAU * k / 24) + other * math.sin(TAU * k / 24))
                                   * max(r, 0.001)))) for k in range(24)] for d, r in profile]
    for r0, r1 in zip(rings, rings[1:]):
        for k in range(24):
            bm.faces.new((r0[k], r0[(k + 1) % 24], r1[(k + 1) % 24], r1[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    link("shade", bm, "lab_lamp_paint")
    cyl("bulb", tuple(top + axis * 0.075), 0.045, 0.05, "lab_bulb", axis=tuple(axis), sides=16, bevel=0.015)


def build_glass():
    """Partition 1.8 x 2.2 m: steel frame, three frosted panes, origin at floor centre."""
    for x in (-0.9, -0.3, 0.3, 0.9):
        box("upright", (x, 1.10, 0), (0.05, 2.20, 0.06), "lab_steel", bevel=0.010)
    for y in (0.10, 0.80, 2.18):
        box("cross", (0, y, 0), (1.85, 0.05, 0.065), "lab_steel", bevel=0.010)
    for x in (-0.6, 0.0, 0.6):
        box("pane", (x, 1.49, 0), (0.555, 1.34, 0.008), "lab_pane", bevel=0.001, seg=1)
        box("kick", (x, 0.45, 0), (0.555, 0.66, 0.020), "lab_steel_dark", bevel=0.004)
    for x in (-0.9, 0.9):
        box("boot", (x, 0.03, 0), (0.14, 0.06, 0.34), "lab_steel_dark", bevel=0.015)


# --------------------------------------------------------------------------- the man, only a silhouette
def coat_man(pose):
    """Long coat. Faces +Z. No face is modelled. pose: stand, sit, write."""
    c = []
    if pose == "stand":
        head, neck, chest, hip = (0, 1.70, 0.02), (0, 1.55, 0), (0, 1.32, 0), (0, 0.98, 0)
        for s in (-1, 1):
            c += [((s * 0.19, 1.43, 0), (s * 0.27, 1.12, -0.01), 0.075, 0.058),
                  ((s * 0.27, 1.12, -0.01), (s * 0.25, 0.83, 0.04), 0.055, 0.040),
                  ((s * 0.25, 0.83, 0.04), (s * 0.245, 0.75, 0.05), 0.036, 0.025),
                  ((s * 0.10, 0.60, 0), (s * 0.12, 0.08, 0), 0.075, 0.058),
                  ((s * 0.12, 0.05, 0), (s * 0.12, 0.045, 0.16), 0.055, 0.042)]
        c += [(hip, (0, 0.47, 0), 0.165, 0.215), ((-0.06, 0.55, 0), (-0.11, 0.45, 0), 0.13, 0.11),
              ((0.06, 0.55, 0), (0.11, 0.45, 0), 0.13, 0.11)]
    else:
        lean = 0.0 if pose == "sit" else 0.20
        hip = (0, 0.62, -0.05)
        chest = (0, 0.95, -0.05 + lean * 0.6)
        neck = (0, 1.15, -0.03 + lean)
        head = (0, 1.30 - lean * 0.35, 0.0 + lean * 1.25)
        for s in (-1, 1):
            sh = (s * 0.19, chest[1] + 0.12, chest[2] + 0.02)
            if pose == "sit":
                el, ha = (s * 0.25, 0.80, 0.02), (s * 0.11, 0.70, 0.27)
            else:
                el, ha = (s * 0.27, 0.80, 0.27), (s * 0.08, 0.79, 0.50)
            c += [(sh, el, 0.075, 0.056), (el, ha, 0.052, 0.036), (ha, (ha[0], ha[1] - 0.01, ha[2] + 0.06), 0.032, 0.022),
                  ((s * 0.11, 0.60, 0), (s * 0.13, 0.56, 0.42), 0.095, 0.068),
                  ((s * 0.13, 0.56, 0.42), (s * 0.13, 0.08, 0.44), 0.065, 0.050),
                  ((s * 0.13, 0.05, 0.44), (s * 0.13, 0.045, 0.60), 0.052, 0.040)]
        c += [((0, 0.60, -0.10), (0, 0.30, -0.22), 0.14, 0.09)]  # coat tail
    c += [(hip, chest, 0.145, 0.165), ((-0.12, chest[1] + 0.10, chest[2]), (0.12, chest[1] + 0.10, chest[2]), 0.11, 0.11),
          (chest, neck, 0.12, 0.055), (neck, head, 0.05, 0.06),
          (head, (head[0], head[1] + 0.045, head[2] + 0.005), 0.095, 0.092),
          ((-0.055, neck[1] - 0.02, neck[2] + 0.02), (-0.085, neck[1] + 0.07, neck[2] - 0.01), 0.04, 0.012),  # collar
          ((0.055, neck[1] - 0.02, neck[2] + 0.02), (0.085, neck[1] + 0.07, neck[2] - 0.01), 0.04, 0.012)]
    blob("man", c, "lab_coat", 0.014, 5000, 3)
    if pose != "stand":
        box("seat", (0, 0.47, -0.05), (0.40, 0.05, 0.38), "lab_coat")
        for x in (-0.17, 0.17):
            for z in (-0.21, 0.11):
                tube("chair_leg", [(x, 0.02, z), (x, 0.46, z)], 0.018, "lab_coat")
        tube("chair_back", [(-0.18, 0.47, -0.23), (-0.18, 1.02, -0.27), (0.18, 1.02, -0.27), (0.18, 0.47, -0.23)],
             0.022, "lab_coat")
    if pose == "write":
        box("desk", (0, 0.73, 0.62), (0.90, 0.045, 0.46), "lab_coat")
        for x in (-0.40, 0.40):
            for z in (0.45, 0.80):
                tube("desk_leg", [(x, 0.02, z), (x, 0.72, z)], 0.022, "lab_coat")
        tube("pen", [(0.075, 0.775, 0.555), (0.11, 0.90, 0.50)], 0.008, "lab_coat")
        box("page", (0.02, 0.757, 0.58), (0.20, 0.006, 0.26), "lab_coat")


# --------------------------------------------------------------------------- forearm and hand
def arm_shape(pose):
    """Right forearm palm down, elbow at x=-0.30, fingers toward +X. Returns capsules and vein guide paths."""
    y = 0.045
    c = [((-0.30, y, 0.0), (-0.20, y + 0.004, 0.0), 0.046, 0.045),
         ((-0.20, y + 0.004, 0.0), (-0.02, y - 0.010, 0.0), 0.045, 0.024)]
    # wrist is wider than it is thick
    for dz in (-0.014, 0.014):
        c.append(((-0.07, y - 0.010, dz * 0.7), (0.0, y - 0.016, dz), 0.022, 0.020))
    lift = 0.0 if pose == "limp" else 0.014
    knuckles = [(0.083, y - 0.010 + lift, -0.033), (0.090, y - 0.006 + lift, -0.011),
                (0.087, y - 0.008 + lift, 0.012), (0.076, y - 0.013 + lift, 0.033)]
    for k in knuckles:
        c.append(((0.0, y - 0.016, k[2] * 0.45), k, 0.021, 0.0135))
    lengths = [(0.042, 0.027, 0.022), (0.048, 0.031, 0.023), (0.045, 0.029, 0.022), (0.035, 0.023, 0.020)]
    for i, (k, ln) in enumerate(zip(knuckles, lengths)):
        spread = (i - 1.5) * (0.085 if pose == "limp" else 0.015)
        # pitch of each segment below horizontal, degrees
        if pose == "limp":
            pitch = [8 + i * 4, 22 + i * 6, 34 + i * 7]
        else:
            pitch = [38, 112, 178]
        p = V(k)
        r = 0.0118 if i < 3 else 0.0104
        for seg, (length, deg) in enumerate(zip(ln, pitch)):
            a = math.radians(deg)
            q = p + V((math.cos(a) * length, -math.sin(a) * length, spread * length * math.cos(a)))
            if pose == "limp":
                q.y = max(q.y, 0.010)
            r2 = r * 0.90
            c.append((tuple(p), tuple(q), r, r2))
            if seg < 2:
                c.append((tuple(q), tuple(q + V((0.0005, 0, 0))), r2 * 1.07, r2 * 1.07))  # joint
            p, r = q, r2
    if pose == "limp":
        thumb = [(0.005, y - 0.020, -0.030), (0.045, y - 0.028, -0.062), (0.074, y - 0.033, -0.074),
                 (0.098, y - 0.035, -0.077)]
    else:
        thumb = [(0.005, y - 0.018, -0.030), (0.046, y - 0.022, -0.056), (0.080, y - 0.034, -0.048),
                 (0.090, y - 0.050, -0.024)]
    for (a, b), (ra, rb) in zip(zip(thumb, thumb[1:]), ((0.022, 0.0145), (0.0145, 0.0125), (0.0125, 0.0105))):
        c.append((a, b, ra, rb))
    # veins: (guide points to be snapped onto the skin from above, start radius)
    ky = y + 0.03 + lift
    veins = [
        ([(-0.30, 0.0), (-0.24, -0.008), (-0.17, 0.006), (-0.10, -0.004), (-0.04, 0.008), (0.01, 0.000),
          (0.045, -0.010), (0.078, -0.012)], 0.0030),
        ([(-0.17, 0.006), (-0.12, 0.024), (-0.06, 0.018), (0.00, 0.020), (0.04, 0.016), (0.074, 0.028)], 0.0022),
        ([(-0.10, -0.004), (-0.05, -0.022), (0.00, -0.020), (0.04, -0.028), (0.072, -0.033)], 0.0022),
        ([(0.01, 0.000), (0.05, 0.006), (0.084, 0.010)], 0.0017),
        ([(-0.24, -0.008), (-0.19, -0.030), (-0.13, -0.028), (-0.09, -0.036)], 0.0019),
        ([(-0.04, 0.008), (-0.01, 0.030), (0.03, 0.036)], 0.0015),
    ]
    return c, veins, ky


def build_arm(pose):
    caps, veins, top = arm_shape(pose)
    skin = blob("skin", caps, "lab_skin", 0.0028, 7500, 3)
    bvh = BVHTree.FromObject(skin, bpy.context.evaluated_depsgraph_get())
    for n, (guide, r0) in enumerate(veins):
        dense = smooth_path([(x, 0.0, z) for x, z in guide], 6)
        pts = []
        for i, (x, _y, z) in enumerate(dense):
            zz = z + math.sin(i * 1.9 + n) * 0.0016
            hit, nrm, _i, _d = bvh.ray_cast(g((x, 0.5, zz)), V((0, 0, -1)))
            if hit is None:
                hit, nrm, _i, _d = bvh.find_nearest(g((x, top, zz)))
            w = hit + nrm * r0 * 0.12
            pts.append((w.x, w.z, -w.y))
        radii = [r0 * (1.0 - 0.6 * i / (len(pts) - 1)) for i in range(len(pts))]
        tube("vein_%d" % n, pts, radii, "lab_vein", sides=6)
    cyl("sleeve", (-0.315, 0.047, 0), 0.056, 0.07, "lab_sheet", axis=(1, 0.03, 0), sides=24, bevel=0.012)


# --------------------------------------------------------------------------- the set
def build_room():
    """One corner of 6 x 5 m inside the dead machine: tiles, rusted ribs, plates, siphon cables."""
    rnd = random.Random(26)
    box("subfloor", (0, -0.035, 0), (6.2, 0.05, 5.2), "lab_grout", bevel=0.005, seg=1)
    for i in range(12):
        for j in range(10):
            broken = rnd.random() < 0.05
            m = "lab_tile_a" if (i + j) % 2 else "lab_tile_b"
            if rnd.random() < 0.08:
                m = "lab_tile_c"
            box("tile", (-2.75 + i * 0.5, -0.012 - (0.006 if broken else 0), -2.25 + j * 0.5),
                (0.488, 0.024, 0.488), m, bevel=0.006, seg=1,
                rot=((0, 0, 1), rnd.uniform(-2, 2)) if broken else None)
    # hull plates behind everything
    for i in range(6):
        for j in range(3):
            x, y = -2.6 + i * 1.04, 0.55 + j * 1.12
            box("plate", (x, y, -2.72 - rnd.uniform(0, 0.05)), (1.02, 1.10, 0.06),
                "lab_hull" if (i * 5 + j) % 3 else "lab_hull_b", bevel=0.012, seg=1)
            for sx in (-0.44, 0.44):
                rivet("plate_rivet", (x + sx, y + 0.46, -2.68), 0.024, "lab_rust_dark")
    for i in range(5):
        for j in range(3):
            z, y = -2.1 + i * 1.04, 0.55 + j * 1.12
            box("side_plate", (-3.22 - rnd.uniform(0, 0.05), y, z), (0.06, 1.10, 1.02),
                "lab_hull" if (i * 5 + j) % 3 else "lab_hull_b", bevel=0.012, seg=1)
    # ribs: a foot, a straight rise, and a curve reaching over the room
    def rib(base, inward, lean):
        bx, bz = base
        dx, dz = inward
        path = []
        for t, (up, inn) in enumerate(((0.0, 0.0), (0.7, 0.02), (1.5, 0.04), (2.15, 0.14), (2.65, 0.40),
                                       (2.95, 0.80), (3.08, 1.30))):
            path.append((bx + dx * inn + lean * up * 0.05, up, bz + dz * inn))
        sm = smooth_path(path, 5)
        side = (abs(dz), abs(dx))
        for off, r in ((-0.10, 0.045), (0.10, 0.045)):
            tube("rib_flange", [(p[0] + side[0] * off, p[1], p[2] + side[1] * off) for p in sm], r, "lab_rust", sides=6)
        tube("rib_web", sm, 0.085, "lab_rust_dark", sides=4)
        for k in range(2, len(sm) - 1, 3):
            p = sm[k]
            for off in (-0.10, 0.10):
                rivet("rivet", (p[0] + side[0] * off + dx * 0.045, p[1], p[2] + side[1] * off + dz * 0.045), 0.024,
                      "lab_rust_hi")
        box("rib_foot", (bx + dx * 0.04, 0.07, bz), (0.36, 0.14, 0.36), "lab_rust_dark", bevel=0.03)

    for x in (-2.45, -1.05, 0.45, 2.85):
        rib((x, -2.48), (0, 1), rnd.uniform(-1, 1))
    for z in (-1.5, 0.3, 2.0):
        rib((-3.0, z), (1, 0), 0.0)
    for y, z in ((2.35, -2.50), (0.95, -2.62)):
        box("stringer", (0, y, z), (6.2, 0.14, 0.10), "lab_rust_dark", bevel=0.02, seg=1)
    # siphon cables: the four-strand black bundle of the machine, sagging between the ribs
    runs = [[(-3.2, 2.7, -1.9), (-2.5, 1.9, -2.3), (-1.4, 1.55, -2.35), (-0.4, 2.2, -2.3), (0.3, 3.1, -2.4)],
            [(-1.3, 3.2, -2.4), (-0.3, 1.65, -2.45), (0.7, 1.35, -2.42), (1.6, 2.3, -2.5), (3.1, 2.8, -2.45)],
            [(-3.1, 1.5, 1.2), (-2.85, 0.6, 0.2), (-2.8, 0.15, -0.9), (-2.6, 0.08, -2.0), (-1.7, 0.07, -2.3),
             (-0.6, 0.6, -2.5), (-0.5, 1.4, -2.65)]]
    for n, run in enumerate(runs):
        sm = smooth_path(run, 8)
        for s in range(4 if n < 2 else 3):
            pts = [(p[0], p[1] + math.sin(i * 0.33 + s * 1.57) * 0.035, p[2] + math.cos(i * 0.33 + s * 1.57) * 0.035)
                   for i, p in enumerate(sm)]
            tube("cable", pts, 0.026, "lab_cable", sides=6)
        for i in (6, len(sm) // 2, len(sm) - 7):
            tube("cable_clamp", [sm[i], sm[i + 1]], 0.075, "lab_steel_dark", sides=8)


PIECES = {
    "room": build_room, "bed": build_bed, "bed_covered": build_bed_covered, "tray": build_tray,
    "dropper": build_dropper, "syringe": build_syringe, "recorder": build_recorder, "pen": build_pen,
    "clipboard": build_clipboard, "tank": build_tank, "wrist_tag": build_wrist_tag, "drum_table": build_drum_table,
    "lamp": build_lamp, "glass": build_glass,
    "man_stand": lambda: coat_man("stand"), "man_sit": lambda: coat_man("sit"),
    "man_write": lambda: coat_man("write"),
    "arm_limp": lambda: build_arm("limp"), "arm_grip": lambda: build_arm("grip"),
}
# parts the scene script moves or tints on their own stay separate; the rest joins per material
KEEP = ("reel_l", "reel_r", "liquid")


def join_by_material(objs):
    groups = {}
    for ob in objs:
        if ob.type != "MESH":
            continue
        groups.setdefault((ob.parent.name if ob.parent else "", ob.data.materials[0].name), []).append(ob)
    for (parent, m), obs in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for ob in obs:
            ob.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        if len(obs) > 1:
            bpy.ops.object.join()
        obs[0].name = (parent + "_" if parent else "") + m.replace("lab_", "")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(OUT, exist_ok=True)
    total = 0
    colls = []
    for piece, fn in PIECES.items():
        before = set(bpy.data.objects)
        fn()
        objs = [o for o in bpy.data.objects if o not in before]
        join_by_material(objs)
        objs = [o for o in bpy.data.objects if o not in before]
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs if o.type == "MESH")
        total += tris
        print("TRIS %-12s %d" % (piece, tris))
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "lab_%s.glb" % piece), export_format="GLB",
                                  use_selection=True, export_apply=True, export_yup=True, export_texcoords=False,
                                  export_materials="EXPORT", export_animations=False)
        coll = bpy.data.collections.new(piece)
        bpy.context.scene.collection.children.link(coll)
        for o in objs:
            bpy.context.scene.collection.objects.unlink(o)
            coll.objects.link(o)
            o.name = piece + "." + o.name  # frees the plain node names for the next piece
        colls.append(coll)
    print("TRIS total %d" % total)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "art-src", "cinematic", "lab", "lab.blend"), compress=True)


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    sys.exit(1)
