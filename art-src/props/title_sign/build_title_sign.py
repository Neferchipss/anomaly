"""DEADPUMP title sign (#2018): scrap metal letters on a pole-and-beam scaffold.

Run from the repo root:  blender -b --factory-startup -P art-src/props/title_sign/build_title_sign.py
Writes game/art/props/title_sign/title_sign.glb and art-src/props/title_sign/title_sign.blend.

Built facing -Y (x runs the way the word reads), then turned 180 degrees at the end so the front faces
Blender +Y = Godot -Z (kb/guides/blender-to-godot.md). Origin: ground level under the middle of the word.
Materials (3): scrap (l2 trim sheet), steel (l1 trim sheet), arc (the light tube). The glb carries no
images; title_sign.gd puts the comic shader and the trim sheets on by material name.
"""
import math
import os
import random

import bmesh
import bpy
from mathutils import Matrix, Vector, geometry

ROOT = os.getcwd()
GLB = os.path.join(ROOT, "game", "art", "props", "title_sign", "title_sign.glb")
BLEND = os.path.join(ROOT, "art-src", "props", "title_sign", "title_sign.blend")

H = 1.35          # letter height
T = 0.16          # letter thickness
GAP = 0.24        # space between letters
BASE = 5.4        # height of the letters' bottom edge
rng = random.Random(2018)

# bands of the 1024 px trim sheets (px from the top), the same rows l2_detail.gd / trim_metal use
BANDS = {"cream": (8, 250), "rust": (572, 762), "dark": (778, 848), "iron": (575, 725)}

GLYPHS = {
    "D": (1.14, [[(0, 0), (.72, 0), (1.0, .14), (1.14, .4), (1.14, .95), (1.0, 1.21), (.72, 1.35), (0, 1.35)],
                 [(.37, .34), (.37, 1.01), (.66, 1.01), (.78, .87), (.78, .48), (.66, .34)]]),
    "E": (.98, [[(0, 0), (.98, 0), (.98, .31), (.37, .31), (.37, .53), (.86, .53), (.86, .83), (.37, .83),
                 (.37, 1.04), (.98, 1.04), (.98, 1.35), (0, 1.35)]]),
    "A": (1.26, [[(0, 0), (.39, 0), (.46, .27), (.80, .27), (.87, 0), (1.26, 0), (.88, 1.35), (.38, 1.35)],
                 [(.50, .55), (.63, 1.02), (.76, .55)]]),
    "P": (1.05, [[(0, 0), (.37, 0), (.37, .45), (.76, .45), (.98, .56), (1.05, .74), (1.05, 1.08), (.95, 1.26),
                  (.75, 1.35), (0, 1.35)],
                 [(.37, .73), (.37, 1.07), (.64, 1.07), (.71, 1.00), (.71, .80), (.64, .73)]]),
    "U": (1.14, [[(0, 1.35), (0, .32), (.12, .11), (.34, 0), (.80, 0), (1.02, .11), (1.14, .32), (1.14, 1.35),
                  (.77, 1.35), (.77, .43), (.68, .33), (.46, .33), (.37, .43), (.37, 1.35)]]),
    "M": (1.36, [[(0, 0), (.33, 0), (.33, .80), (.68, .32), (1.03, .80), (1.03, 0), (1.36, 0), (1.36, 1.35),
                  (1.02, 1.35), (.68, .87), (.34, 1.35), (0, 1.35)]]),
}


# ---------------------------------------------------------------- helpers
def material(name, color):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = 0.85
    return m


class Builder:
    """Collects faces with per-corner UVs and a material index into one mesh."""

    MATS = ["scrap", "steel", "arc"]

    def __init__(self):
        self.verts, self.faces, self.uvs, self.mats, self.smooth = [], [], [], [], []

    def face(self, pts, uvs, mat, smooth=False):
        base = len(self.verts)
        self.verts.extend(Vector(p) for p in pts)
        self.faces.append(list(range(base, base + len(pts))))
        self.uvs.append(uvs)
        self.mats.append(self.MATS.index(mat))
        self.smooth.append(smooth)

    def auto_face(self, pts, mat, band, smooth=False, uoff=0.0):
        """Face whose UVs are projected in metres into one trim band (long axis runs along u)."""
        p = [Vector(v) for v in pts]
        n = (p[1] - p[0]).cross(p[2] - p[0])
        axis = max(range(3), key=lambda i: abs(n[i]))
        a, b = [i for i in range(3) if i != axis]
        ext_a = max(v[a] for v in p) - min(v[a] for v in p)
        ext_b = max(v[b] for v in p) - min(v[b] for v in p)
        if ext_b > ext_a:
            a, b = b, a
        lo = min(v[b] for v in p)
        span = max(max(v[b] for v in p) - lo, 1e-4)
        y0, y1 = BANDS[band]
        scale = (y1 - y0) / max(span, 0.45)      # px per metre, never zoomed past a 45 cm band
        uvs = [(v[a] * scale / 1024 + uoff, 1 - (y1 - (v[b] - lo) * scale) / 1024) for v in p]
        self.face(p, uvs, mat, smooth)

    def box(self, center, size, mat, band, rot=None):
        sx, sy, sz = (s / 2 for s in size)
        m = rot if rot else Matrix.Identity(3)
        c = Vector(center)
        corners = [Vector((x, y, z)) for x in (-sx, sx) for y in (-sy, sy) for z in (-sz, sz)]
        quads = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
        uoff = rng.random()
        for q in quads:
            local = [corners[i] for i in q]
            y0, y1 = BANDS[band]
            n = (local[1] - local[0]).cross(local[2] - local[0])
            axis = max(range(3), key=lambda i: abs(n[i]))
            a, b = [i for i in range(3) if i != axis]
            if size[b] > size[a]:
                a, b = b, a
            scale = (y1 - y0) / max(size[b], 0.45)
            uvs = [(v[a] * scale / 1024 + uoff, 1 - (y1 - (v[b] + size[b] / 2) * scale) / 1024) for v in local]
            self.face([c + m @ v for v in local], uvs, mat)

    def bar(self, p0, p1, w, d, mat, band):
        """Square beam from p0 to p1."""
        p0, p1 = Vector(p0), Vector(p1)
        v = p1 - p0
        rot = v.to_track_quat("Z", "Y").to_matrix()
        self.box((p0 + p1) / 2, (w, d, v.length), mat, band, rot)

    def cylinder(self, p0, p1, r, seg, mat, band, caps=True):
        p0, p1 = Vector(p0), Vector(p1)
        axis = p1 - p0
        q = axis.to_track_quat("Z", "Y")
        ring = [q @ Vector((math.cos(2 * math.pi * i / seg) * r, math.sin(2 * math.pi * i / seg) * r, 0))
                for i in range(seg)]
        y0, y1 = BANDS[band]
        uoff = rng.random()
        length = axis.length
        for i in range(seg):
            j = (i + 1) % seg
            va, vb = y1 - (y1 - y0) * i / seg, y1 - (y1 - y0) * (i + 1) / seg
            u1 = uoff + length * 0.18
            self.face([p0 + ring[i], p0 + ring[j], p1 + ring[j], p1 + ring[i]],
                      [(uoff, 1 - va / 1024), (uoff, 1 - vb / 1024), (u1, 1 - vb / 1024), (u1, 1 - va / 1024)], mat, True)
        if caps:
            self.auto_face([p0 + v for v in reversed(ring)], mat, band)
            self.auto_face([p1 + v for v in ring], mat, band)

    def tube(self, path, r, seg=6, closed=True):
        """Sweeps a ring along a path (list of Vectors) for the light tube and cables."""
        n = len(path)
        rings = []
        for i, p in enumerate(path):
            prev = path[i - 1] if (closed or i > 0) else p
            nxt = path[(i + 1) % n] if (closed or i < n - 1) else p
            d0 = (p - prev).normalized() if (p - prev).length > 1e-6 else (nxt - p).normalized()
            d1 = (nxt - p).normalized() if (nxt - p).length > 1e-6 else d0
            t = (d0 + d1).normalized() if (d0 + d1).length > 1e-6 else d1
            side = t.cross(Vector((0, 1, 0)))
            if side.length < 1e-4:
                side = t.cross(Vector((1, 0, 0)))
            side.normalize()
            up = side.cross(t).normalized()
            miter = 1.0 / max(t.dot(d1), 0.55)
            in_plane = up if abs(up.y) < 0.5 else side
            ring = []
            for k in range(seg):
                a = 2 * math.pi * k / seg
                off = side * math.cos(a) * r + up * math.sin(a) * r
                off += in_plane * off.dot(in_plane) * (miter - 1)
                ring.append(p + off)
            rings.append(ring)
        return rings

    def add_tube(self, path, r, mat, band="dark", seg=6, closed=True):
        rings = self.tube(path, r, seg, closed)
        y0, y1 = BANDS[band]
        for i in range(len(rings) if closed else len(rings) - 1):
            a, b = rings[i], rings[(i + 1) % len(rings)]
            for k in range(seg):
                j = (k + 1) % seg
                uv = [(0, 1 - y0 / 1024), (0.02, 1 - y0 / 1024), (0.02, 1 - y1 / 1024), (0, 1 - y1 / 1024)]
                self.face([a[k], a[j], b[j], b[k]], uv, mat, True)

    def transform(self, m):
        self.verts = [m @ v for v in self.verts]

    def make(self, name, origin, mats):
        me = bpy.data.meshes.new(name)
        origin = Vector(origin)
        me.from_pydata([v - origin for v in self.verts], [], self.faces)
        for m in self.MATS:
            me.materials.append(mats[m])
        uv = me.uv_layers.new(name="UVMap")
        for poly, uvs, mi, sm in zip(me.polygons, self.uvs, self.mats, self.smooth):
            poly.material_index = mi
            poly.use_smooth = sm
            for li, co in zip(poly.loop_indices, uvs):
                uv.data[li].uv = co
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        # drop unused material slots
        used = sorted({p.material_index for p in me.polygons})
        keep = [me.materials[i] for i in used]
        remap = {old: new for new, old in enumerate(used)}
        idx = [remap[p.material_index] for p in me.polygons]
        me.materials.clear()
        for m in keep:
            me.materials.append(m)
        for p, i in zip(me.polygons, idx):
            p.material_index = i
        ob = bpy.data.objects.new(name, me)
        ob.location = origin
        bpy.context.scene.collection.objects.link(ob)
        return ob


def area(loop):
    return sum(a.x * b.y - b.x * a.y for a, b in zip(loop, loop[1:] + loop[:1])) / 2


def oriented(loops):
    """Outer loop counter-clockwise, holes clockwise: 'right of travel' then always points out of the metal."""
    out = []
    for i, loop in enumerate(loops):
        pts = [Vector(p) for p in loop]
        if (area(pts) > 0) != (i == 0):
            pts.reverse()
        out.append(pts)
    return out


def offset(loop, d):
    """Moves a loop d metres away from the metal (negative: into it), mitred."""
    res = []
    n = len(loop)
    for i, p in enumerate(loop):
        d0 = (p - loop[i - 1]).normalized()
        d1 = (loop[(i + 1) % n] - p).normalized()
        n0, n1 = Vector((d0.y, -d0.x)), Vector((d1.y, -d1.x))
        k = max(1.0 + n0.dot(n1), 0.45)
        res.append(p + (n0 + n1) * (d / k))
    return res


def chamfer(loop, c):
    res = []
    n = len(loop)
    for i, p in enumerate(loop):
        a, b = loop[i - 1] - p, loop[(i + 1) % n] - p
        res.append(p + a.normalized() * min(c, a.length * 0.3))
        res.append(p + b.normalized() * min(c, b.length * 0.3))
    return res


def inside(pt, loops):
    c = False
    for loop in loops:
        for a, b in zip(loop, loop[1:] + loop[:1]):
            if (a.y > pt.y) != (b.y > pt.y) and pt.x < (b.x - a.x) * (pt.y - a.y) / (b.y - a.y) + a.x:
                c = not c
    return c


def bolt(b, pos, r=0.048):
    x, y, z = pos
    b.cylinder((x, y, z), (x, y - 0.022, z), r * 1.35, 8, "steel", "iron")
    b.cylinder((x, y - 0.022, z), (x, y - 0.05, z), r * 0.75, 6, "steel", "iron")


# ---------------------------------------------------------------- letters
def letter(b, ch, seed):
    """A bent sheet-metal letter, x in [0, width], z in [0, H], front at y = -T/2."""
    r = random.Random(seed)
    width, loops_raw = GLYPHS[ch]
    loops = oriented(loops_raw)
    loops = [[p + Vector((r.uniform(-.012, .012), r.uniform(-.012, .012))) for p in loop] for loop in loops]
    # a slight twist and belly: the sheet is bent, not flat
    bend = r.uniform(.025, .045) * r.choice((-1, 1))
    twist = r.uniform(-.035, .035)

    def warp(x, z):
        u, v = x / width - .5, z / H - .5
        return bend * (4 * v * v - .35) + twist * u * v * 4

    bev = 0.028
    front = [offset(loop, -bev) for loop in loops]
    y0, y1 = BANDS["cream"]
    scale = (y1 - y0 - 8) / H
    uoff = r.random()

    def face_uv(p):
        return (p.x * scale / 1024 + uoff, 1 - (y1 - 4 - p.y * scale) / 1024)

    def v3(p, y):
        return Vector((p.x, y + warp(p.x, p.y), p.y))

    for ring, y, flip in ((front, -T / 2, False), (loops, T / 2, True)):
        flat = [p for loop in ring for p in loop]
        tris = geometry.tessellate_polygon([[Vector((p.x, p.y, 0)) for p in loop] for loop in ring])
        for tri in tris:
            pts = [flat[i] for i in tri]
            if (area(pts) > 0) == flip:
                pts.reverse()
            b.face([v3(p, y) for p in pts], [face_uv(p) for p in pts], "scrap")

    ry0, ry1 = BANDS["rust"]
    for f, o in zip(front, loops):
        run = r.random()
        for i in range(len(o)):
            j = (i + 1) % len(o)
            step = (o[j] - o[i]).length * 0.16
            # folded edge: chamfer strip from the face out to the side, then the side wall
            b.face([v3(f[i], -T / 2), v3(f[j], -T / 2), v3(o[j], -T / 2 + bev), v3(o[i], -T / 2 + bev)],
                   [face_uv(f[i]), face_uv(f[j]), face_uv(o[j]), face_uv(o[i])], "scrap")
            b.face([v3(o[i], -T / 2 + bev), v3(o[j], -T / 2 + bev), v3(o[j], T / 2), v3(o[i], T / 2)],
                   [(run, 1 - (ry0 + 30) / 1024), (run + step, 1 - (ry0 + 30) / 1024),
                    (run + step, 1 - (ry0 + 80) / 1024), (run, 1 - (ry0 + 80) / 1024)], "scrap")
            run += step

    # bolts just inside the outer corners
    placed = []
    for p in offset(loops[0], -0.13):
        if inside(p, loops) and all((p - q).length > 0.42 for q in placed):
            if all(min((p - v).length for v in loop) > 0.08 for loop in loops):
                placed.append(p)
    for p in placed[:6]:
        bolt(b, (p.x, -T / 2 + warp(p.x, p.y), p.y))

    # the light tube round every edge, on stubby clips
    for li, loop in enumerate(loops):
        out = 0.068 if li == 0 else 0.040
        path2 = chamfer(offset(loop, out), 0.055 if li == 0 else 0.035)
        path = []
        for i, p in enumerate(path2):            # extra points so the tube follows the bend
            q = path2[(i + 1) % len(path2)]
            steps = max(1, int((q - p).length / 0.3))
            path += [v3(p.lerp(q, k / steps), -T / 2 - 0.012) for k in range(steps)]
        b.add_tube(path, 0.036 if li == 0 else 0.027, "arc")
        for i in range(0, len(loop), 2):
            j = (i + 1) % len(loop)
            mid = (loop[i] + loop[j]) / 2
            d = (loop[j] - loop[i]).normalized()
            n = Vector((d.y, -d.x))
            b.bar(v3(mid - n * 0.02, -T / 2 + 0.035), v3(mid + n * out, -T / 2 - 0.005), 0.035, 0.03, "steel", "iron")
    return width, warp


def patch(b, x, z, w, h, angle, warp):
    """A rust repair plate bolted over part of a letter."""
    y = -T / 2 + warp(x, z) - 0.014
    rot = Matrix.Rotation(angle, 3, "Y")
    b.box((x, y, z), (w, 0.022, h), "scrap", "rust", rot)
    for sx in (-1, 1):
        off = rot @ Vector((sx * (w / 2 - 0.05), 0, 0))
        bolt(b, (x + off.x, y - 0.008, z + off.z), 0.03)


def build_letters(mats):
    word = "DEADPUMP"
    widths = [GLYPHS[c][0] for c in word]
    total = sum(widths) + GAP * (len(word) - 1)
    tilt = [2.0, -1.6, 1.2, -2.4, 1.8, -1.2, 2.2, 0]
    lift = [0.02, -0.035, 0.03, -0.02, 0.035, -0.03, 0.015, -0.03]
    x = -total / 2
    objs, spans = [], []
    for i, ch in enumerate(word):
        b = Builder()
        width, warp = letter(b, ch, 100 + i)
        if i == 0:
            patch(b, 0.18, 0.62, 0.30, 0.34, math.radians(7), warp)
        if i == 5:
            patch(b, 0.95, 0.72, 0.30, 0.26, math.radians(-9), warp)
        if i == 6:
            patch(b, 0.16, 0.30, 0.27, 0.22, math.radians(5), warp)
        loose = i == len(word) - 1
        if loose:
            # hangs from its top right bolt: the left side has sagged and it leans out a little
            pivot = Vector((0.84, 0, H - 0.1))
            rot = Matrix.Rotation(math.radians(-13), 3, "Y") @ Matrix.Rotation(math.radians(5), 3, "X")
        else:
            pivot = Vector((width / 2, 0, H - 0.1))
            rot = Matrix.Rotation(math.radians(tilt[i]), 3, "Y")
        dest = Vector((x + pivot.x, 0, BASE + lift[i] + pivot.z))
        b.transform(Matrix.Translation(dest) @ rot.to_4x4() @ Matrix.Translation(-pivot))
        objs.append(b.make("L%d" % i, dest, mats))
        spans.append((x, x + width, dest))
        x += width + GAP
    return objs, spans, total


# ---------------------------------------------------------------- scaffold
def build_scaffold(mats, spans, total):
    b = Builder()
    half = total / 2
    post_x = [-half + 0.5, -half + 2.9, -1.25, 1.25, half - 2.9, half - 0.5]
    post_y = 0.5
    rail_y = 0.25
    rails = (BASE + 0.14, BASE + H - 0.12)
    for i, px in enumerate(post_x):
        top = BASE + H + (0.75 if i in (0, 5) else 0.38 + rng.uniform(-.1, .22))
        lean = rng.uniform(-.05, .05)
        b.cylinder((px, post_y, 0), (px + lean, post_y, top), 0.085, 8, "scrap", "rust")
        b.box((px, post_y, 0.04), (0.42, 0.42, 0.08), "steel", "iron")
        for z in rails + (BASE - 1.0, 2.6):
            b.cylinder((px, post_y, z - 0.09), (px, post_y, z + 0.09), 0.122, 8, "steel", "iron")
        b.cylinder((px + lean, post_y, top), (px + lean, post_y, top + 0.06), 0.11, 8, "steel", "iron")
        # rear prop
        b.cylinder((px + 0.02, post_y + 0.06, BASE - 1.0), (px + 0.02, post_y + 2.2, 0.0), 0.055, 6, "scrap", "rust")
        b.box((px + 0.02, post_y + 2.2, 0.035), (0.28, 0.28, 0.07), "steel", "iron")
        b.bar((px, post_y, 2.6), (px + 0.02, post_y + 1.35, 2.3), 0.06, 0.06, "scrap", "rust")
    for n, z in enumerate(rails):
        b.bar((-half - 0.35, rail_y + 0.06, z), (half + 0.35, rail_y + 0.06, z + (0.03 if n else -0.02)),
              0.13, 0.11, "scrap", "rust")
    for z, dz in ((BASE - 1.0, 0.04), (2.6, -0.05)):
        b.bar((post_x[0] - 0.3, post_y - 0.1, z), (post_x[-1] + 0.3, post_y - 0.1, z + dz), 0.09, 0.09, "scrap", "rust")
    # zig-zag braces, crossed in the middle bay
    for i in range(5):
        lo, hi = (post_x[i], post_x[i + 1]) if i % 2 == 0 else (post_x[i + 1], post_x[i])
        b.bar((lo, post_y + 0.07, 0.35), (hi, post_y + 0.07, BASE - 1.05), 0.07, 0.05, "scrap", "rust")
        if i == 2:
            b.bar((hi, post_y + 0.12, 0.35), (lo, post_y + 0.12, BASE - 1.05), 0.07, 0.05, "scrap", "rust")
    # two arms per letter off the rails, with a clamp plate on the rail
    for i, (x0, x1, _dest) in enumerate(spans):
        for z in rails:
            for x in (x0 + 0.18, x1 - 0.18):
                if i == 7 and x < x1 - 0.4:
                    continue
                b.bar((x, rail_y, z), (x, 0.03, z), 0.08, 0.08, "steel", "iron")
                b.box((x, rail_y - 0.01, z), (0.2, 0.04, 0.2), "steel", "iron")
    # what let go: a short chain stub over the loose P, and a snapped arm
    x0 = spans[7][0]
    for k in range(5):
        c = Vector((x0 + 0.2 + 0.012 * k, rail_y - 0.07, rails[1] - 0.06 - 0.1 * k))
        ax = Vector((1, 0, 0)) if k % 2 == 0 else Vector((0, 1, 0))
        loop = [c + ax * math.cos(a) * 0.04 + Vector((0, 0, math.sin(a) * 0.068))
                for a in (2 * math.pi * s / 8 for s in range(8))]
        b.add_tube(loop, 0.014, "steel", "iron", seg=4)
    b.bar((x0 + 0.2, rail_y, rails[0]), (x0 + 0.16, 0.04, rails[0] - 0.12), 0.07, 0.07, "steel", "iron")
    # power cables: droop from the letters' backs down to a fuse box on a post
    box = Vector((post_x[1], post_y - 0.16, 1.5))
    b.box(box, (0.55, 0.2, 0.7), "steel", "iron")
    b.box(box + Vector((0, -0.11, 0.06)), (0.4, 0.03, 0.46), "scrap", "rust")
    for sx, sag, side in ((spans[1][0] + 0.5, 0.55, -0.12), (spans[3][0] + 0.6, 1.2, 0.12), (spans[5][0] + 0.6, 2.2, 0.2)):
        p0 = Vector((sx, 0.18, BASE + 0.12))
        p2 = box + Vector((side, -0.02, 0.36))
        p1 = (p0 + p2) / 2 - Vector((0, 0.05, sag * 1.6))
        p1.z = max(p1.z, 0.6)
        path = [p0 * (1 - t) ** 2 + p1 * 2 * t * (1 - t) + p2 * t * t for t in (k / 14 for k in range(15))]
        b.add_tube(path, 0.035, "scrap", "dark", seg=5, closed=False)
    return b.make("Scaffold", (0, 0, 0), mats)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = {"scrap": material("scrap", (0.55, 0.42, 0.28)), "steel": material("steel", (0.2, 0.22, 0.24)),
            "arc": material("arc", (1.0, 0.55, 0.62))}
    letters, spans, total = build_letters(mats)
    objs = letters + [build_scaffold(mats, spans, total)]
    turn = Matrix.Rotation(math.pi, 4, "Z")
    for ob in objs:
        ob.data.transform(turn)
        ob.location = turn @ ob.location
    bpy.context.view_layer.update()
    tris = 0
    for ob in objs:
        ob.data.calc_loop_triangles()
        tris += len(ob.data.loop_triangles)
        print("PART", ob.name, len(ob.data.loop_triangles))
    print("TRIS", tris, "MATERIALS", len(bpy.data.materials), "WIDTH", round(total, 2))
    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_yup=True, export_apply=True,
                              export_image_format="NONE", export_animations=False)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)


main()
