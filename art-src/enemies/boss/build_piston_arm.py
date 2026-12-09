"""Builds the boss Piston Arm: a ~14 m hydraulic fist that punches out of the hall wall (final boss, phase 1).

Run: `node scripts/agent-tools.mjs blender` with .swarm/blender.json { "script": "art-src/enemies/boss/build_piston_arm.py" }.
Blender space: Z up, the arm points +Y (Godot -Z); shoulder at the origin, wall plate at y = 0.

Skeleton (5 bones, rigid skinning, every part is 100% one bone):
  shoulder (y 0..4.5)  wall_plate, housing, upper_arm, piston_barrel, torn_cables ...
    elbow  (y 4.5..9)    forearm, elbow drum, rod bracket
      wrist  (y 9..11.5)   wrist drum, palm
        knuckle (y 11.5..14) amber knuckle drum (ONLY amber), clamps, four fingers
    piston (pivot (0,3.4,1.9)) rod: rotates + stretches to follow the elbow bracket (computed per key)
Actions (24 fps): idle, slam, sweep, jab, retract, die (die ends in the torn-out pose, the arm hanging off the wall).
Palette (zone 5): crimson #8a4545, teal-grey iron #3a4a4c, maroon #281819, tan #cda67d, rust #956544, rod #8fa3a3.
Amber #ffb21f is used on the knuckle drum only; no cyan, rage red or acid green.
"""
import math
import os
import sys
import traceback

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
BLEND = os.path.join(HERE, "piston_arm.blend")
GLB = os.path.join(ROOT, "game", "art", "enemies", "boss", "piston_arm.glb")
TEXDIR = os.path.join(HERE, "textures")
V = Vector

COLORS = {
    "crimson": "#8a4545", "iron": "#3a4a4c", "maroon": "#281819", "tan": "#cda67d",
    "rust": "#956544", "rod": "#8fa3a3", "black": "#14100f", "amber": "#ffb21f",
}
ROUGH = {"crimson": 0.8, "iron": 0.7, "maroon": 0.85, "tan": 0.9, "rust": 0.8, "rod": 0.35, "black": 0.9, "amber": 0.5}
METAL = {"crimson": 0.1, "iron": 0.2, "maroon": 0.1, "tan": 0.0, "rust": 0.15, "rod": 0.3, "black": 0.1, "amber": 0.0}
IDS = list(COLORS)
CELL = 4  # atlas is CELL x CELL cells, each holds one material


# ------------------------------------------------------------------ geometry helpers
class Part:
    def __init__(self, name, bone):
        self.name, self.bone, self.bm = name, bone, bmesh.new()


def _tag(bm, before, mat):
    mi = IDS.index(mat)
    for f in bm.faces:
        if f not in before:
            f.material_index = mi


def box(p, c, s, mat, bevel=0.0, bseg=1, taper=None, rot=None):
    """Box centred c, size s=(x,y,z). taper=(sx1, sz1) scales the +Y end. rot=(Matrix) rotates about c."""
    bm = p.bm
    before = set(bm.faces)
    r = bmesh.ops.create_cube(bm, size=1.0)
    for v in r["verts"]:
        t = v.co.y + 0.5
        sx = s[0] * (1 + (taper[0] - 1) * t) if taper else s[0]
        sz = s[2] * (1 + (taper[1] - 1) * t) if taper else s[2]
        v.co = V((v.co.x * sx, v.co.y * s[1], v.co.z * sz))
        if rot is not None:
            v.co = rot @ v.co
        v.co += V(c)
    if bevel > 0:
        bseg += 1 if bevel >= 0.1 else 0
        edges = list({e for v in r["verts"] for e in v.link_edges})
        bmesh.ops.bevel(bm, geom=edges, offset=bevel, segments=bseg, affect="EDGES")
    _tag(bm, before, mat)


def cyl(p, a, b, r0, r1, seg, mat, caps=True):
    bm = p.bm
    a, b = V(a), V(b)
    d = b - a
    M = Matrix.Translation((a + b) / 2) @ V((0, 0, 1)).rotation_difference(d.normalized()).to_matrix().to_4x4()
    before = set(bm.faces)
    if seg >= 12:
        seg = int(seg * 1.6)  # round drums and barrels need the extra sides to hold a silhouette at 25 m
    bmesh.ops.create_cone(bm, cap_ends=caps, cap_tris=False, segments=seg, radius1=r0, radius2=r1, depth=d.length, matrix=M)
    _tag(bm, before, mat)


def bolt(p, pos, d, mat="rust", r=0.2, L=0.22):
    pos, d = V(pos), V(d).normalized()
    cyl(p, pos, pos + d * L, r, r * 0.9, 8, mat)


def tube(p, pts, r, mat, seg=8):
    for a, b in zip(pts, pts[1:]):
        cyl(p, a, b, r, r, seg, mat, caps=False)


def drum_x(p, y, z, length, r, mat, seg=20):
    cyl(p, (-length / 2, y, z), (length / 2, y, z), r, r, seg, mat)


def bolt_row(p, ps, d, **kw):
    for q in ps:
        bolt(p, q, d, **kw)


# ------------------------------------------------------------------ the arm
PISTON_PIVOT = V((0, 3.4, 1.9))
ROD_END_REST = V((0, 5.9, 1.9))
ELBOW_PIVOT = V((0, 4.5, 0))


def build_parts():
    parts = {}

    def new(name, bone):
        parts[name] = Part(name, bone)
        return parts[name]

    # ---- wall plate and housing (shoulder)
    p = new("wall_plate", "shoulder")
    box(p, (0, -0.1, 0), (7.2, 0.8, 7.2), "iron", 0.18, 2)
    for sx in (-1, 1):
        for sz in (-1, 1):
            bolt(p, (sx * 3.1, 0.3, sz * 3.1), (0, 1, 0), "rust", 0.3, 0.3)
            bolt(p, (sx * 3.1, 0.3, sz * 1.5), (0, 1, 0), "rust", 0.25, 0.28)
            bolt(p, (sx * 1.5, 0.3, sz * 3.1), (0, 1, 0), "rust", 0.25, 0.28)
    box(p, (0, 0.5, 0), (5.4, 0.35, 5.4), "maroon", 0.1, 2)

    p = new("housing", "shoulder")
    box(p, (0, 1.9, 0), (3.7, 2.8, 3.7), "iron", 0.16, 2)
    box(p, (0, 3.35, 0), (4.1, 0.4, 4.1), "maroon", 0.1, 2)
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(p, (sx * 2.15, 1.5, sz * 2.15), (0.5, 2.5, 0.5), "crimson", 0.08, 1)
            bolt(p, (sx * 1.75, 3.6, sz * 1.75), (0, 1, 0), "rust", 0.22, 0.22)
    for i in range(7):
        box(p, (0, 0.8 + i * 0.4, 0), (4.0, 0.18, 4.0), "maroon", 0.03, 1)

    # ---- upper arm: crimson beam with ribs
    p = new("upper_arm", "shoulder")
    box(p, (0, 3.2, 0), (2.4, 3.6, 2.6), "crimson", 0.14, 2, taper=(0.96, 0.96))
    for sx in (-1, 1):
        box(p, (sx * 1.22, 3.3, 0), (0.08, 2.6, 0.5), "tan", 0.02, 1)
    for i in range(10):
        y = 1.95 + i * 0.36
        box(p, (0, y, 0), (2.95, 0.2, 3.1), "maroon", 0.05, 1)
    for sx in (-1, 1):
        for i in range(4):
            bolt(p, (sx * 1.2, 2.4 + i * 0.7, 0.7), (sx, 0, 0), "rust", 0.17, 0.2)
    box(p, (0, 3.2, 1.34), (1.2, 3.0, 0.1), "iron", 0.03, 1)
    # piston mounts
    for sx in (-1, 1):
        box(p, (sx * 0.5, 1.2, 1.6), (0.18, 0.9, 0.8), "iron", 0.04, 1)

    p = new("piston_barrel", "shoulder")
    cyl(p, (0, 1.0, 1.9), (0, 3.5, 1.9), 0.46, 0.46, 20, "iron")
    cyl(p, (0, 1.0, 1.9), (0, 1.25, 1.9), 0.55, 0.55, 20, "maroon")
    cyl(p, (0, 3.35, 1.9), (0, 3.55, 1.9), 0.56, 0.56, 20, "maroon")
    cyl(p, (0, 2.2, 1.9), (0, 2.4, 1.9), 0.52, 0.52, 20, "maroon")
    bolt_row(p, [(0.0, 0.9, 1.9)], (0, -1, 0))
    # two fat hydraulic hoses from the barrel to the forearm
    for sx in (-1, 1):
        tube(p, [(sx * 0.35, 2.7, 2.35), (sx * 0.8, 3.4, 2.55), (sx * 1.2, 4.1, 2.2), (sx * 1.25, 4.5, 1.6),
                 (sx * 1.0, 4.9, 1.45)], 0.11, "black", 12)

    # ---- torn cables and rib stubs behind the wall plate (the torn-out evidence)
    p = new("torn_cables", "shoulder")
    rng = np.random.default_rng(560)
    for i in range(12):
        ang = i / 12 * math.tau + 0.3
        rad = 0.5 + 1.6 * rng.random()
        x, z = math.cos(ang) * rad, math.sin(ang) * rad
        L = 1.2 + 1.5 * rng.random()
        e = V((x * 1.5, -0.5 - L, z * 1.5))
        mat = "black" if i % 3 else "maroon"
        cyl(p, (x, -0.5, z), e, 0.17, 0.12, 8, mat)
        cyl(p, e, e + V((0, -0.2, 0)), 0.14, 0.04, 8, "rust")
    for i in range(6):
        ang = i / 6 * math.tau
        x, z = math.cos(ang) * 2.7, math.sin(ang) * 2.7
        tip = V((x * 1.2, -1.8 - (i % 3) * 0.6, z * 1.2))
        cyl(p, (x, -0.5, z), tip, 0.45, 0.12, 5, "crimson" if i % 2 else "rust")

    # ---- elbow (forearm)
    p = new("forearm", "elbow")
    drum_x(p, 4.5, 0, 3.0, 1.18, "iron")
    for sx in (-1, 1):
        cyl(p, (sx * 1.55, 4.5, 0), (sx * 1.8, 4.5, 0), 1.32, 1.32, 20, "maroon")
        bolt(p, (sx * 1.8, 4.5, 0), (sx, 0, 0), "rust", 0.3, 0.2)
    box(p, (0, 6.95, 0), (2.4, 4.9, 2.5), "crimson", 0.14, 2, taper=(1.18, 1.1))
    for sx in (-1, 1):
        box(p, (sx * 1.32, 7.2, 0), (0.08, 3.0, 0.55), "tan", 0.02, 1)
    for i in range(13):
        y = 5.6 + i * 0.35
        w = 1.0 + 0.09 * i * 0.38
        box(p, (0, y, 0), (3.0 * w * 0.98, 0.2, 3.1 * w * 0.93), "maroon", 0.05, 1)
    for sx in (-1, 1):
        for i in range(5):
            bolt(p, (sx * (1.25 + i * 0.03), 5.7 + i * 0.7, 0.8), (sx, 0, 0), "rust", 0.17, 0.2)
    box(p, (0, 7.2, 1.45), (1.5, 3.2, 0.12), "iron", 0.03, 1)
    # rod bracket on top
    box(p, (0, 5.9, 1.45), (0.95, 0.8, 0.8), "iron", 0.06, 1)
    cyl(p, (-0.35, 5.9, 1.9), (0.35, 5.9, 1.9), 0.32, 0.32, 12, "maroon")

    # ---- piston rod
    p = new("piston_rod", "piston")
    cyl(p, PISTON_PIVOT, ROD_END_REST - V((0, 0.35, 0)), 0.2, 0.2, 14, "rod")
    box(p, (0, 5.75, 1.9), (0.5, 0.5, 0.55), "iron", 0.06, 1)
    cyl(p, (0, 3.4, 1.9), (0, 3.7, 1.9), 0.3, 0.3, 14, "iron")

    # ---- wrist: drum + palm
    p = new("wrist", "wrist")
    drum_x(p, 9.2, 0, 3.2, 1.1, "iron")
    for sx in (-1, 1):
        cyl(p, (sx * 1.65, 9.2, 0), (sx * 1.9, 9.2, 0), 1.22, 1.22, 20, "maroon")
        bolt(p, (sx * 1.9, 9.2, 0), (sx, 0, 0), "rust", 0.28, 0.2)
    box(p, (0, 10.2, 0), (3.2, 2.0, 2.8), "crimson", 0.18, 2)
    box(p, (0, 10.5, 1.45), (2.4, 1.8, 0.2), "iron", 0.05, 1)
    for sx in (-1, 1):
        box(p, (sx * 1.62, 10.5, 0), (0.1, 1.8, 0.9), "tan", 0.02, 1)
        for i in range(3):
            bolt(p, (sx * 1.6, 9.9 + i * 0.6, 1.0), (sx, 0, 0), "rust", 0.17, 0.2)
    for i in range(5):
        bolt(p, (-1.0 + i * 0.5, 9.85, 1.58), (0, 0, 1), "rust", 0.16, 0.18)

    # ---- knuckle: the amber joint is the only amber on the model
    p = new("knuckle_joint", "knuckle")
    drum_x(p, 11.7, 0, 4.1, 1.12, "amber", 24)
    for sx in (-1, 1):
        cyl(p, (sx * 2.05, 11.7, 0), (sx * 2.4, 11.7, 0), 1.26, 1.26, 20, "iron")
        bolt(p, (sx * 2.4, 11.7, 0), (sx, 0, 0), "rust", 0.28, 0.2)

    p = new("fist", "knuckle")
    xs = (-1.5, -0.5, 0.5, 1.5)
    for i, x in enumerate(xs):
        box(p, (x, 13.1, -0.05), (0.88, 1.9, 1.7), "crimson", 0.14, 2, taper=(0.92, 0.82))
        box(p, (x, 14.0, -0.1), (0.9, 0.6, 1.4), "iron", 0.12, 2)
        box(p, (x, 12.6, 0.0), (0.92, 0.12, 1.8), "maroon", 0.03, 1)
    box(p, (0, 12.35, 0.95), (4.0, 0.9, 0.3), "iron", 0.08, 1)
    box(p, (0, 12.1, -0.95), (4.0, 0.9, 0.3), "iron", 0.08, 1)
    for i in range(6):
        bolt(p, (-1.9 + i * 0.76, 12.35, 1.1), (0, 0, 1), "rust", 0.16, 0.18)
    for sx in (-1, 1):
        box(p, (sx * 2.1, 12.2, 0), (0.28, 1.6, 1.5), "iron", 0.06, 1)
    return parts


# ------------------------------------------------------------------ materials and the 2K atlas
def srgb(h):
    return [int(h[i:i + 2], 16) / 255 for i in (1, 3, 5)]


def smooth_noise(rng, size, scale):
    n = max(2, size // scale)
    a = rng.random((n, n))
    xs = np.linspace(0, n - 1, size)
    rows = np.array([np.interp(xs, np.arange(n), r) for r in a])
    return np.array([np.interp(xs, np.arange(n), c) for c in rows.T]).T


def make_atlas():
    size, cs = 2048, 2048 // CELL
    rng = np.random.default_rng(5600)
    alb = np.ones((size, size, 4), np.float32)
    nrm = np.ones((size, size, 4), np.float32)
    nrm[..., 0], nrm[..., 1], nrm[..., 2] = 0.5, 0.5, 1.0
    orm = np.ones((size, size, 4), np.float32)
    for i, name in enumerate(IDS):
        cx, cy = i % CELL, i // CELL
        sl = (slice(cy * cs, (cy + 1) * cs), slice(cx * cs, (cx + 1) * cs))
        base = np.array(srgb(COLORS[name]), np.float32)
        if name == "amber":
            v = 1.0 + 0.10 * (smooth_noise(rng, cs, 64) - 0.5)
            cell = base[None, None, :] * v[..., None]
        else:
            low = smooth_noise(rng, cs, 128)
            mid = smooth_noise(rng, cs, 24)
            grime = np.clip((smooth_noise(rng, cs, 48) - 0.55) * 2.5, 0, 1)
            streak = np.clip(smooth_noise(rng, cs, 6) - 0.5, 0, 1)[:, :: 1]
            v = 1.0 + 0.16 * (low - 0.5) + 0.07 * (mid - 0.5) - 0.28 * grime * grime
            cell = base[None, None, :] * v[..., None]
            if name in ("crimson", "iron", "tan"):  # chipped rust-brown wear
                chips = (smooth_noise(rng, cs, 20) > 0.78)[..., None]
                cell = np.where(chips, np.array(srgb(COLORS["rust"]), np.float32) * 0.9, cell)
        alb[sl][..., :3] = np.clip(cell, 0, 1)
        orm_cell = np.zeros((cs, cs, 3), np.float32)
        orm_cell[..., 0] = 1.0
        orm_cell[..., 1] = ROUGH[name]
        orm_cell[..., 2] = METAL[name]
        orm[sl][..., :3] = orm_cell
    return alb, nrm, orm


def save_image(name, arr, colorspace):
    os.makedirs(TEXDIR, exist_ok=True)
    img = bpy.data.images.new(name, 2048, 2048, alpha=False)
    img.colorspace_settings.name = colorspace
    img.pixels.foreach_set(np.ascontiguousarray(arr, dtype=np.float32).ravel())
    img.update()
    assert img.pixels[3 * 4 + 0] + img.pixels[3 * 4 + 1] + img.pixels[3 * 4 + 2] > 0, "texture pixels did not land"
    img.filepath_raw = os.path.join(TEXDIR, name + ".png")
    img.file_format = "PNG"
    img.save()
    return img


def make_materials():
    alb, nrm, orm = make_atlas()
    ia = save_image("piston_arm_albedo", alb, "sRGB")
    inn = save_image("piston_arm_normal", nrm, "Non-Color")
    io = save_image("piston_arm_orm", orm, "Non-Color")
    mats = {}
    for name, glow in (("piston_arm", False), ("piston_knuckle", True)):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        b = nt.nodes.new("ShaderNodeBsdfPrincipled")
        nt.links.new(b.outputs[0], out.inputs[0])
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = ia
        nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
        tn = nt.nodes.new("ShaderNodeTexImage")
        tn.image = inn
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nt.links.new(tn.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], b.inputs["Normal"])
        to = nt.nodes.new("ShaderNodeTexImage")
        to.image = io
        sep = nt.nodes.new("ShaderNodeSeparateColor")
        nt.links.new(to.outputs["Color"], sep.inputs["Color"])
        nt.links.new(sep.outputs["Green"], b.inputs["Roughness"])
        nt.links.new(sep.outputs["Blue"], b.inputs["Metallic"])
        if glow:
            nt.links.new(t.outputs["Color"], b.inputs["Emission Color"])
            b.inputs["Emission Strength"].default_value = 1.0
        mats[name] = m
    return mats


def apply_uvs(p):
    """Planar UVs into each material's atlas cell; smooth in the face's own coordinates, never wraps."""
    bm = p.bm
    layer = bm.loops.layers.uv.new("UVMap")
    cw = 1.0 / CELL
    for f in bm.faces:
        n = f.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        i = f.material_index
        ox, oy = (i % CELL) * cw, (i // CELL) * cw
        for l in f.loops:
            c = l.vert.co
            a, b = [c[k] for k in range(3) if k != ax]
            u = 0.5 + 0.38 * math.sin(a * 0.45 + b * 0.1)
            v = 0.5 + 0.38 * math.sin(b * 0.45 - a * 0.15)
            l[layer].uv = (ox + u * cw, oy + v * cw)


# ------------------------------------------------------------------ armature and animation
BONES = {
    # name: (head, tail, parent)
    "shoulder": ((0, 0, 0), (0, 4.5, 0), None),
    "elbow": ((0, 4.5, 0), (0, 9.0, 0), "shoulder"),
    "wrist": ((0, 9.0, 0), (0, 11.5, 0), "elbow"),
    "knuckle": ((0, 11.5, 0), (0, 14.0, 0), "wrist"),
    "piston": (tuple(PISTON_PIVOT), tuple(ROD_END_REST), "shoulder"),
}


def make_armature():
    arm = bpy.data.armatures.new("piston_arm_rig")
    obj = bpy.data.objects.new("piston_arm_rig", arm)
    bpy.context.scene.collection.objects.link(obj)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (h, t, par) in BONES.items():
        b = arm.edit_bones.new(name)
        b.head, b.tail, b.roll = h, t, 0.0
        if par:
            b.parent = arm.edit_bones[par]
    bpy.ops.object.mode_set(mode="OBJECT")
    return obj


def piston_pose(elbow_deg):
    th = math.radians(elbow_deg)
    q = ROD_END_REST - ELBOW_PIVOT
    y = q.y * math.cos(th) - q.z * math.sin(th)
    z = q.y * math.sin(th) + q.z * math.cos(th)
    d = V((0, y + ELBOW_PIVOT.y - PISTON_PIVOT.y, z + ELBOW_PIVOT.z - PISTON_PIVOT.z))
    d0 = ROD_END_REST - PISTON_PIVOT
    return math.degrees(math.atan2(d.z, d.y)), d.length / d0.length


FPS = 24


def make_action(rig, name, keys, loop=False):
    """keys: {frame: {bone: (rx, ry, rz, lx, ly, lz)}}; missing bones are at rest. Piston follows the elbow."""
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    rig.animation_data_create()
    rig.animation_data.action = act
    for pb in rig.pose.bones:
        pb.rotation_mode = "XYZ"
        pb.rotation_euler = (0, 0, 0)
        pb.location = (0, 0, 0)
        pb.scale = (1, 1, 1)
    for frame in sorted(keys):
        pose = keys[frame]
        for pb in rig.pose.bones:
            if pb.name == "piston":
                continue
            v = pose.get(pb.name, (0, 0, 0, 0, 0, 0))
            pb.rotation_euler = [math.radians(a) for a in v[:3]]
            pb.location = v[3:]
            pb.keyframe_insert("rotation_euler", frame=frame)
            pb.keyframe_insert("location", frame=frame)
        ang, s = piston_pose(pose.get("elbow", (0,))[0])
        pp = rig.pose.bones["piston"]
        pp.rotation_euler = (math.radians(ang), 0, 0)
        pp.scale = (1, s, 1)
        pp.keyframe_insert("rotation_euler", frame=frame)
        pp.keyframe_insert("scale", frame=frame)
    if loop:
        act.use_cyclic = True
    act.frame_range = (min(keys), max(keys))
    rig.animation_data.action = None
    return act


def build_actions(rig):
    R = (0, 0, 0, 0, 0, 0)
    acts = []
    acts.append(make_action(rig, "idle", {
        0: {"shoulder": (0, 0, 0, 0, 0, 0), "elbow": (0, 0, 0, 0, 0, 0), "wrist": (1, 0, 0, 0, 0, 0), "knuckle": (0, 0, 0, 0, 0, 0)},
        36: {"shoulder": (1.5, 0, 1.2, 0, 0, 0), "elbow": (-3, 0, 0, 0, 0, 0), "wrist": (-1.5, 0, 0, 0, 0, 0), "knuckle": (2.5, 0, 0, 0, 0, 0)},
        72: {"shoulder": (0, 0, 0, 0, 0, 0), "elbow": (0, 0, 0, 0, 0, 0), "wrist": (1, 0, 0, 0, 0, 0), "knuckle": (0, 0, 0, 0, 0, 0)},
    }, loop=True))
    acts.append(make_action(rig, "slam", {
        0: {},
        18: {"shoulder": (38, 0, 0, 0, -0.5, 0), "elbow": (32, 0, 0, 0, 0, 0), "wrist": (20, 0, 0, 0, 0, 0), "knuckle": (14, 0, 0, 0, 0, 0)},
        28: {"shoulder": (42, 0, 0, 0, -0.7, 0), "elbow": (36, 0, 0, 0, 0, 0), "wrist": (24, 0, 0, 0, 0, 0), "knuckle": (16, 0, 0, 0, 0, 0)},
        34: {"shoulder": (-14, 0, 0, 0, 0.6, 0), "elbow": (-22, 0, 0, 0, 0, 0), "wrist": (-26, 0, 0, 0, 0, 0), "knuckle": (-14, 0, 0, 0, 0, 0)},
        44: {"shoulder": (-12, 0, 0, 0, 0.5, 0), "elbow": (-20, 0, 0, 0, 0, 0), "wrist": (-24, 0, 0, 0, 0, 0), "knuckle": (-12, 0, 0, 0, 0, 0)},
        68: {},
    }))
    acts.append(make_action(rig, "sweep", {
        0: {},
        14: {"shoulder": (4, 0, 55, 0, -0.4, 0), "elbow": (12, 0, 8, 0, 0, 0), "wrist": (0, 0, 6, 0, 0, 0), "knuckle": (0, 0, 4, 0, 0, 0)},
        42: {"shoulder": (-3, 0, -55, 0, 0.3, 0), "elbow": (8, 0, -8, 0, 0, 0), "wrist": (0, 0, -6, 0, 0, 0), "knuckle": (0, 0, -4, 0, 0, 0)},
        56: {"shoulder": (-2, 0, -50, 0, 0.2, 0), "elbow": (6, 0, -6, 0, 0, 0)},
        80: {},
    }))
    acts.append(make_action(rig, "jab", {
        0: {},
        12: {"shoulder": (6, 0, 0, 0, -0.8, 0), "elbow": (42, 0, 0, 0, 0, 0), "wrist": (-10, 0, 0, 0, 0, 0), "knuckle": (-6, 0, 0, 0, 0, 0)},
        18: {"shoulder": (6, 0, 0, 0, -0.9, 0), "elbow": (44, 0, 0, 0, 0, 0), "wrist": (-10, 0, 0, 0, 0, 0), "knuckle": (-6, 0, 0, 0, 0, 0)},
        22: {"shoulder": (-3, 0, 0, 0, 1.1, 0), "elbow": (-7, 0, 0, 0, 0, 0), "wrist": (4, 0, 0, 0, 0, 0), "knuckle": (2, 0, 0, 0, 0, 0)},
        30: {"shoulder": (-2, 0, 0, 0, 1.0, 0), "elbow": (-5, 0, 0, 0, 0, 0)},
        48: {},
    }))
    acts.append(make_action(rig, "retract", {
        0: {},
        14: {"shoulder": (8, 0, 0, 0, -1.0, 0), "elbow": (30, 0, 0, 0, 0, 0), "wrist": (12, 0, 0, 0, 0, 0), "knuckle": (10, 0, 0, 0, 0, 0)},
        40: {"shoulder": (6, 0, 0, 0, -6.0, 0), "elbow": (46, 0, 0, 0, 0, 0), "wrist": (20, 0, 0, 0, 0, 0), "knuckle": (22, 0, 0, 0, 0, 0)},
        52: {"shoulder": (6, 0, 0, 0, -6.4, 0), "elbow": (48, 0, 0, 0, 0, 0), "wrist": (22, 0, 0, 0, 0, 0), "knuckle": (24, 0, 0, 0, 0, 0)},
    }))
    acts.append(make_action(rig, "die", {
        0: {},
        8: {"shoulder": (3, 0, 4, 0, 0.3, 0), "elbow": (-4, 0, -3, 0, 0, 0), "wrist": (3, 0, 0, 0, 0, 0)},
        16: {"shoulder": (12, 0, -5, 0, 0.6, 0.4), "elbow": (14, 0, 4, 0, 0, 0), "wrist": (8, 0, 0, 0, 0, 0), "knuckle": (6, 0, 0, 0, 0, 0)},
        26: {"shoulder": (14, 0, 6, 0, 1.0, 0.6), "elbow": (18, 0, -4, 0, 0, 0), "wrist": (10, 0, 0, 0, 0, 0), "knuckle": (8, 0, 0, 0, 0, 0)},
        52: {"shoulder": (-26, 0, 4, 0, 1.6, -1.2), "elbow": (-18, 0, 3, 0, 0, 0), "wrist": (-14, 0, 0, 0, 0, 0), "knuckle": (-10, 0, 0, 0, 0, 0)},
        62: {"shoulder": (-22, 0, 3, 0, 1.4, -1.0), "elbow": (-14, 0, 2, 0, 0, 0), "wrist": (-12, 0, 0, 0, 0, 0), "knuckle": (-8, 0, 0, 0, 0, 0)},
        90: {"shoulder": (-25, 0, 4, 0, 1.5, -1.0), "elbow": (-16, 0, 3, 0, 0, 0), "wrist": (-13, 0, 0, 0, 0, 0), "knuckle": (-9, 0, 0, 0, 0, 0)},
    }))
    return acts


# ------------------------------------------------------------------ main
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = make_materials()
    rig = make_armature()
    parts = build_parts()
    objs = []
    for name, p in parts.items():
        apply_uvs(p)
        bmesh.ops.recalc_face_normals(p.bm, faces=p.bm.faces)
        mesh = bpy.data.meshes.new(name)
        p.bm.to_mesh(mesh)
        face_mat = [f.material_index for f in p.bm.faces]
        mesh.materials.append(mats["piston_arm"])
        mesh.materials.append(mats["piston_knuckle"])
        amber = IDS.index("amber")
        for poly, mi in zip(mesh.polygons, face_mat):
            poly.material_index = 1 if mi == amber else 0
            poly.use_smooth = False
        p.bm.free()
        o = bpy.data.objects.new(name, mesh)
        bpy.context.scene.collection.objects.link(o)
        vg = o.vertex_groups.new(name=p.bone)
        vg.add(list(range(len(mesh.vertices))), 1.0, "REPLACE")
        mod = o.modifiers.new("Armature", "ARMATURE")
        mod.object = rig
        o.parent = rig
        objs.append(o)
    bpy.context.view_layer.update()

    total, quads, faces = 0, 0, 0
    amber_parts = []
    pts = []
    for o in objs:
        o.data.calc_loop_triangles()
        t = len(o.data.loop_triangles)
        total += t
        quads += sum(1 for f in o.data.polygons if len(f.vertices) == 4)
        faces += len(o.data.polygons)
        if any(f.material_index == 1 for f in o.data.polygons):
            amber_parts.append(o.name)
        pts += [v.co.copy() for v in o.data.vertices]
        print("PART %-14s bone=%-9s tris=%5d" % (o.name, o.vertex_groups[0].name, t))
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    print("TOTAL tris=%d quads=%.1f%% size x=%.2f y=%.2f z=%.2f (y from %.2f to %.2f) amber_parts=%s"
          % (total, 100 * quads / faces, hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], lo[1], hi[1], amber_parts))
    assert amber_parts == ["knuckle_joint"], amber_parts

    acts = build_actions(rig)
    print("ACTIONS", [(a.name, tuple(a.frame_range)) for a in acts])
    sc = bpy.context.scene
    sc.render.fps = FPS

    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile(compress=True)
    kw = dict(filepath=GLB, export_format="GLB", export_yup=True, export_apply=False, export_animations=True,
              export_skins=True, export_attributes=False, export_force_sampling=True)
    try:
        bpy.ops.export_scene.gltf(export_animation_mode="ACTIONS", **kw)
    except TypeError:
        bpy.ops.export_scene.gltf(export_nla_strips=False, export_anim_single_armature=True, **kw)
    print("EXPORTED", GLB, os.path.getsize(GLB))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    sys.stdout.flush()
    raise
