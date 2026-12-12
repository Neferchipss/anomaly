"""Builds the ten Remnant props (D-006, #654): one glb per prop in art-src/props/remnants/glb/.

Run from the repo root:
    blender -b --factory-startup --python art-src/props/remnants/build_remnants.py
Then build the scenes (see README.md): godot --headless --path game -s res://art/props/remnants/build_scenes.gd

Z up, base at z=0, centred on x/y, toe/front toward +Y (Godot -Z). Colour = palette swatch UV:
swatch i sits at u=(i+0.5)/8, v=0.5 of remnant_palette.png. Flat shading, no materials in the glb.
"""
import math
import os
import sys
import traceback

import bmesh
import bpy
from mathutils import Vector, Matrix

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT = os.path.join(ROOT, "art-src", "props", "remnants", "glb")
BONE, BONE_SH, RUST, RUST_DK, INK, TAN, BONE_HI, METAL = range(8)


class Prop:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def face(self, verts, sw):
        try:
            f = self.bm.faces.new(verts)
        except ValueError:
            return None
        u = (sw + 0.5) / 8.0
        for l in f.loops:
            l[self.uv].uv = (u, 0.5)
        return f

    def loft(self, rings, sw, cap0=True, cap1=True, sw_caps=None):
        vr = [[self.bm.verts.new(p) for p in r] for r in rings]
        n = len(vr[0])
        for a, b in zip(vr, vr[1:]):
            for i in range(n):
                self.face([a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]], sw)
        sc = sw if sw_caps is None else sw_caps
        if cap0:
            self.face(list(reversed(vr[0])), sc)
        if cap1:
            self.face(vr[-1], sc)

    def box(self, c, s, sw, rot=None, taper=1.0):
        sx, sy, sz = s[0] / 2, s[1] / 2, s[2] / 2
        base = [(-sx, -sy, -sz), (sx, -sy, -sz), (sx, sy, -sz), (-sx, sy, -sz)]
        top = [(-sx * taper, -sy * taper, sz), (sx * taper, -sy * taper, sz),
               (sx * taper, sy * taper, sz), (-sx * taper, sy * taper, sz)]
        rings = []
        for r in (base, top):
            pts = []
            for q in r:
                v = Vector(q)
                if rot is not None:
                    v = rot @ v
                pts.append(v + Vector(c))
            rings.append(pts)
        self.loft(rings, sw)

    def tube(self, pts, radii, sides, sw, closed_path=False):
        pts = [Vector(q) for q in pts]
        n = len(pts)
        rings = []
        for i, q in enumerate(pts):
            if closed_path:
                d = (pts[(i + 1) % n] - pts[(i - 1) % n]).normalized()
            else:
                d = (pts[min(i + 1, n - 1)] - pts[max(i - 1, 0)]).normalized()
            ref = Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))
            u = d.cross(ref).normalized()
            v = d.cross(u)
            r = radii[i] if isinstance(radii, (list, tuple)) else radii
            rings.append([q + (u * math.cos(math.tau * (k + 0.5) / sides) +
                               v * math.sin(math.tau * (k + 0.5) / sides)) * r for k in range(sides)])
        if closed_path:
            vr = [[self.bm.verts.new(q) for q in r] for r in rings]
            for i in range(n):
                a, b = vr[i], vr[(i + 1) % n]
                for k in range(sides):
                    self.face([a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]], sw)
        else:
            self.loft(rings, sw)

    def lathe(self, prof, sides, sw, cx=0.0, cy=0.0, sx=1.0, sy=1.0, sws=None):
        """Revolve (r, z) profile points; r=0 collapses to a pole. Optional swatch per segment."""
        rings = [[Vector((cx + sx * r * math.cos(math.tau * i / sides),
                          cy + sy * r * math.sin(math.tau * i / sides), z)) for i in range(sides)]
                 for r, z in prof]
        vr = [[self.bm.verts.new(q) for q in r] for r in rings]
        for j, (a, b) in enumerate(zip(vr, vr[1:])):
            s = sws[j] if sws else sw
            r0, r1 = prof[j][0], prof[j + 1][0]
            for i in range(sides):
                if r0 < 1e-6 and r1 < 1e-6:
                    continue
                if r0 < 1e-6:
                    self.face([a[0], b[(i + 1) % sides], b[i]], s)
                elif r1 < 1e-6:
                    self.face([a[i], a[(i + 1) % sides], b[0]], s)
                else:
                    self.face([a[i], a[(i + 1) % sides], b[(i + 1) % sides], b[i]], s)

    def extrude_poly(self, outline, z0, z1, sw, sw_side=None):
        bot = [self.bm.verts.new((x, y, z0)) for x, y in outline]
        top = [self.bm.verts.new((x, y, z1)) for x, y in outline]
        n = len(outline)
        for i in range(n):
            self.face([bot[i], bot[(i + 1) % n], top[(i + 1) % n], top[i]], sw if sw_side is None else sw_side)
        self.face(list(reversed(bot)), sw)
        self.face(top, sw)

    def finish(self):
        bm = self.bm
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
        zs = [v.co.z for v in bm.verts]
        xs = [v.co.x for v in bm.verts]
        ys = [v.co.y for v in bm.verts]
        off = Vector(((max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2, min(zs)))
        bmesh.ops.translate(bm, verts=bm.verts[:], vec=-off)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        me = bpy.data.meshes.new(self.name)
        bm.to_mesh(me)
        for q in me.polygons:
            q.use_smooth = False
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob, len(me.polygons), tuple(round(d, 3) for d in ob.dimensions)


def circle_pts(r, n, z=0.0, cx=0.0, cy=0.0):
    return [(cx + r * math.cos(math.tau * i / n), cy + r * math.sin(math.tau * i / n), z) for i in range(n)]


def rot_x(a): return Matrix.Rotation(a, 3, "X")
def rot_z(a): return Matrix.Rotation(a, 3, "Z")


def _sq(v):
    return math.copysign(abs(v) ** 0.6, v)


def rounded_rect(w, h, r, seg=3):
    pts = []
    for (cx, cy, a0) in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90),
                         (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for k in range(seg + 1):
            a = math.radians(a0 + 90 * k / seg)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


# --------------------------------------------------------------------------- props

def ration_tag():
    p = Prop("ration_tag")
    w, h, t = 0.10, 0.165, 0.008
    body = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2 - 0.035), (w / 2 - 0.03, h / 2),
            (-w / 2 + 0.03, h / 2), (-w / 2, h / 2 - 0.035)]
    p.extrude_poly(body, 0, t, BONE, sw_side=BONE_SH)
    for bw, y in ((0.062, -0.012), (0.05, -0.034), (0.062, -0.056)):
        p.box((0, y, t + 0.002), (bw, 0.012, 0.004), INK)
    p.box((0, 0.028, t + 0.002), (0.034, 0.022, 0.004), RUST)
    p.box((w / 2 - 0.022, -h / 2 + 0.022, t + 0.0015), (0.034, 0.034, 0.003), RUST_DK, rot=rot_z(0.5))
    gy = h / 2 - 0.026
    p.tube(circle_pts(0.012, 10, t + 0.002, 0, gy), 0.0035, 4, METAL, closed_path=True)
    loop = []
    for i in range(14):
        a = math.tau * i / 14
        loop.append((0.015 + 0.03 * math.cos(a), gy + 0.02 + 0.03 * math.sin(a), 0.004 + 0.012 * math.sin(a * 2) ** 2))
    p.tube(loop, 0.0028, 4, TAN, closed_path=True)
    return p.finish()


def boot():
    p = Prop("boot")
    toe = [(0.036 * math.cos(math.pi * i / 9), 0.065 + 0.03 * math.sin(math.pi * i / 9)) for i in range(10)]
    heel = [(0.034 * math.cos(math.pi + math.pi * i / 9), -0.06 + 0.04 * math.sin(math.pi + math.pi * i / 9)) for i in range(10)]
    p.extrude_poly(toe + heel, 0.0, 0.016, RUST_DK, sw_side=INK)
    secs = [(-0.098, 0.030, 0.050), (-0.075, 0.036, 0.105), (-0.04, 0.036, 0.10), (-0.012, 0.034, 0.062),
            (0.025, 0.034, 0.040), (0.062, 0.033, 0.034), (0.092, 0.026, 0.022), (0.108, 0.012, 0.012)]
    vr = []
    for y, hw, hh in secs:
        vr.append([p.bm.verts.new((hw * _sq(math.cos(math.pi * k / 6)), y, 0.016 + hh * _sq(math.sin(math.pi * k / 6))))
                   for k in range(7)])
    for j, (a, b) in enumerate(zip(vr, vr[1:])):
        sw = RUST if j >= 4 else BONE_SH
        for i in range(6):
            p.face([a[i], a[i + 1], b[i + 1], b[i]], sw)
        p.face([a[6], b[6], b[0], a[0]], INK)
    p.face(vr[0], BONE_SH)
    p.face(list(reversed(vr[-1])), RUST)
    p.box((0, -0.058, 0.016 + 0.1), (0.058, 0.05, 0.004), INK)  # dark opening
    for i, y in enumerate((-0.012, 0.012, 0.036)):
        p.box((0, y, 0.016 + (0.056 - 0.02 * i) + 0.005), (0.05, 0.007, 0.006), BONE_HI, rot=rot_x(-0.25))
    p.tube([(0.02, 0.0, 0.07), (0.05, 0.0, 0.05), (0.075, 0.01, 0.025), (0.085, 0.02, 0.008)], 0.0028, 4, BONE_HI)
    p.box((0.0, -0.1, 0.05), (0.03, 0.006, 0.03), RUST_DK)
    return p.finish()


def wedding_wire():
    p = Prop("wedding_wire")
    R, n = 0.07, 36
    tilt = rot_x(math.radians(14))
    for strand in (0, 1):
        pts = []
        for i in range(n):
            a = math.tau * i / n
            ph = a * 7 + strand * math.pi
            rr = R + 0.006 * math.cos(ph)
            pts.append(tilt @ Vector((rr * math.cos(a), rr * math.sin(a), 0.006 * math.sin(ph))))
        p.tube(pts, 0.0052, 4, BONE if strand == 0 else RUST, closed_path=True)
    for s, ang in ((0, 0.08), (1, -0.08)):
        base = Vector((R * math.cos(ang), R * math.sin(ang), 0))
        d = Vector((0.032, 0.012 * (1 if s else -1), 0.012 * (1 if s else 0)))
        p.tube([tilt @ base, tilt @ (base + d * 0.5), tilt @ (base + d)], 0.0052, 4, BONE if s == 0 else RUST)
    p.box((0, -R, 0.0), (0.016, 0.016, 0.014), INK, rot=tilt)  # knot of thread
    return p.finish()


def work_card():
    p = Prop("work_card")
    w, h, t = 0.115, 0.165, 0.005
    y0, y1 = -0.062, -0.044
    p.extrude_poly([(-w / 2, y1), (w / 2, y1), (w / 2, h / 2 - 0.03), (w / 2 - 0.03, h / 2), (-w / 2, h / 2)],
                   0, t, BONE, sw_side=BONE_SH)
    p.extrude_poly([(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, y0), (-w / 2, y0)], 0, t, BONE, sw_side=BONE_SH)
    left = -w / 2
    for hx in [-0.040 + i * 0.020 for i in range(5)]:   # five square punches along the attendance row
        p.extrude_poly([(left, y0), (hx - 0.0065, y0), (hx - 0.0065, y1), (left, y1)], 0, t, BONE, sw_side=BONE_SH)
        left = hx + 0.0065
    p.extrude_poly([(left, y0), (w / 2, y0), (w / 2, y1), (left, y1)], 0, t, BONE, sw_side=BONE_SH)
    p.box((-0.02, 0.028, t + 0.0015), (0.052, 0.058, 0.003), INK)
    for y in (0.05, 0.033, 0.016):
        p.box((0.032, y, t + 0.0015), (0.03, 0.008, 0.003), TAN)
    p.box((0.0, -0.03, t + 0.0015), (0.09, 0.008, 0.003), RUST_DK)
    p.box((w / 2 - 0.018, -h / 2 + 0.024, t + 0.0012), (0.036, 0.04, 0.0025), RUST, rot=rot_z(0.4))
    p.tube(circle_pts(0.009, 10, t + 0.002, 0.0, h / 2 - 0.016), 0.0032, 4, INK, closed_path=True)
    return p.finish()


def radio_battery():
    p = Prop("radio_battery")
    w, d, h = 0.07, 0.05, 0.135

    def rr(z, c=0.007):
        return [Vector(q) for q in
                [(w / 2 - c, d / 2, z), (w / 2, d / 2 - c, z), (w / 2, -d / 2 + c, z), (w / 2 - c, -d / 2, z),
                 (-w / 2 + c, -d / 2, z), (-w / 2, -d / 2 + c, z), (-w / 2, d / 2 - c, z), (-w / 2 + c, d / 2, z)]]
    p.loft([rr(0), rr(0.03)], RUST_DK, cap1=False)
    p.loft([rr(0.03), rr(0.095)], BONE, cap0=False, cap1=False)
    p.loft([rr(0.095), rr(h)], METAL, cap0=False)
    p.box((0, -d / 2 - 0.0008, 0.062), (0.05, 0.002, 0.012), INK)
    p.box((0, -d / 2 - 0.0008, 0.044), (0.034, 0.002, 0.008), RUST)
    p.box((w / 2 - 0.004, 0.0, 0.1), (0.003, 0.03, 0.04), RUST, taper=0.7)
    for x, r in ((-0.016, 0.0125), (0.016, 0.0085)):
        p.lathe([(r, h), (r, h + 0.012), (r * 0.7, h + 0.015), (0, h + 0.015)], 8, METAL, cx=x)
    p.tube([(0.016, 0.0, h + 0.012), (0.03, 0.01, h + 0.03), (0.02, 0.03, h + 0.032), (0.0, 0.035, h + 0.02)],
           0.0028, 4, RUST)
    return p.finish()


def tin_cup():
    p = Prop("tin_cup")
    ro, ri, h = 0.045, 0.040, 0.095
    prof = [(0.0, 0.0), (ro * 0.88, 0.0), (ro * 0.9, 0.008), (ro, 0.02), (ro * 1.02, h - 0.012), (ro * 1.07, h - 0.006),
            (ro * 1.07, h), (ri * 1.03, h), (ri * 1.02, h - 0.01), (ri * 0.92, 0.022), (0.0, 0.016)]
    p.lathe(prof, 12, METAL, sws=[RUST_DK, RUST_DK, METAL, METAL, METAL, BONE, BONE_SH, BONE_SH, BONE_SH, INK])
    hp = [(ro * 1.02 + 0.035 * math.cos(math.radians(-90 + 180 * i / 8)) + 0.002, 0.0,
           0.052 + 0.033 * math.sin(math.radians(-90 + 180 * i / 8))) for i in range(9)]
    p.tube(hp, 0.0045, 4, METAL)
    p.box((-ro * 1.0, 0.0, h - 0.025), (0.004, 0.025, 0.015), RUST_DK)
    return p.finish()


def spectacles():
    p = Prop("spectacles")
    R, sep = 0.032, 0.043
    for x in (-sep, sep):
        p.tube(circle_pts(R, 16, 0.006, x, 0.0), 0.0052, 4, TAN, closed_path=True)
    p.lathe([(0.0, 0.0035), (R - 0.002, 0.0035), (R - 0.002, 0.0045)], 16, BONE_HI, cx=sep, cy=0.0)  # the one lens left
    p.tube([(-sep + R, 0.0, 0.006), (0.0, 0.006, 0.012), (sep - R, 0.0, 0.006)], 0.0045, 4, METAL)
    p.tube([(-sep - R, 0.0, 0.006), (-sep - R - 0.006, -0.025, 0.006), (-sep - R - 0.002, -0.055, 0.006),
            (-sep - R + 0.012, -0.075, 0.0045)], 0.0042, 4, METAL)
    p.tube([(sep + R, 0.0, 0.006), (sep + R + 0.025, -0.02, 0.006), (sep + R + 0.06, -0.014, 0.006),
            (sep + R + 0.075, 0.012, 0.0045)], 0.0042, 4, METAL)
    p.box((0, 0.006, 0.0105), (0.014, 0.01, 0.007), RUST)  # tape on the bridge
    return p.finish()


def key_ring():
    p = Prop("key_ring")
    p.tube(circle_pts(0.03, 16, 0.006, 0, 0), 0.0055, 4, METAL, closed_path=True)
    for i, (deg, ln, sw) in enumerate([(100, 0.085, BONE_SH), (160, 0.075, RUST), (225, 0.095, METAL), (290, 0.07, TAN)]):
        a = math.radians(deg)
        c, s = math.cos(a), math.sin(a)
        z = 0.006 + 0.002 * (i % 2) + 0.003
        bc = (0.044 * c, 0.044 * s)
        p.tube(circle_pts(0.012, 10, z, bc[0], bc[1]), 0.0055, 4, sw, closed_path=True)
        sx0, sy0 = bc[0] + 0.012 * c, bc[1] + 0.012 * s
        p.box((sx0 + ln / 2 * c, sy0 + ln / 2 * s, z), (ln, 0.012, 0.008), sw, rot=rot_z(a))
        for k in range(3):
            along = min(ln * 0.55 + 0.02 * k, ln)  # past the shaft end a tooth floats free
            tx = sx0 + along * c - 0.009 * s
            ty = sy0 + along * s + 0.009 * c
            p.box((tx, ty, z), (0.011, 0.012, 0.008), sw, rot=rot_z(a))
    return p.finish()


def spoon():
    p = Prop("spoon")
    prof = [(0.0, 0.0), (0.012, 0.0015), (0.026, 0.008), (0.03, 0.017), (0.0305, 0.021),
            (0.027, 0.021), (0.024, 0.013), (0.012, 0.0075), (0.0, 0.0065)]
    p.lathe(prof, 12, METAL, cx=0.0, cy=0.06, sx=0.82, sy=1.0,
            sws=[METAL, METAL, METAL, BONE_SH, BONE_SH, INK, INK, INK])
    # the first two points run a narrow neck up into the bowl's near wall (#1717)
    pts = [(0.0, 0.034, 0.016), (0.0, 0.018, 0.0145),
           (0.0, 0.0, 0.014), (0.0, -0.05, 0.012), (0.0, -0.09, 0.012), (0.0, -0.125, 0.02), (0.0, -0.135, 0.034)]
    widths = [0.0065, 0.0048, 0.010, 0.0085, 0.0095, 0.012, 0.0115]
    rings = [[Vector((-wd, y, z + 0.0016)), Vector((wd, y, z + 0.0016)), Vector((wd, y, z - 0.0016)),
              Vector((-wd, y, z - 0.0016))] for (x, y, z), wd in zip(pts, widths)]
    p.loft(rings, METAL)  # handle, bent up at the end
    p.box((0.0, -0.05, 0.0105), (0.008, 0.04, 0.0014), RUST)
    return p.finish()


def dog_tag():
    p = Prop("dog_tag")
    w, h, t = 0.052, 0.082, 0.0035
    p.extrude_poly(rounded_rect(w, h, 0.012, 3), 0, t, METAL, sw_side=BONE_SH)
    p.tube(circle_pts(0.0065, 8, t + 0.0015, 0, h / 2 - 0.013), 0.002, 4, INK, closed_path=True)
    for y, bw in ((0.014, 0.036), (0.0, 0.03), (-0.014, 0.036), (-0.028, 0.022)):
        p.box((0, y, t + 0.001), (bw, 0.006, 0.002), INK)
    p.box((w / 2 - 0.008, -h / 2 + 0.01, t + 0.0008), (0.016, 0.016, 0.0016), RUST, rot=rot_z(0.4))
    n = 15
    cy = h / 2 - 0.013 + 0.05  # the loop's lowest point runs through the tag's hole
    loop = [(0.06 * math.cos(math.tau * i / n), cy + 0.05 * math.sin(math.tau * i / n), 0.005) for i in range(n)]
    p.tube(loop, 0.0028, 4, METAL, closed_path=True)  # the wire the balls sit on
    for i in range(n):  # ball chain, a loose loop beside the tag
        sx, sy, sz, r = *loop[i], 0.0052
        p.lathe([(0, sz - r), (r, sz - r * 0.3), (r, sz + r * 0.3), (0, sz + r)], 5,
                METAL if i % 6 else BONE_SH, cx=sx, cy=sy)
    return p.finish()


BUILDERS = [ration_tag, boot, wedding_wire, work_card, radio_battery, tin_cup, spectacles, key_ring, spoon, dog_tag]


def main():
    os.makedirs(OUT, exist_ok=True)
    report = []
    for fn in BUILDERS:
        for ob in list(bpy.data.objects):
            bpy.data.objects.remove(ob, do_unlink=True)
        ob, tris, dims = fn()
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, ob.name + ".glb"), export_format="GLB",
                                  use_selection=True, export_materials="NONE", export_yup=True,
                                  export_normals=True, export_apply=True)
        report.append((ob.name, tris, dims))
        print("BUILT", ob.name, tris, "tris", dims)
    with open(os.path.join(ROOT, "art-src", "props", "remnants", "report.txt"), "w") as f:
        for n, t, d in report:
            f.write("%s\t%d\t%s\n" % (n, t, d))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    raise
