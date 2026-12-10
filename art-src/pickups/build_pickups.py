"""Builds the five consumable pickups (#859): one glb each in game/art/pickups/, one .blend in art-src/pickups/.

Run from the repo root:
    node scripts/agent-tools.mjs blender   (.swarm/blender.json = {"script":"art-src/pickups/build_pickups.py"})

Z up in Blender, base at z=0, centred on x/y, front toward +Y (Godot -Z). One mesh, no materials in the glb:
colour = palette swatch UV (swatch i at u=(i+0.5)/12 of pickup_palette.png); the scene supplies the material.
"""
import math
import os
import sys
import traceback

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "game", "art", "pickups")
BONE, BONE_SH, INK, BLUE, OLIVE, OLIVE_DK, UMBER, UMBER_DK, CANVAS, CANVAS_DK, METAL, BONE_HI = range(12)
NSW = 12


class Prop:
    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.uv = self.bm.loops.layers.uv.new("UVMap")

    def _paint(self, before, sw):
        u = (sw + 0.5) / NSW
        for f in self.bm.faces:
            if f not in before:
                for l in f.loops:
                    l[self.uv].uv = (u, 0.5)

    def box(self, c, s, sw, bevel=0.0, rot=None):
        before = set(self.bm.faces)
        res = bmesh.ops.create_cube(self.bm, size=1.0)
        verts = res["verts"]
        bmesh.ops.scale(self.bm, vec=s, verts=verts, space=Matrix.Identity(4))
        if bevel > 0:
            edges = list({e for v in verts for e in v.link_edges})
            bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=1, affect="EDGES")
            verts = [v for v in self.bm.verts if any(f not in before for f in v.link_faces)]
        self._place(verts, c, rot)
        self._paint(before, sw)

    def cyl(self, c, r, h, sides, sw, r2=None, rot=None, caps=True):
        """Cylinder or cone along local Z, centred at c; r2 = radius at the top (default r)."""
        before = set(self.bm.faces)
        res = bmesh.ops.create_cone(self.bm, cap_ends=caps, segments=sides, radius1=r,
                                    radius2=r if r2 is None else r2, depth=h)
        self._place(res["verts"], c, rot)
        self._paint(before, sw)

    def rod(self, a, b, r, sides, sw):
        a, b = Vector(a), Vector(b)
        d = b - a
        rot = d.to_track_quat("Z", "Y").to_matrix().to_4x4()
        self.cyl((a + b) / 2, r, d.length, sides, sw, rot=rot)

    def _place(self, verts, c, rot):
        if rot is not None:
            bmesh.ops.transform(self.bm, matrix=rot, verts=verts)
        bmesh.ops.translate(self.bm, vec=Vector(c), verts=verts)

    def finish(self):
        me = bpy.data.meshes.new(self.name)
        self.bm.normal_update()
        self.bm.to_mesh(me)
        self.bm.free()
        for p in me.polygons:
            p.use_smooth = False
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


def health(name, w, d, h, k):
    """First-aid case: bone body, blue cross on both faces, ink latch and handle. w x d x h, k = detail scale."""
    p = Prop(name)
    p.box((0, 0, h / 2), (w, d, h), BONE, bevel=0.025 * k)
    p.box((0, 0, h * 0.70), (w * 1.02, d * 1.02, 0.035 * k), BONE_SH)           # lid seam
    for side in (1, -1):
        y = side * (d / 2 + 0.006 * k)
        arm, th = 0.46 * h, 0.16 * h
        p.box((0, y, h * 0.35), (th, 0.02 * k, arm), BLUE)
        p.box((0, y, h * 0.35), (arm, 0.02 * k, th), BLUE)
    p.box((0, d / 2 + 0.012 * k, h * 0.70), (0.14 * w, 0.05 * k, 0.10 * h), INK)  # latch
    p.box((0, 0, h + 0.03 * k), (0.34 * w, 0.05 * k, 0.05 * k), INK)             # handle bar
    for sx in (-1, 1):
        p.box((sx * 0.17 * w, 0, h + 0.012 * k), (0.05 * k, 0.05 * k, 0.04 * k), INK)
        p.box((sx * w / 2, 0, h * 0.5), (0.03 * k, d * 0.9, h * 0.9), METAL)     # side straps
    return p.finish()


def rounds(p, x0, x1, ys, z0, r, hgt, sides=8):
    n = max(1, int(round((x1 - x0) / (2 * r + 0.004))))
    step = (x1 - x0) / n
    for y in ys:
        for i in range(n):
            x = x0 + step * (i + 0.5)
            p.cyl((x, y, z0 + hgt / 2), r, hgt, sides, METAL)
            p.cyl((x, y, z0 + hgt + r * 0.5), r, r, sides, BONE, r2=r * 0.15)


def ammo_rifle(name):
    """Long olive tin with an open top full of upright rounds, bone label, ink handle. 0.84 x 0.40."""
    p = Prop(name)
    w, d, h = 0.84, 0.40, 0.30
    p.box((0, 0, h / 2), (w, d, h), OLIVE, bevel=0.02)
    p.box((0, 0, h * 0.55), (w + 0.02, d + 0.02, 0.03), OLIVE_DK)                # rim
    for sx in (-1, 1):
        p.box((sx * w * 0.32, 0, h / 2), (0.06, d + 0.016, h + 0.016), OLIVE_DK)  # straps
    p.box((0, d / 2 + 0.006, h * 0.45), (0.30, 0.02, 0.12), BONE)                # label
    rounds(p, -w / 2 + 0.06, w / 2 - 0.06, (-0.08, 0.08), h * 0.55, 0.036, 0.09)
    p.box((0, 0, h + 0.075), (0.30, 0.05, 0.05), INK)                            # handle bar
    for sx in (-1, 1):
        p.box((sx * 0.14, 0, h + 0.05), (0.05, 0.05, 0.05), INK)
    return p.finish()


def ammo_volley(name):
    """Fat umber drum tin with four big shells standing in the top, bone band. 0.6 wide, ~0.65 tall."""
    p = Prop(name)
    r, h = 0.30, 0.36
    p.cyl((0, 0, h / 2), r, h, 12, UMBER, r2=r * 0.97)
    p.cyl((0, 0, h * 0.5), r * 1.03, 0.07, 12, BONE)                             # band
    p.cyl((0, 0, 0.03), r * 1.04, 0.06, 12, UMBER_DK)                            # foot
    p.cyl((0, 0, h + 0.015), r * 1.04, 0.05, 12, UMBER_DK)                       # rim
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * 0.125, sy * 0.125
            p.cyl((x, y, h + 0.12), 0.1, 0.24, 10, METAL)
            p.cyl((x, y, h + 0.07), 0.104, 0.05, 10, BONE_SH)
            p.cyl((x, y, h + 0.27), 0.1, 0.09, 10, BONE, r2=0.035)
    return p.finish()


def satchel(name):
    """Canvas pouch: body, sloped flap, ink strap and buckle, a bone fuse with a lit tip. ~0.5 x 0.3 x 0.65."""
    p = Prop(name)
    w, d, h = 0.50, 0.30, 0.34
    p.box((0, 0, h / 2), (w, d, h), CANVAS, bevel=0.05)
    tilt = Matrix.Rotation(math.radians(-14), 4, "X")
    p.box((0, -0.01, h + 0.01), (w * 1.02, d * 1.04, 0.07), CANVAS_DK, bevel=0.02, rot=tilt)  # flap
    p.box((0, d / 2 + 0.008, h * 0.55), (0.09, 0.02, h * 0.95), INK)             # strap
    p.box((0, d / 2 + 0.02, h * 0.62), (0.12, 0.03, 0.08), METAL)                # buckle
    p.box((0, -d / 2 - 0.008, h * 0.5), (w * 0.96, 0.02, 0.07), CANVAS_DK)       # back band
    for sx in (-1, 1):
        p.box((sx * (w / 2 + 0.01), 0, h * 0.45), (0.025, d * 0.8, h * 0.8), CANVAS_DK)  # side gussets
    pts = [(0.10, 0.0, h + 0.06), (0.16, 0.0, h + 0.14), (0.14, 0.0, h + 0.24), (0.06, 0.0, h + 0.30),
           (-0.02, 0.0, h + 0.27), (-0.04, 0.0, h + 0.20)]
    for a, b in zip(pts, pts[1:]):
        p.rod(a, b, 0.022, 6, BONE_SH)
    p.cyl((-0.04, 0.0, h + 0.225), 0.03, 0.05, 6, INK)
    p.cyl((-0.04, 0.0, h + 0.27), 0.04, 0.05, 6, BONE_HI, r2=0.01)               # spark tip
    return p.finish()


def tris(ob):
    me = ob.data
    me.calc_loop_triangles()
    return len(me.loop_triangles)


def export(ob, fn):
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, fn), export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_materials="NONE")


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    items = [
        (health("health_small", 0.44, 0.24, 0.38, 0.8), "health_small.glb"),
        (health("health_large", 0.64, 0.34, 0.56, 1.1), "health_large.glb"),
        (ammo_rifle("ammo_rifle"), "ammo_rifle.glb"),
        (ammo_volley("ammo_volley"), "ammo_volley.glb"),
        (satchel("satchel"), "satchel.glb"),
    ]
    lines = []
    for ob, fn in items:
        export(ob, fn)
        dim = ob.dimensions
        lines.append("%s: %d tris, %.2f x %.2f x %.2f m" % (fn, tris(ob), dim.x, dim.y, dim.z))
    for i, (ob, _) in enumerate(items):
        ob.location.x = i * 1.2
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "art-src", "pickups", "pickups.blend"))
    with open(os.path.join(ROOT, "art-src", "pickups", "report.txt"), "w") as f:
        f.write("\n".join(lines) + "\n")
    print("\n".join(lines))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
