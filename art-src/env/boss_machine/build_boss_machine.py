"""The vast machine seen through the boss hall's ceiling oculi (#1116): one 20 m tile of gears, chain and pistons.

Run:  node scripts/agent-tools.mjs blender   with .swarm/blender.json = {"script": "art-src/env/boss_machine/build_boss_machine.py"}
Saves boss_machine.blend and exports game/art/env/level5/boss_machine/boss_machine.glb.

Coordinates below are GODOT ones (x along the band, y up, z across); 1 unit = 1 m. It is seen from BELOW, so the
moving parts sit around y = 0 and the dark rib plates close it off above (y 1.5 - 2.7).
The tile spans x -10..10 and repeats every 20 m. Anything that hangs over an end (gear_3, a chain link) lands in a
space the neighbouring tile leaves free, so two copies end to end show no seam.
Glb nodes (pivots matter to boss_machine.gd): band, chain, gear_0..3 (pivot = axle), piston_0..1 (pivot = ram face).
One material, `boss_machine_palette`: every face's UV sits on one swatch of a tiny palette image. Bevel faces
get the `worn` swatch, which is the worn-edge treatment.
Team art: the louvre plates and the support posts are the artists' base08 kit pieces, refitted and re-swatched.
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
OUT = os.path.join(REPO, "game", "art", "env", "level5", "boss_machine")
KIT = os.path.join(REPO, "game", "art", "env", "kit_base08")

TILE = 20.0
# Wreck maroon-brown iron. No amber, cyan, red or acid green (art bible, reserved colours).
PALETTE = [
    ("void", "170f10"),
    ("plate", "2c1c1d"),
    ("plate_b", "3b2527"),
    ("rib", "4e312d"),
    ("gear", "74443a"),
    ("gear_dark", "5a3932"),
    ("chain", "66504a"),
    ("steel", "5e5855"),
    ("worn", "a8846e"),
]
SWATCH = {name: i for i, (name, _) in enumerate(PALETTE)}


def B(p):
    """Godot point -> Blender point."""
    return Vector((p[0], -p[2], p[1]))


def swatch_uv(name):
    return ((SWATCH[name] + 0.5) / len(PALETTE), 0.5)


class Part:
    """One glb node: pieces are bevelled on their own, then merged around the pivot."""

    def __init__(self, name, pivot=(0.0, 0.0, 0.0)):
        self.name = name
        self.pivot = B(pivot)
        self.verts = []
        self.faces = []
        self.uvs = []

    def add_bmesh(self, bm, color, bevel):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        worn = set()
        if bevel > 0.0:
            edges = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(50)]
            res = bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=1, affect="EDGES", profile=0.5,
                                  clamp_overlap=True)
            worn = set(res["faces"])
        bm.verts.index_update()
        base = len(self.verts)
        self.verts.extend(v.co - self.pivot for v in bm.verts)
        for f in bm.faces:
            self.faces.append([base + v.index for v in f.verts])
            self.uvs.append(swatch_uv("worn" if f in worn else color))
        bm.free()

    def mesh(self, verts, faces, color, bevel=0.0):
        bm = bmesh.new()
        made = [bm.verts.new(B(v)) for v in verts]
        for f in faces:
            bm.faces.new([made[i] for i in f])
        self.add_bmesh(bm, color, bevel)

    def box(self, center, size, color, bevel=0.07, yaw=0.0, open_x=False):
        cx, cy, cz = center
        hx, hy, hz = size[0] / 2, size[1] / 2, size[2] / 2
        c, s = math.cos(yaw), math.sin(yaw)
        verts = []
        for y in (-hy, hy):
            for x, z in ((-hx, -hz), (hx, -hz), (hx, hz), (-hx, hz)):
                verts.append((cx + x * c + z * s, cy + y, cz - x * s + z * c))
        faces = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
        if open_x:  # runs on into the next tile: no end caps, or the ink hull draws a line at the join
            faces = [f for f in faces if f not in ((1, 5, 6, 2), (3, 7, 4, 0))]
        self.mesh(verts, faces, color, bevel)

    def prism(self, center, radius, height, color, sides=12, axis="y", bevel=0.05):
        verts = []
        for end in (-height / 2, height / 2):
            for i in range(sides):
                a = math.tau * i / sides
                u, v = radius * math.cos(a), radius * math.sin(a)
                p = (u, end, v) if axis == "y" else (u, v, end) if axis == "z" else (end, u, v)
                verts.append(tuple(center[k] + p[k] for k in range(3)))
        faces = [tuple(range(sides)), tuple(range(2 * sides - 1, sides - 1, -1))]
        for i in range(sides):
            j = (i + 1) % sides
            faces.append((i, i + sides, j + sides, j))
        self.mesh(verts, faces, color, bevel)

    def ring(self, outer, inner, y0, y1, color, bevel=0.07):
        """Closed band between two matching (x, z) loops, from height y0 to y1."""
        n = len(outer)
        verts = [(x, y, z) for loop, y in ((outer, y0), (inner, y0), (outer, y1), (inner, y1)) for x, z in loop]
        o0, i0, o1, i1 = 0, n, 2 * n, 3 * n
        faces = []
        for a in range(n):
            b = (a + 1) % n
            faces.append((o0 + a, o0 + b, i0 + b, i0 + a))
            faces.append((o1 + a, i1 + a, i1 + b, o1 + b))
            faces.append((o0 + a, o1 + a, o1 + b, o0 + b))
            faces.append((i0 + a, i0 + b, i1 + b, i1 + a))
        self.mesh(verts, faces, color, bevel)

    def build(self, mat):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata(self.verts, [], self.faces)
        uv = me.uv_layers.new(name="UVMap")
        for poly, st in zip(me.polygons, self.uvs):
            for li in poly.loop_indices:
                uv.data[li].uv = st
        me.materials.append(mat)
        # Smooth normals keep the ink hull closed; the shader derives flat facets for the light bands.
        for poly in me.polygons:
            poly.use_smooth = True
        me.update()
        ob = bpy.data.objects.new(self.name, me)
        ob.location = self.pivot
        bpy.context.scene.collection.objects.link(ob)
        return ob


# ------------------------------------------------------------------ team kit pieces
def kit_mesh(piece):
    """The artists' base08 piece as welded (verts, faces) in Blender space, centred on its bounding box."""
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(KIT, piece + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    bm = bmesh.new()
    for o in new:
        if o.type != "MESH":
            continue
        tmp = o.data.copy()
        tmp.transform(o.matrix_world)
        bm.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.002)
    bm.verts.index_update()
    verts = [v.co.copy() for v in bm.verts]
    faces = [[v.index for v in f.verts] for f in bm.faces]
    bm.free()
    for o in new:
        bpy.data.objects.remove(o)
    lo = Vector([min(v[k] for v in verts) for k in range(3)])
    hi = Vector([max(v[k] for v in verts) for k in range(3)])
    mid = (lo + hi) / 2
    return [v - mid for v in verts], faces, hi - lo


def place_kit(part, data, center, size, color):
    """Fits a kit piece into a Godot-space box: its shortest side goes to the box's shortest side, and so on."""
    verts, faces, dims = data
    want = (size[0], size[2], size[1])  # Blender axes
    src = sorted(range(3), key=lambda k: dims[k])
    dst = sorted(range(3), key=lambda k: want[k])
    rot = Matrix.Identity(3)
    for k in range(3):
        rot[k] = (0.0, 0.0, 0.0)
    for s, d in zip(src, dst):
        rot[d][s] = want[d] / max(dims[s], 1e-4)
    if rot.determinant() < 0:
        rot[dst[2]] = -rot[dst[2]]
    c = B(center)
    base = len(part.verts)
    part.verts.extend(rot @ v + c - part.pivot for v in verts)
    for f in faces:
        part.faces.append([base + i for i in f])
        part.uvs.append(swatch_uv(color))


# ------------------------------------------------------------------ machine
def circle(cx, cz, radius, angles):
    # Godot +yaw turns +x towards -z.
    return [(cx + radius * math.cos(a), cz - radius * math.sin(a)) for a in angles]


def gear(name, x, z, pitch_r, teeth, phase, color, spokes):
    p = Part(name, (x, 0.0, z))
    module = 2 * pitch_r / teeth
    tip, root = pitch_r + module * 0.8, pitch_r - module * 1.0
    rim_in = root - 0.42
    step = math.tau / teeth
    outer, angles = [], []
    for t in range(teeth):
        for frac, r in ((-0.31, root), (-0.18, tip), (0.18, tip), (0.31, root)):
            a = phase + (t + frac) * step
            angles.append(a)
            outer.extend(circle(x, z, r, [a]))
    if spokes:
        p.ring(outer, circle(x, z, rim_in, angles), -0.45, 0.45, color, 0.08)
        for i in range(spokes):
            a = phase + math.tau * i / spokes
            mid = (rim_in + 0.5) / 2
            c = circle(x, z, mid, [a])[0]
            p.box((c[0], 0.05, c[1]), (rim_in - 0.4, 0.45, rim_in * 0.22), "gear_dark", 0.07, yaw=a)
    else:
        hole = circle(x, z, root * 0.45, angles)
        p.ring(outer, hole, -0.45, 0.45, color, 0.07)
    hub = max(pitch_r * 0.27, 0.55)
    p.prism((x, -0.05, z), hub, 1.1, color, 16, "y", 0.09)
    p.prism((x, -0.72, z), hub * 0.55, 0.3, "steel", 8, "y", 0.07)
    for i in range(6):
        c = circle(x, z, hub * 0.76, [math.tau * (i + 0.5) / 6])[0]
        p.prism((c[0], -0.66, c[1]), hub * 0.12, 0.14, "worn", 6, "y", 0.0)
    return p


def stadium(cx, half_straight, radius, arc=6):
    pts = []
    for side, start in ((1, -90), (-1, 90)):
        for i in range(arc + 1):
            a = math.radians(start + 180 * i / arc)
            pts.append((cx + side * half_straight + radius * math.cos(a), radius * math.sin(a)))
    return pts


CHAIN_Y = -1.05  # hangs under the gear plane, so it passes in front of the big gear


def chain(z):
    p = Part("chain", (0.0, CHAIN_Y, z))
    pitch = 1.25
    for i in range(int(TILE / pitch)):
        cx = -TILE / 2 + pitch * (i + 0.5)
        outer = stadium(cx, 0.35, 0.55)
        inner = stadium(cx, 0.35, 0.27)
        if i % 2 == 0:  # lies flat: you see the open link
            p.ring([(x, z + v) for x, v in outer], [(x, z + v) for x, v in inner], CHAIN_Y - 0.14, CHAIN_Y + 0.14, "chain", 0.06)
        else:  # stands on edge: you see its back
            n = len(outer)
            verts = [(x, CHAIN_Y + v, z + w) for loop, w in ((outer, -0.14), (inner, -0.14), (outer, 0.14), (inner, 0.14))
                     for x, v in loop]
            faces = []
            for a in range(n):
                b = (a + 1) % n
                faces.append((a, b, n + b, n + a))
                faces.append((2 * n + a, 3 * n + a, 3 * n + b, 2 * n + b))
                faces.append((a, 2 * n + a, 2 * n + b, b))
                faces.append((n + a, n + b, 3 * n + b, 3 * n + a))
            p.mesh(verts, faces, "gear_dark", 0.06)
    return p


PISTON_Z = 2.3  # ram face, retracted
PISTON_Y = 0.3
PISTON_X = (-1.6, 8.4)


def piston(i, x):
    p = Part("piston_%d" % i, (x, PISTON_Y, PISTON_Z))
    p.prism((x, PISTON_Y, PISTON_Z + 0.25), 0.86, 0.5, "gear", 10, "z", 0.09)
    p.prism((x, PISTON_Y, PISTON_Z - 0.06), 0.6, 0.12, "worn", 10, "z", 0.03)
    p.prism((x, PISTON_Y, PISTON_Z + 1.25), 0.4, 1.5, "steel", 8, "z", 0.04)
    return p


def band(louvre, post, gears):
    p = Part("band")
    # closing deck: dark plates with a black gap between them, flush across the ends of the tile
    p.box((0.0, 2.65, 0.0), (TILE, 0.1, 12.4), "void", 0.0, open_x=True)
    for i in range(8):
        x = -TILE / 2 + 2.5 * i + 1.25
        for k, z in enumerate((-4.1, 0.0, 4.1)):
            p.box((x, 2.4, z), (2.36, 0.2, 3.9), "plate" if (i + k) % 2 == 0 else "plate_b", 0.08)
        # the wreck's ribs, one per bay, riveted
        p.box((x - 1.25 + 0.3, 1.85, 0.0), (0.5, 0.7, 11.6), "rib", 0.1)
        for z in (-4.4, -2.2, 0.0, 2.2, 4.4):
            p.prism((x - 0.95, 1.45, z), 0.14, 0.14, "worn", 6, "y", 0.0)
        # team louvre plates in every other bay
        if i % 2 == 0:
            for z in (-3.4, 2.6):
                place_kit(p, louvre, (x + 0.3, 2.15, z), (1.7, 0.22, 2.6), "rib")
    # side girders carry everything; team support posts brace them
    for z in (-5.8, 5.8):
        p.box((0.0, 1.2, z), (TILE, 0.7, 0.45), "rib", 0.0, open_x=True)
        p.box((0.0, 0.8, z), (TILE, 0.16, 0.75), "gear_dark", 0.0, open_x=True)
        for i in range(4):
            x = -TILE / 2 + 5.0 * i + 2.5
            place_kit(p, post, (x, 0.45, z), (0.55, 1.1, 0.55), "gear_dark")
    # axles up into the deck
    for g in gears:
        gx, gz = g.pivot.x, -g.pivot.y
        p.prism((gx, 1.45, gz), 0.36, 2.0, "steel", 8, "y", 0.0)
        p.box((gx, 2.05, gz), (1.2, 0.35, 1.2), "gear_dark", 0.08, yaw=math.pi / 4)
    # piston cylinders reaching in from the +z girder
    for x in PISTON_X:
        p.prism((x, PISTON_Y, 4.35), 0.9, 3.1, "gear_dark", 10, "z", 0.09)
        p.prism((x, PISTON_Y, 2.92), 1.05, 0.24, "rib", 10, "z", 0.05)
        p.box((x, 0.85, 5.7), (1.1, 1.0, 0.5), "rib", 0.08)
    return p


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(OUT, exist_ok=True)
    louvre = kit_mesh("b08_louvre_wall")
    post = kit_mesh("b08_support_post")

    img = bpy.data.images.new("T_boss_machine_palette", len(PALETTE) * 4, 4, alpha=False)
    px = []
    for _row in range(4):
        for _name, hexa in PALETTE:
            px.extend([int(hexa[0:2], 16) / 255, int(hexa[2:4], 16) / 255, int(hexa[4:6], 16) / 255, 1.0] * 4)
    img.pixels = px
    img.pack()
    mat = bpy.data.materials.new("boss_machine_palette")
    mat.use_nodes = True
    nt = mat.node_tree
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Closest"
    bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = 0.9
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])

    # gear_1 and gear_3 are pinions meshing with gear_0 (centre distance 4.05 = sum of pitch radii)
    gears = [
        gear("gear_0", -5.5, -2.4, 2.7, 14, 0.0, "gear", 5),
        gear("gear_1", -1.45, -2.4, 1.35, 7, 0.0, "gear_dark", 0),
        gear("gear_2", 4.6, -1.8, 3.5, 16, 0.0, "gear", 6),
        gear("gear_3", -9.55, -2.4, 1.35, 7, math.pi / 7, "gear_dark", 0),
    ]
    parts = [band(louvre, post, gears), chain(0.7)] + gears + [piston(i, x) for i, x in enumerate(PISTON_X)]
    tris = {}
    for part in parts:
        ob = part.build(mat)
        ob.data.calc_loop_triangles()
        tris[part.name] = len(ob.data.loop_triangles)
    print("TRIS", tris, "total", sum(tris.values()))

    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "boss_machine.blend"), compress=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "boss_machine.glb"), export_format="GLB",
                              export_yup=True, export_apply=True, export_animations=False)
    print("OK")


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    sys.exit(1)
