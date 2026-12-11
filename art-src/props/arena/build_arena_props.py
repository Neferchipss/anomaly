"""Arena props (#861): the BlastShutter (steel shutter slab + bolted frame) and the SpawnChute hood.

Run:  node scripts/agent-tools.mjs blender   with .swarm/blender.json {"script": "art-src/props/arena/build_arena_props.py"}
Writes art-src/props/arena/arena_props.blend and game/art/props/arena/{blast_shutter,spawn_chute_hood}.glb.

Godot coordinates (x right, y up, +z towards the viewer; 1 unit = 1 m). The dimensions match the greybox
boxes in blast_shutter.tscn / spawn_chute.tscn so the unchanged collision still fits the model:
  shutter: doorway 2.4 m wide x 2.8 m tall, centred on x=0, floor at y=0, slab 0.26 m thick (the glb is origin = doorway
  floor centre). Objects: shutter_frame (static), shutter_slab (empty, moves with the AnimatableBody3D) with children
  shutter_slab_body, shutter_chevron_main, shutter_chevron_lower (the chevron shader needs each band's origin at its
  own centre).
  chute: origin = the SpawnChute marker, the mouth faces -Z, the casing runs back to z = 1.85.
Material names are what the scenes override by (see the tscn files); never name a mesh object like a bone.
"""
import math
import os
import sys
import traceback

import bmesh
import bpy
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(ROOT, "..", "..", ".."))
OUT = os.path.join(REPO, "game", "art", "props", "arena")
os.makedirs(OUT, exist_ok=True)

PALETTE = {
    # shutter
    "sh_frame_steel": "383438",
    "sh_track_dark": "211e20",
    "sh_steel": "5c5f67",
    "sh_backing": "33353b",
    "sh_oxide": "63483a",
    "sh_rod": "cdc6b5",
    "sh_lamp": "fff4e0",
    "sh_chevron_main": "eae3cf",
    "sh_chevron_lower": "eae3cf",
    # chute
    "ch_casing": "3e3c40",
    "ch_hood": "595d64",
    "ch_oxide": "6a4d3b",
    "ch_bone": "e7dfcb",
    "ch_cavity": "191619",
    "ch_rod": "cfc8b8",
}


def lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


bpy.ops.wm.read_factory_settings(use_empty=True)
MATS = {}
for _n, _h in PALETTE.items():
    _m = bpy.data.materials.new(_n)
    _m.use_nodes = True
    _b = _m.node_tree.nodes["Principled BSDF"]
    _b.inputs["Base Color"].default_value = tuple(lin(int(_h[i:i + 2], 16) / 255) for i in (0, 2, 4)) + (1,)
    _b.inputs["Roughness"].default_value = 0.9
    MATS[_n] = _m

FACES = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]


def B(p):
    """Godot (x, y, z) -> Blender (x, -z, y); the glTF exporter converts back."""
    return Vector((p[0], -p[2], p[1]))


class Part:
    """One mesh object: geometry gathered per material (slot order = order of first use), built once."""

    def __init__(self, name, origin=(0, 0, 0)):
        self.name = name
        self.origin = Vector(origin)
        self.order = []
        self.geo = {}

    def _add(self, mat, verts, faces):
        if mat not in self.geo:
            self.geo[mat] = ([], [])
            self.order.append(mat)
        vs, fs = self.geo[mat]
        base = len(vs)
        vs.extend(Vector(v) - self.origin for v in verts)
        fs.extend(tuple(base + i for i in f) for f in faces)

    def box(self, size, loc, mat, rot=(0, 0, 0), taper=None):
        """Box centred on loc (Godot coords); rot = (rx, ry, rz) radians. taper = (sx, sy) top-face scale."""
        r = Matrix.Rotation(rot[1], 3, "Y") @ Matrix.Rotation(rot[0], 3, "X") @ Matrix.Rotation(rot[2], 3, "Z")
        c = Vector(loc)
        verts = []
        for sx in (-1, 1):
            for sy in (-1, 1):
                for sz in (-1, 1):
                    k = (taper[0], taper[1]) if (taper and sy > 0) else (1, 1)
                    verts.append(c + r @ Vector((sx * size[0] / 2 * k[0], sy * size[1] / 2, sz * size[2] / 2 * k[1])))
        self._add(mat, verts, FACES)

    def tube(self, p0, p1, r0, mat, r1=None, sides=8, caps=(True, True)):
        r1 = r0 if r1 is None else r1
        p0, p1 = Vector(p0), Vector(p1)
        d = (p1 - p0).normalized()
        u = d.orthogonal().normalized()
        v = d.cross(u)
        verts = []
        for p, rr in ((p0, r0), (p1, r1)):
            for i in range(sides):
                a = math.tau * i / sides
                verts.append(p + (u * math.cos(a) + v * math.sin(a)) * rr)
        faces = [(i, (i + 1) % sides, sides + (i + 1) % sides, sides + i) for i in range(sides)]
        if caps[0]:
            faces.append(tuple(range(sides)))
        if caps[1]:
            faces.append(tuple(range(sides, 2 * sides)))
        self._add(mat, verts, faces)

    def bolt(self, c, axis, mat, r=0.035, h=0.03, sides=6):
        """Hex bolt head standing on the surface at c, sticking out along axis (a unit vector)."""
        c = Vector(c)
        a = Vector(axis)
        self.tube(c, c + a * h, r, mat, sides=sides, caps=(False, True))

    def build(self, collection, parent=None, loc=None):
        me = bpy.data.meshes.new(self.name)
        verts, faces, mat_idx = [], [], []
        for mi, mat in enumerate(self.order):
            vs, fs = self.geo[mat]
            base = len(verts)
            verts.extend(B(v) for v in vs)
            for f in fs:
                faces.append(tuple(base + i for i in f))
                mat_idx.append(mi)
            me.materials.append(MATS[mat])
        me.from_pydata(verts, [], faces)
        for p, mi in zip(me.polygons, mat_idx):
            p.material_index = mi
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        me.update()
        o = bpy.data.objects.new(self.name, me)
        collection.objects.link(o)
        o.location = B(self.origin) if parent is None else B(self.origin) - B(parent.origin)
        if parent is not None:
            o.parent = parent_obj(parent)
        return o

    def tris(self):
        n = 0
        for _m, (_vs, fs) in self.geo.items():
            n += sum(len(f) - 2 for f in fs)
        return n


_PARENTS = {}


def parent_obj(p):
    return _PARENTS[p.name]


# ============================================================================ BlastShutter
def build_shutter(coll):
    # ---------------------------------------------------------------- frame (static)
    fr = Part("shutter_frame")
    for sx in (-1, 1):
        x = sx * 1.38
        # pillar: tall box with a recessed centre web (two flanges) so it reads as an I-beam
        fr.box((0.36, 3.46, 0.14), (x, 1.73, -0.24), "sh_frame_steel")
        fr.box((0.36, 3.46, 0.14), (x, 1.73, 0.24), "sh_frame_steel")
        fr.box((0.2, 3.46, 0.36), (x, 1.73, 0), "sh_frame_steel")
        # inner track rail (the slab rides in it)
        fr.box((0.08, 2.84, 0.34), (sx * 1.21, 1.42, 0), "sh_track_dark")
        # base plate and top bracket: bolted gussets
        fr.box((0.44, 0.24, 0.78), (sx * 1.4, 0.12, 0), "sh_oxide")
        fr.box((0.44, 0.24, 0.78), (sx * 1.42, 2.94, 0), "sh_oxide")
        for bz in (-0.3, 0.3):
            fr.bolt((sx * 1.4, 0.24, bz), (0, 1, 0), "sh_frame_steel", r=0.05, h=0.04)
            fr.bolt((sx * 1.4 + sx * 0.14, 0.24, bz), (0, 1, 0), "sh_frame_steel", r=0.05, h=0.04)
        # bolted flange rows on the front and back faces
        for fz in (-0.31, 0.31):
            for y in (0.55, 0.95, 1.35, 1.75, 2.15, 2.55):
                fr.bolt((x, y, fz), (0, 0, fz / abs(fz)), "sh_frame_steel", r=0.04, h=0.035)
        # hydraulic pistons outside each pillar
        fr.tube((sx * 1.62, 0.12, 0), (sx * 1.62, 1.97, 0), 0.09, "sh_oxide", r1=0.085, sides=10)
        fr.tube((sx * 1.62, 1.97, 0), (sx * 1.62, 3.2, 0), 0.045, "sh_rod", sides=8)
        fr.box((0.12, 0.1, 0.28), (sx * 1.62, 0.08, 0), "sh_frame_steel")
        fr.box((0.26, 0.5, 0.06), (sx * 1.5, 1.05, 0), "sh_frame_steel")   # pillar-to-piston strap
    # lintel hood with a lip, ribs and a drum housing
    fr.box((3.24, 0.68, 0.74), (0, 3.14, 0), "sh_frame_steel")
    fr.box((3.3, 0.1, 0.8), (0, 3.52, 0), "sh_oxide")
    fr.box((3.1, 0.12, 0.8), (0, 2.82, 0), "sh_oxide")
    for x in (-1.2, -0.4, 0.4, 1.2):
        for fz in (-0.38, 0.38):
            fr.box((0.14, 0.5, 0.05), (x, 3.14, fz), "sh_oxide")
    for x in (-1.45, -0.85, -0.25, 0.25, 0.85, 1.45):
        for fz in (-0.405, 0.405):
            fr.bolt((x, 3.4, fz), (0, 0, fz / abs(fz)), "sh_frame_steel", r=0.04, h=0.03)
    # two roller drums behind the lintel faces
    for z in (-0.25, 0.25):
        fr.tube((-1.33, 3.18, z), (1.33, 3.18, z), 0.22, "sh_steel", sides=12)
    # lamp bars (unshaded warm white) + sill
    for z in (-0.37, 0.37):
        fr.box((1.8, 0.07, 0.08), (0, 2.86, z), "sh_lamp")
        fr.box((1.9, 0.12, 0.06), (0, 2.86, z + (0.05 if z > 0 else -0.05)), "sh_track_dark")
    fr.box((2.44, 0.04, 0.56), (0, 0.02, 0), "sh_oxide")
    fr.box((2.44, 0.02, 0.2), (0, 0.05, -0.1), "sh_track_dark")
    frame_o = fr.build(coll)

    # ---------------------------------------------------------------- slab (moves)
    slab_root = bpy.data.objects.new("shutter_slab", None)
    coll.objects.link(slab_root)
    slab_root.empty_display_type = "PLAIN_AXES"
    slab_root.empty_display_size = 0.2
    _PARENTS["shutter_slab"] = slab_root

    class _P:
        name = "shutter_slab"
        origin = Vector((0, 0, 0))

    sb = Part("shutter_slab_body")
    # backing plate and ribbed panel
    sb.box((2.4, 2.8, 0.14), (0, 1.4, 0), "sh_backing")
    for i in range(9):
        y = 0.22 + 0.3 * i
        # each rib is a trapezoid bar, wider at the base: reads as a pressed corrugation
        sb.box((2.38, 0.2, 0.21), (0, y, 0), "sh_steel", taper=(1.0, 0.82))
    # edge clamps and a reinforcing stile each side, with bolts
    for sx in (-1, 1):
        sb.box((0.11, 2.78, 0.24), (sx * 1.14, 1.4, 0), "sh_frame_steel")
        for y in (0.3, 0.7, 1.1, 1.5, 1.9, 2.3, 2.62):
            for fz in (-1, 1):
                sb.bolt((sx * 1.14, y, fz * 0.12), (0, 0, fz), "sh_oxide", r=0.035, h=0.03)
    sb.box((2.4, 0.14, 0.25), (0, 0.07, 0), "sh_oxide")        # bottom bumper
    sb.box((2.4, 0.1, 0.22), (0, 2.75, 0), "sh_frame_steel")   # top beam
    # the chevron bands are separate parts (their own origin = band centre)
    sb_o = sb.build(coll, parent=_P)
    parts = [fr, sb]
    chev = []
    for name, y, h, mat in (("shutter_chevron_main", 1.44, 0.64, "sh_chevron_main"),
                            ("shutter_chevron_lower", 0.34, 0.3, "sh_chevron_lower")):
        c = Part(name, origin=(0, y, 0))
        c.box((2.24, h, 0.245), (0, y, 0), mat)
        co = c.build(coll, parent=_P)
        chev.append(c)
        parts.append(c)
    return parts, [frame_o, slab_root, sb_o]


# ============================================================================ SpawnChute hood
def build_chute(coll):
    h = Part("chute_hood")
    # side walls: slab + raised panels + a bolt row on the inner/outer faces
    for sx in (-1, 1):
        x = sx * 1.15
        h.box((0.3, 2.86, 1.84), (x, 1.43, 0.84), "ch_casing")
        # raised panel plates on the outer face and a vertical weld bead
        for z in (0.2, 0.84, 1.48):
            h.box((0.04, 2.3, 0.5), (sx * 1.32, 1.43, z), "ch_hood")
            for y in (0.5, 1.2, 1.9, 2.4):
                h.bolt((sx * 1.34, y, z - 0.17), (sx, 0, 0), "ch_oxide", r=0.03, h=0.025)
                h.bolt((sx * 1.34, y, z + 0.17), (sx, 0, 0), "ch_oxide", r=0.03, h=0.025)
        # buttress at the mouth
        h.box((0.18, 2.48, 0.32), (sx * 1.26, 1.26, -0.02), "ch_oxide")
        for y in (0.4, 1.0, 1.6, 2.2):
            h.bolt((sx * 1.26, y, -0.18), (0, 0, -1), "ch_casing", r=0.04, h=0.03)
        # dark cavity liner on the inside
        h.box((0.06, 2.52, 1.62), (sx * 0.99, 1.26, 0.82), "ch_cavity")
        # hydraulic actuators along the roof
        h.tube((sx * 1.36, 2.52, 0.16), (sx * 1.36, 2.52, 1.08), 0.075, "ch_oxide", sides=10)
        h.tube((sx * 1.36, 2.52, -0.24), (sx * 1.36, 2.52, 0.36), 0.04, "ch_rod", sides=8)
        # side warning stencil
        h.box((0.08, 0.62, 0.06), (sx * 1.16, 1.82, -0.17), "ch_bone")
    # back wall + liner + floor
    h.box((2.6, 2.86, 0.26), (0, 1.43, 1.72), "ch_casing")
    h.box((2.02, 2.52, 0.06), (0, 1.26, 1.59), "ch_cavity")
    h.box((2.02, 0.04, 1.66), (0, 0.02, 0.82), "ch_cavity")
    for y in (0.5, 1.4, 2.3):
        h.box((2.2, 0.08, 0.04), (0, y, 1.855), "ch_hood")
    # roof hood: slab, deeper lip, a stepped brow
    h.box((2.74, 0.56, 2.02), (0, 2.78, 0.8), "ch_hood")
    h.box((2.84, 0.1, 2.1), (0, 3.09, 0.8), "ch_casing")                    # cap
    h.box((2.58, 0.28, 0.42), (0, 2.68, -0.18), "ch_oxide", rot=(-math.radians(25), 0, 0))   # visor brow
    # grille on the hood's front face: a dark vent recess behind 8 slanted bars
    h.box((2.1, 0.4, 0.06), (0, 2.82, -0.2), "ch_cavity")
    for i in range(8):
        y = 2.65 + 0.045 * 0 + i * 0.043 + 0.0
        h.box((2.0, 0.026, 0.1), (0, 2.64 + i * 0.047, -0.26), "ch_casing", rot=(math.radians(-22), 0, 0))
    h.box((0.06, 0.4, 0.1), (-1.06, 2.82, -0.24), "ch_casing")
    h.box((0.06, 0.4, 0.1), (1.06, 2.82, -0.24), "ch_casing")
    # warning plate on the roof front: bone plate with dark diagonal stripes and four bolts
    h.box((0.74, 0.3, 0.05), (0, 2.92, -0.3), "ch_bone")
    for i in range(5):
        x = -0.28 + i * 0.14
        h.box((0.045, 0.34, 0.056), (x, 2.92, -0.304), "ch_cavity", rot=(0, 0, math.radians(35)))
    for sx in (-1, 1):
        for sy in (-1, 1):
            h.bolt((sx * 0.33, 2.92 + sy * 0.12, -0.325), (0, 0, -1), "ch_casing", r=0.026, h=0.02)
    # roof top stencil bars (as before)
    for sx in (-1, 1):
        h.box((0.46, 0.12, 0.06), (sx * 0.96, 2.97, -0.26), "ch_bone")
    # threshold ramp and a lip stripe
    h.box((2.04, 0.05, 0.44), (0, 0.025, -0.1), "ch_hood")
    h.box((2.04, 0.02, 0.06), (0, 0.06, -0.27), "ch_bone")
    ho = h.build(coll)
    return [h], [ho]


def export(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
        for ch in o.children_recursive:
            ch.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_materials="EXPORT")


def main():
    coll = bpy.context.scene.collection
    s_parts, s_objs = build_shutter(coll)
    c_parts, c_objs = build_chute(coll)
    # move chute out of the shutter's way inside the .blend (export only uses the selection)
    for o in c_objs:
        o.location.x += 8
    shutter_tris = sum(p.tris() for p in s_parts)
    chute_tris = sum(p.tris() for p in c_parts)
    print("TRIS shutter %d  chute hood %d" % (shutter_tris, chute_tris))
    for o in c_objs:
        o.location.x -= 8
    export(s_objs, "blast_shutter")
    export(c_objs, "spawn_chute_hood")
    for o in c_objs:
        o.location.x += 8
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "arena_props.blend"))
    print("OK")


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    raise
