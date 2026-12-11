"""Dry Cistern kit (#335): builds every prop procedurally, saves the .blend and exports one .glb per piece.

Run:  blender -b --python art-src/env/level1/build_kit.py
Scale 1 unit = 1 m. Pieces face +Y in Blender (= -Z in Godot), origin at the base centre.
Palette: Zone 1 (art bible). No reserved colours (amber, cyan, red, acid green).
"""
import math
import os
import random

import bpy
import bmesh
from mathutils import Vector

import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from trim_uv import assign_metric_uv  # noqa: E402

ROOT = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.abspath(os.path.join(ROOT, "..", "..", ".."))
OUT = os.path.join(REPO, "game", "art", "env", "level1")
os.makedirs(OUT, exist_ok=True)

PALETTE = {
    "concrete_bleached": "cdbba2",
    "concrete_stained": "76726a",
    "waterline_crust": "e8dcc4",
    "rust_dull": "85583c",
    "iron_dark": "3a3638",
    "rubble_tan": "b2956d",
    "wood_dead": "8f7e68",
    "sand_drift": "cdb88f",
}


def srgb_to_lin(c):
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def make_materials():
    mats = {}
    for name, hexv in PALETTE.items():
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes["Principled BSDF"]
        r, g, b = (int(hexv[i:i + 2], 16) / 255.0 for i in (0, 2, 4))
        bsdf.inputs["Base Color"].default_value = (srgb_to_lin(r), srgb_to_lin(g), srgb_to_lin(b), 1)
        bsdf.inputs["Roughness"].default_value = 0.92
        bsdf.inputs["Metallic"].default_value = 0.0
        mats[name] = m
    return mats


bpy.ops.wm.read_factory_settings(use_empty=True)   # same result whatever file Blender was started with
MATS = make_materials()
PIECES = {}


def new_piece(name):
    PIECES[name] = []
    return name


def finish(obj, piece, mat, bevel):
    obj.data.materials.append(MATS[mat])
    if bevel > 0:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 1
        mod.limit_method = "ANGLE"
    PIECES[piece].append(obj)
    return obj


def box(piece, size, loc, mat, bevel=0.03, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc, rotation=rot)
    o = bpy.context.active_object
    o.scale = size
    bpy.ops.object.transform_apply(scale=True)
    return finish(o, piece, mat, bevel)


def cyl(piece, r, h, loc, mat, bevel=0.015, rot=(0, 0, 0), verts=10, r2=None):
    if r2 is None:
        bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    else:
        bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r, radius2=r2, depth=h, location=loc, rotation=rot)
    o = bpy.context.active_object
    return finish(o, piece, mat, bevel)


def limb(piece, p0, p1, r0, r1, mat, verts=7):
    """Tapered cylinder from p0 to p1 (a branch, a leaning shaft)."""
    p0, p1 = Vector(p0), Vector(p1)
    d = p1 - p0
    mid = (p0 + p1) / 2
    bpy.ops.mesh.primitive_cone_add(vertices=verts, radius1=r0, radius2=r1, depth=d.length, location=mid)
    o = bpy.context.active_object
    o.rotation_mode = "QUATERNION"
    o.rotation_quaternion = Vector((0, 0, 1)).rotation_difference(d.normalized())
    bpy.ops.object.transform_apply(rotation=True)
    return finish(o, piece, mat, 0)


def rock(piece, loc, size, mat, seed):
    rnd = random.Random(seed)
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=0.5, location=loc)
    o = bpy.context.active_object
    bm = bmesh.new()
    bm.from_mesh(o.data)
    for v in bm.verts:
        v.co *= 1.0 + rnd.uniform(-0.22, 0.22)
    bm.to_mesh(o.data)
    bm.free()
    o.scale = size
    o.rotation_euler = (rnd.uniform(-0.4, 0.4), rnd.uniform(-0.4, 0.4), rnd.uniform(0, 6.28))
    bpy.ops.object.transform_apply(scale=True, rotation=True)
    return finish(o, piece, mat, 0)


# ---------------------------------------------------------------- wall panel
def wall_panel(name, height, cracked):
    p = new_piece(name)
    w, d = 2.8, 0.4
    water = 3.4
    # lower stained slab, upper bleached slab: the waterline is the material change
    box(p, (w, d, water), (0, -d / 2, water / 2), "concrete_stained", 0.05)
    box(p, (w, d, height - water), (0, -d / 2, water + (height - water) / 2), "concrete_bleached", 0.05)
    # salt-crust ridge sitting on the waterline, stands proud so the ink line catches it
    box(p, (w - 0.1, 0.07, 0.16), (0, 0.03, water + 0.02), "waterline_crust", 0.02)
    # seams: dark vertical grooves at both panel edges
    for sx in (-w / 2 + 0.03, w / 2 - 0.03):
        box(p, (0.05, 0.05, height - 0.1), (sx, 0.0, height / 2), "iron_dark", 0.01)
    # a tie-rod boss pair
    for bx in (-0.8, 0.8):
        for bz in (1.2, height - 1.0):
            cyl(p, 0.09, 0.07, (bx, 0.035, bz), "iron_dark", 0.01, rot=(math.pi / 2, 0, 0), verts=8)
    if cracked:
        # a stepped crack drawn as thin dark bars running from the waterline upward
        pts = [(0.3, water + 0.2), (0.45, water + 0.7), (0.3, water + 1.2), (0.52, water + 1.9)]
        for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
            limb(p, (x0, 0.015, z0), (x1, 0.015, z1), 0.022, 0.022, "iron_dark", verts=4)
    # base rubble lip
    box(p, (w, 0.35, 0.18), (0, 0.12, 0.09), "sand_drift", 0.05)


# ---------------------------------------------------------------- pump head
def pump_head():
    p = new_piece("pump_head_broken")
    box(p, (1.7, 1.7, 0.22), (0, 0, 0.11), "concrete_stained", 0.05)
    cyl(p, 0.62, 0.55, (0, 0, 0.5), "rust_dull", 0.04, verts=12)           # volute casing
    cyl(p, 0.45, 0.10, (0, 0, 0.82), "rust_dull", 0.03, verts=12)          # top cover plate
    for a in range(6):                                                       # bolts
        ang = a * math.pi / 3
        cyl(p, 0.05, 0.08, (math.cos(ang) * 0.36, math.sin(ang) * 0.36, 0.9), "iron_dark", 0.01, verts=6)
    cyl(p, 0.17, 1.7, (0, 0, 1.7), "rust_dull", 0.02, verts=10)            # riser pipe
    for z in (0.95, 1.7, 2.45):                                              # flanges
        cyl(p, 0.3, 0.1, (0, 0, z), "iron_dark", 0.02, verts=10)
    box(p, (0.5, 0.3, 0.14), (0.45, 0, 1.0), "iron_dark", 0.02)           # motor bracket stump
    limb(p, (0.6, 0.0, 1.0), (1.35, 0.15, 0.35), 0.07, 0.07, "rust_dull")   # snapped drive shaft on the floor
    cyl(p, 0.2, 0.3, (-0.55, -0.45, 0.37), "rust_dull", 0.02, rot=(0.0, 1.2, 0.3), verts=8)  # fallen cap
    rock(p, (0.9, 0.7, 0.14), (0.5, 0.4, 0.25), "sand_drift", 11)         # drift against it
    hub = Vector((-0.35, 0.82, 0.95))                                        # drive wheel, one spoke gone
    bpy.ops.mesh.primitive_torus_add(major_radius=0.68, minor_radius=0.09, major_segments=14, minor_segments=5,
                                     location=hub, rotation=(math.pi / 2, 0, 0))
    finish(bpy.context.active_object, p, "iron_dark", 0)
    for a in range(5):
        ang = a * math.pi / 3 + 0.4
        limb(p, hub, hub + Vector((math.cos(ang) * 0.66, 0, math.sin(ang) * 0.66)), 0.05, 0.05, "concrete_bleached", verts=5)
    cyl(p, 0.14, 0.5, (-0.35, 0.65, 0.95), "iron_dark", 0.02, rot=(math.pi / 2, 0, 0), verts=8)


# ---------------------------------------------------------------- pipes
def pipe_straight():
    p = new_piece("pipe_run_straight")
    L, r = 2.4, 0.2
    cyl(p, r, L, (0, 0, 0), "rust_dull", 0.01, rot=(0, math.pi / 2, 0), verts=10)
    for x in (-L / 2 + 0.06, L / 2 - 0.06):
        cyl(p, r + 0.07, 0.12, (x, 0, 0), "iron_dark", 0.02, rot=(0, math.pi / 2, 0), verts=10)
    # stained band where the pipe sat in water
    cyl(p, r + 0.012, 0.5, (0.2, 0, 0), "concrete_stained", 0.0, rot=(0, math.pi / 2, 0), verts=10)
    # wall bracket
    box(p, (0.18, 0.12, 0.5), (-0.5, -0.25, -0.05), "iron_dark", 0.02)
    box(p, (0.18, 0.12, 0.5), (0.7, -0.25, -0.05), "iron_dark", 0.02)
    # origin shifts so the pipe centre is at height 0.4
    for o in PIECES[p]:
        o.location.z += 0.4
    bpy.ops.object.select_all(action="DESELECT")


def pipe_elbow():
    p = new_piece("pipe_run_elbow")
    r = 0.2
    cyl(p, r, 1.2, (0.6, 0, 0.4), "rust_dull", 0.01, rot=(0, math.pi / 2, 0), verts=10)
    cyl(p, r, 1.2, (0, 0, 1.0), "rust_dull", 0.01, verts=10)
    bpy.ops.mesh.primitive_uv_sphere_add(segments=10, ring_count=6, radius=r * 1.2, location=(0, 0, 0.4))
    o = bpy.context.active_object
    finish(o, p, "iron_dark", 0)
    for z in (1.5,):
        cyl(p, r + 0.07, 0.12, (0, 0, z), "iron_dark", 0.02, verts=10)
    cyl(p, r + 0.07, 0.12, (1.14, 0, 0.4), "iron_dark", 0.02, rot=(0, math.pi / 2, 0), verts=10)


# ---------------------------------------------------------------- sluice gate
def sluice_gate():
    p = new_piece("sluice_gate_stuck")
    W, H = 2.6, 3.0
    for sx in (-W / 2, W / 2):
        box(p, (0.26, 0.4, H), (sx, 0, H / 2), "iron_dark", 0.04)           # guide posts
    box(p, (W + 0.26, 0.4, 0.3), (0, 0, H + 0.15), "iron_dark", 0.04)        # top beam
    box(p, (W - 0.2, 0.14, 1.9), (0, 0, 1.0 + 1.9 / 2 - 0.05), "rust_dull", 0.04)  # plate stuck half up
    for z in (0.65, 1.3, 1.95, 2.6):                                          # plate ribs
        box(p, (W - 0.2, 0.2, 0.08), (0, 0.1, z + 0.15), "iron_dark", 0.015)
    cyl(p, 0.06, 1.5, (0, 0, H + 0.9), "iron_dark", 0.0, verts=6)            # lifting stem
    # handwheel
    bpy.ops.mesh.primitive_torus_add(major_radius=0.33, minor_radius=0.045, major_segments=14, minor_segments=5,
                                     location=(0, 0, H + 1.5), rotation=(0, 0, 0))
    finish(bpy.context.active_object, p, "rust_dull", 0)
    for a in range(3):
        ang = a * math.pi / 3
        limb(p, (math.cos(ang) * 0.3, math.sin(ang) * 0.3, H + 1.5), (-math.cos(ang) * 0.3, -math.sin(ang) * 0.3, H + 1.5), 0.03, 0.03, "rust_dull", verts=5)
    for sx in (-1, 1):                                                        # X brace
        limb(p, (sx * 1.1, 0.12, 1.05), (-sx * 1.1, 0.12, 2.7), 0.06, 0.06, "iron_dark", verts=4)
    # waterline stain on the plate
    box(p, (W - 0.2, 0.16, 0.14), (0, 0.01, 1.7), "waterline_crust", 0.015)


# ---------------------------------------------------------------- rubble
def rubble(name, seed, count, spread):
    p = new_piece(name)
    rnd = random.Random(seed)
    for i in range(count):
        s = rnd.uniform(0.25, 0.7)
        loc = (rnd.uniform(-spread, spread), rnd.uniform(-spread * 0.7, spread * 0.7), s * 0.25)
        mat = rnd.choice(["rubble_tan", "concrete_bleached", "concrete_stained"])
        rock(p, loc, (s, s * rnd.uniform(0.7, 1.2), s * rnd.uniform(0.45, 0.8)), mat, seed * 31 + i)
    box(p, (1.0, 0.18, 0.12), (0.2, 0.1, 0.35), "iron_dark", 0.02, rot=(0.2, 0.3, 0.9))  # a rebar-ish bar
    rock(p, (0, 0, 0.02), (spread * 2.3, spread * 1.8, 0.14), "sand_drift", seed)         # sand skirt


# ---------------------------------------------------------------- dead trees
def dead_tree(name, seed, height):
    p = new_piece(name)
    rnd = random.Random(seed)
    pos = Vector((0, 0, 0))
    r = 0.22
    trunk = []
    for seg in range(4):
        step = Vector((rnd.uniform(-0.18, 0.18), rnd.uniform(-0.18, 0.18), height / 4))
        nxt = pos + step
        limb(p, pos, nxt, r, r * 0.72, "wood_dead")
        trunk.append(nxt.copy())
        pos, r = nxt, r * 0.72
    for i, base in enumerate(trunk[:3] + [trunk[3]]):
        for k in range(2):
            ang = rnd.uniform(0, 6.28)
            ln = rnd.uniform(0.9, 1.6) * (1.15 - i * 0.18)
            tip = base + Vector((math.cos(ang) * ln, math.sin(ang) * ln, rnd.uniform(0.3, 0.9)))
            limb(p, base, tip, 0.09, 0.025, "wood_dead", verts=5)
    # root flare + broken concrete it grew through
    for a in range(4):
        ang = a * math.pi / 2 + rnd.uniform(-0.3, 0.3)
        limb(p, (0, 0, 0.3), (math.cos(ang) * 0.7, math.sin(ang) * 0.7, 0.0), 0.16, 0.05, "wood_dead", verts=5)
    box(p, (1.3, 1.1, 0.14), (0, 0, 0.07), "concrete_stained", 0.04, rot=(0.05, 0.05, rnd.uniform(0, 1)))


# ---------------------------------------------------------------- cover shells
# Each shell envelops a greybox collision box (dimensions below are the collision's, x / length / height)
# by 2 cm, so what you see is what you hit. The gaps between blocks show the CSG box as dark mortar.
SKIN = 0.02


def course(p, w, length, z0, h, n, mat, shift=0.0, grow=SKIN, gap=0.035):
    """One masonry course: n blocks along the length, uneven joints."""
    total = length + 2 * grow
    cuts = [-total / 2]
    for i in range(1, n):
        cuts.append(-total / 2 + total * i / n + shift)
    cuts.append(total / 2)
    for a, b in zip(cuts, cuts[1:]):
        box(p, (w + 2 * grow, b - a - gap, h - gap), (0, (a + b) / 2, z0 + h / 2), mat, 0.035)


def pier_masonry():
    p = new_piece("cover_pier_masonry")
    h = 2.05 / 4
    for i, (n, mat) in enumerate([(2, "concrete_stained"), (3, "concrete_stained"),
                                  (2, "rubble_tan"), (3, "concrete_bleached")]):
        course(p, 1.6, 2.6, i * h, h, n, mat, shift=0.14 if i % 2 else -0.1)
    course(p, 1.8, 2.8, 2.05, 0.173, 2, "concrete_bleached", shift=0.35, grow=0.012, gap=0.03)
    box(p, (1.67, 2.67, 0.07), (0, 0, 2 * h), "waterline_crust", 0.015)      # old water level
    for sx in (-0.835, 0.835):                                                # tie plates
        for y in (-0.8, 0.8):
            box(p, (0.03, 0.22, 0.22), (sx, y, 1.52), "iron_dark", 0.008)


def pier_housing():
    p = new_piece("cover_pier_housing")
    course(p, 1.6, 2.6, 0.0, 0.5, 3, "concrete_stained", shift=0.1)
    box(p, (1.62, 2.62, 1.55), (0, 0, 0.5 + 1.55 / 2), "rust_dull", 0.05)     # iron pump housing
    for sx in (-0.82, 0.82):
        for y in (-1.22, -0.42, 0.42, 1.22):                                  # stiffener ribs
            box(p, (0.05, 0.11, 1.5), (sx, y, 1.27), "iron_dark", 0.012)
        cyl(p, 0.34, 0.07, (sx, 0, 1.25), "iron_dark", 0.015, rot=(0, math.pi / 2, 0), verts=12)
        cyl(p, 0.13, 0.12, (sx, 0, 1.25), "concrete_bleached", 0.01, rot=(0, math.pi / 2, 0), verts=8)
    for sy in (-1.32, 1.32):                                                  # end hatches
        box(p, (0.9, 0.04, 0.9), (0, sy, 1.25), "iron_dark", 0.012)
        box(p, (0.5, 0.07, 0.07), (0, sy, 1.25), "concrete_bleached", 0.012)
    box(p, (1.67, 2.67, 0.07), (0, 0, 1.02), "waterline_crust", 0.015)
    course(p, 1.8, 2.8, 2.05, 0.173, 2, "concrete_bleached", shift=-0.3, grow=0.012, gap=0.03)


def trough():
    p = new_piece("cover_trough")
    course(p, 0.9, 2.6, 0.0, 0.42, 3, "concrete_stained", shift=0.12)
    course(p, 0.9, 2.6, 0.42, 0.47, 2, "rubble_tan", shift=-0.18)
    course(p, 0.94, 2.62, 0.89, 0.2405, 3, "concrete_bleached", shift=0.1, grow=0.012, gap=0.045)
    box(p, (0.97, 2.67, 0.055), (0, 0, 0.66), "waterline_crust", 0.012)
    for y in (-0.85, 0.85):                                                   # rusty straps
        box(p, (0.99, 0.12, 0.9), (0, y, 0.45), "rust_dull", 0.015)


# ---------------------------------------------------------------- wall ledge, pump shelf
def wall_ledge():
    """A broken stone string course, 2.8 m, sits on the wall face (back at y=0)."""
    p = new_piece("wall_ledge")
    for x, w, dz in ((-0.95, 0.88, 0.0), (0.02, 1.0, -0.03), (0.97, 0.84, 0.0)):
        box(p, (w, 0.36, 0.24), (x, 0.18, 0.12 + dz), "concrete_bleached", 0.05)
    for x in (-1.05, 0.0, 1.05):
        box(p, (0.24, 0.24, 0.26), (x, 0.12, -0.12), "concrete_stained", 0.05)


def pump_shelf():
    p = new_piece("pump_shelf")
    box(p, (2.7, 2.0, 0.3), (0, 1.0, -0.15), "concrete_stained", 0.06)
    box(p, (2.8, 0.14, 0.12), (0, 2.0, -0.05), "iron_dark", 0.02)
    for x in (-1.05, 1.05):
        limb(p, (x, 0.05, -1.5), (x, 1.7, -0.3), 0.11, 0.11, "iron_dark", verts=6)
        box(p, (0.3, 0.1, 1.5), (x, 0.05, -1.0), "iron_dark", 0.02)


# ---------------------------------------------------------------- floor dressing
def floor_scatter(name, seed):
    """Walk-over litter, nothing taller than 7 cm: lifted mud plates, pebbles, scrap."""
    p = new_piece(name)
    rnd = random.Random(seed)
    for i in range(7):                                                        # curled mud plates
        s = rnd.uniform(0.22, 0.5)
        loc = (rnd.uniform(-1.4, 1.4), rnd.uniform(-1.4, 1.4), 0.018)
        cyl(p, s / 2, 0.036, loc, "rubble_tan" if i % 3 else "sand_drift", 0.0,
            rot=(rnd.uniform(-0.05, 0.05), rnd.uniform(-0.05, 0.05), rnd.uniform(0, 6.28)), verts=5)
    for i in range(10):
        s = rnd.uniform(0.07, 0.16)
        loc = (rnd.uniform(-1.6, 1.6), rnd.uniform(-1.6, 1.6), s * 0.18)
        rock(p, loc, (s, s * 1.2, s * 0.45), rnd.choice(["concrete_stained", "concrete_bleached"]), seed * 97 + i)
    box(p, (0.8, 0.045, 0.03), (rnd.uniform(-0.5, 0.5), rnd.uniform(-0.5, 0.5), 0.03), "rust_dull", 0.0,
        rot=(0, 0, rnd.uniform(0, 3.1)))


def drain_grate():
    p = new_piece("drain_grate")
    box(p, (1.5, 1.5, 0.012), (0, 0, 0.012), "iron_dark", 0.0)
    for x in (-0.54, -0.27, 0.0, 0.27, 0.54):
        box(p, (0.09, 1.36, 0.022), (x, 0, 0.028), "rust_dull", 0.006)
    for sx in (-0.74, 0.74):
        box(p, (0.16, 1.64, 0.045), (sx, 0, 0.022), "concrete_stained", 0.01)
        box(p, (1.34, 0.16, 0.045), (0, sx, 0.022), "concrete_stained", 0.01)


# ---------------------------------------------------------------- build + export
def build():
    pier_masonry()
    pier_housing()
    trough()
    wall_ledge()
    pump_shelf()
    floor_scatter("floor_scatter_a", 4)
    floor_scatter("floor_scatter_b", 21)
    drain_grate()
    wall_panel("wall_panel_a", 5.0, False)
    wall_panel("wall_panel_cracked", 5.0, True)
    pump_head()
    pipe_straight()
    pipe_elbow()
    sluice_gate()
    rubble("rubble_cluster_a", 3, 7, 0.8)
    rubble("rubble_cluster_b", 8, 9, 1.1)
    dead_tree("dead_tree_a", 5, 3.4)
    dead_tree("dead_tree_b", 9, 2.6)


build()

# lay pieces out in the .blend and export each one alone
bpy.ops.object.select_all(action="DESELECT")
cursor_x = 0.0
report = {}
for name, objs in PIECES.items():
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    for o in objs:                       # bake the bevel modifiers in
        bpy.context.view_layer.objects.active = o
        for m in list(o.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    obj = bpy.context.active_object
    obj.name = name
    obj.data.name = name
    bpy.ops.object.shade_flat()
    tris = sum(len(p.vertices) - 2 for p in obj.data.polygons)
    report[name] = tris
    assign_metric_uv(obj)                # #964: UVs in metres, the game picks the trim band
    # export at the origin
    obj.location = (0, 0, 0)
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True, export_materials="EXPORT")
    obj.location = (cursor_x, 0, 0)
    cursor_x += 4.0

bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "dry_cistern_kit.blend"))
for k, v in report.items():
    print("TRIS", k, v)
