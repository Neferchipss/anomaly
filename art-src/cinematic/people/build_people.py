"""Builds the opening film's people (#2194): Nine, the scientist and a prisoner, as rigged, animated glbs with
painted textures in game/art/cinematic/people/. Bodies come from MPFB (free, installed in Blender 5.1).

    node scripts/agent-tools.mjs blender   with .swarm/blender.json {"script": "art-src/cinematic/people/build_people.py"}

Blender space: Z up, the body faces -Y (glTF / Godot +Z). Every pose is written as positions (where the wrists,
ankles, elbows and knees go) and solved with two-bone IK, so joints only bend the way a joint bends.
"""
import math
import os
import random
import sys
import traceback

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Quaternion, Vector, noise
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

bpy.ops.preferences.addon_enable(module="bl_ext.blender_org.mpfb")
from bl_ext.blender_org.mpfb.services.humanservice import HumanService  # noqa: E402
from bl_ext.blender_org.mpfb.services.targetservice import TargetService  # noqa: E402

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
OUT = os.path.join(ROOT, "game", "art", "cinematic", "people")
FPS = 30
V = Vector
X, Y, Z = V((1, 0, 0)), V((0, 1, 0)), V((0, 0, 1))


# ---------------------------------------------------------------- body

def make_body(macro):
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    for coll in (bpy.data.meshes, bpy.data.armatures, bpy.data.actions, bpy.data.materials, bpy.data.images):
        for d in list(coll):
            coll.remove(d)
    info = TargetService.get_default_macro_info_dict()
    info.update(gender=1.0, **macro)
    body = HumanService.create_human(macro_detail_dict=info)
    rig = HumanService.add_builtin_rig(body, "game_engine")
    # bake the shape keys and drop the mask so the mesh data is the real body
    for m in list(body.modifiers):
        body.modifiers.remove(m)
    dg = bpy.context.evaluated_depsgraph_get()
    cos = [v.co.copy() for v in body.evaluated_get(dg).data.vertices]
    body.shape_key_clear()
    for v, co in zip(body.data.vertices, cos):
        v.co = co
    body.parent = None
    rig.location = (0, 0, 0)
    return body, rig


def group_members(body, name):
    gi = body.vertex_groups[name].index
    return {v.index for v in body.data.vertices if any(g.group == gi and g.weight > 0.5 for g in v.groups)}


def keep_verts(ob, keep):
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.index not in keep], context="VERTS")
    bm.to_mesh(ob.data)
    bm.free()


def dup(ob, name):
    new = ob.copy()
    new.data = ob.data.copy()
    new.name = name
    bpy.context.scene.collection.objects.link(new)
    return new


def dominant(ob, bone_names):
    names = {g.index: g.name for g in ob.vertex_groups}
    out = []
    for v in ob.data.vertices:
        best, bw = "", 0.0
        for g in v.groups:
            n = names[g.group]
            if n in bone_names and g.weight > bw:
                best, bw = n, g.weight
        out.append(best)
    return out


def region_of(bone):
    if bone.startswith(("spine", "clavicle")) or bone in ("pelvis", "Root"):
        return "torso"
    for k in ("upperarm", "lowerarm", "thigh", "calf", "neck", "head"):
        if bone.startswith(k):
            return k
    if bone.startswith(("foot", "ball")):
        return "foot"
    return "hand"


def bone_t(rig, bone, p):
    b = rig.data.bones[bone]
    d = b.tail_local - b.head_local
    return (p - b.head_local).dot(d) / d.length_squared


def nz(p, scale, seed=0.0):
    return noise.noise(p * scale + V((seed, seed * 1.7, seed * 2.3)))


def shell(body, rig, name, pick, offset, wrinkle=0.0, smooth=4, seed=1.0, mat="cloth"):
    """A garment: the body faces `pick` accepts, copied, smoothed, pushed out and wrinkled. Same weights."""
    ob = dup(body, name)
    bones = {b.name for b in rig.data.bones}
    dom = dominant(ob, bones)
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.verts.ensure_lookup_table()
    ok = [pick(region_of(dom[v.index]), dom[v.index], v.co) for v in bm.verts]
    drop = [f for f in bm.faces if not all(ok[v.index] for v in f.verts)]
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.normal_update()
    normals = {v: v.normal.copy() for v in bm.verts}
    inner = [v for v in bm.verts if not v.is_boundary]
    for _ in range(smooth):
        moved = {v: sum((e.other_vert(v).co for e in v.link_edges), V()) / len(v.link_edges) for v in inner}
        for v, co in moved.items():
            v.co = v.co.lerp(co, 0.6)
    for v in bm.verts:
        w = wrinkle * (nz(V((v.co.x, v.co.y, v.co.z * 3.0)), 11.0, seed) + 0.5 * nz(v.co, 30.0, seed))
        v.co += normals[v] * max(offset + w, 0.004)
    bm.to_mesh(ob.data)
    bm.free()
    set_mat(ob, mat)
    return ob


def hide_covered(body, rig, pick, rings=2):
    """Deletes body faces well inside a garment: fewer triangles and nothing to poke through."""
    bones = {b.name for b in rig.data.bones}
    dom = dominant(body, bones)
    bm = bmesh.new()
    bm.from_mesh(body.data)
    bm.verts.ensure_lookup_table()
    covered = {v for v in bm.verts if pick(region_of(dom[v.index]), dom[v.index], v.co)}
    for _ in range(rings):
        covered = {v for v in covered if all(e.other_vert(v) in covered for e in v.link_edges)}
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if all(v in covered for v in f.verts)], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    bm.to_mesh(body.data)
    bm.free()


def set_mat(ob, name):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    ob.data.materials.clear()
    ob.data.materials.append(m)
    for p in ob.data.polygons:
        p.material_index = 0
        p.use_smooth = True


def surface_weights(source):
    """Copies the nearest body vertex's weights onto loose parts (coat skirt, veins, glasses)."""
    kd = KDTree(len(source.data.vertices))
    for v in source.data.vertices:
        kd.insert(v.co, v.index)
    kd.balance()
    names = {g.index: g.name for g in source.vertex_groups}
    table = [[(names[g.group], g.weight) for g in v.groups] for v in source.data.vertices]

    def apply(ob):
        ob.vertex_groups.clear()
        for v in ob.data.vertices:
            for n, w in table[kd.find(v.co)[1]]:
                (ob.vertex_groups.get(n) or ob.vertex_groups.new(name=n)).add([v.index], w, "REPLACE")
    return apply


def tube(name, pts, radii, mat, sides=5):
    bm = bmesh.new()
    rings, prev = [], None
    for i, q in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        ref = prev if prev else (Z if abs(d.z) < 0.9 else X)
        u = (ref - d * ref.dot(d)).normalized()
        prev = u
        w = d.cross(u)
        rings.append([bm.verts.new(q + (u * math.cos(math.tau * k / sides) + w * math.sin(math.tau * k / sides)) * radii[i])
                      for k in range(sides)])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    set_mat(ob, mat)
    return ob


def veins(body, rig, mat="person_vein"):
    """Raised veins spiralling down the right arm from the shoulder to the knuckles."""
    bvh = BVHTree.FromObject(body, bpy.context.evaluated_depsgraph_get())
    b = rig.data.bones
    chain = [b["upperarm_r"].head_local.lerp(b["upperarm_r"].tail_local, 0.35), b["lowerarm_r"].head_local,
             b["lowerarm_r"].tail_local, b["middle_01_r"].head_local]
    random.seed(9)
    out = []
    # (start angle, turn, from, to, radius)
    for k, (a0, turn, s0, s1, r) in enumerate([(1.6, 1.3, 0.0, 3.0, 0.0034), (3.4, -1.1, 0.25, 2.9, 0.0028),
                                               (5.0, 0.9, 0.6, 2.5, 0.0024), (0.4, -0.8, 1.1, 3.0, 0.0022),
                                               (2.4, 1.8, 1.3, 2.3, 0.0018), (4.2, -1.6, 1.8, 2.8, 0.0018)]):
        pts, radii = [], []
        n = 26
        for i in range(n):
            s = s0 + (s1 - s0) * i / (n - 1)
            j = min(int(s), 2)
            f = s - j
            axis = chain[j].lerp(chain[j + 1], f)
            d = (chain[j + 1] - chain[j]).normalized()
            u = d.orthogonal().normalized() if k < 0 else (Y - d * Y.dot(d)).normalized()
            w = d.cross(u)
            a = a0 + turn * (s - s0) + 0.35 * math.sin(s * 9.0 + k * 2.0) + random.uniform(-0.08, 0.08)
            ray = u * math.cos(a) + w * math.sin(a)
            hit = bvh.ray_cast(axis, ray, 0.12)
            if hit[0] is None:
                continue
            pts.append(hit[0] + ray * r * 0.35)
            radii.append(r * (0.35 + 0.65 * math.sin(math.pi * (i + 0.5) / n) ** 0.5))
        if len(pts) > 3:
            ob = tube("vein%d" % k, pts, radii, mat)
            surface_weights(body)(ob)
            out.append(ob)
    return out


# ---------------------------------------------------------------- painting

def rasterise(ob, bvh, size):
    """Per-texel position, normal and ambient occlusion of a mesh in its own UV space."""
    me = ob.data
    me.calc_loop_triangles()
    random.seed(3)
    rays = []
    while len(rays) < 24:
        r = V((random.uniform(-1, 1), random.uniform(-1, 1), random.uniform(-1, 1)))
        if 0.05 < r.length < 1.0:
            rays.append(r.normalized())
    ao = np.ones(len(me.vertices), np.float32)
    normals = [v.normal.copy() for v in me.vertices]
    for v in me.vertices:
        n = normals[v.index]
        hits = total = 0
        for r in rays:
            if r.dot(n) > 0.2:
                total += 1
                hits += bvh.ray_cast(v.co + n * 0.006, r, 0.16)[0] is not None
        ao[v.index] = 1.0 - hits / max(total, 1)
    pos = np.zeros((size, size, 3), np.float32)
    nrm = np.zeros((size, size, 3), np.float32)
    occ = np.ones((size, size), np.float32)
    mask = np.zeros((size, size), bool)
    uv = me.uv_layers.active.data
    co = np.array([v.co for v in me.vertices], np.float32)
    no = np.array(normals, np.float32)
    for tri in me.loop_triangles:
        t = np.array([uv[i].uv for i in tri.loops], np.float64) * size - 0.5
        x0, y0 = np.floor(t.min(0) - 1).astype(int).clip(0, size - 1)
        x1, y1 = np.ceil(t.max(0) + 1).astype(int).clip(0, size - 1)
        a, b, c = t
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-9:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        w0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den
        w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
        w2 = 1.0 - w0 - w1
        inside = (w0 > -0.08) & (w1 > -0.08) & (w2 > -0.08)
        if not inside.any():
            continue
        ix, iy = gx[inside], gy[inside]
        w = np.stack([w0[inside], w1[inside], w2[inside]], 1).astype(np.float32)
        vi = list(tri.vertices)
        pos[iy, ix] = w @ co[vi]
        nrm[iy, ix] = w @ no[vi]
        occ[iy, ix] = w @ ao[vi]
        mask[iy, ix] = True
    return pos, nrm, occ, mask


def value_noise(p, scale, seed=0):
    q = p * scale + seed * 17.13
    i = np.floor(q).astype(np.int64)
    f = (q - i).astype(np.float32)
    f = f * f * (3 - 2 * f)

    def h(dx, dy, dz):
        n = (i[:, 0] + dx) * 374761393 + (i[:, 1] + dy) * 668265263 + (i[:, 2] + dz) * 2147483647
        n = (n ^ (n >> 13)) * 1274126177
        return ((n ^ (n >> 16)) & 0xFFFF).astype(np.float32) / 65535.0

    out = 0
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                wt = (f[:, 0] if dx else 1 - f[:, 0]) * (f[:, 1] if dy else 1 - f[:, 1]) * (f[:, 2] if dz else 1 - f[:, 2])
                out = out + wt * h(dx, dy, dz)
    return out


def rgb(hex_):
    return np.array([int(hex_[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)


def blend(col, amount, colour):
    a = np.clip(amount, 0, 1)[:, None]
    return col * (1 - a) + colour * a


def step(x, edge, soft):
    return np.clip((x - edge) / soft + 0.5, 0, 1)


INK = rgb("1a1315")


def painted(p, n, occ, base, seed, grime="3b2c24", grime_at=0.56, scratches=150, patch=0.24):
    """Shared comic paint: base colour, broken patches, hard shadow shapes, grime and ink scratches."""
    col = np.tile(rgb(base), (len(p), 1))
    col *= (1.0 - patch * 0.5 + patch * step(value_noise(p, 14, seed), 0.52, 0.06))[:, None]
    col *= (0.95 + 0.1 * value_noise(p, 90, seed + 1))[:, None]
    wobble = value_noise(p, 38, seed + 2) - 0.5
    col = blend(col, 0.55 * step(-(occ + wobble * 0.35), -0.68, 0.05), INK)
    col = blend(col, 0.25 * step(-(n[:, 2] + wobble * 0.7), 0.25, 0.08), INK)
    g = value_noise(p, 9, seed + 3) * 0.6 + value_noise(p, 31, seed + 4) * 0.4
    col = blend(col, 0.6 * step(g, grime_at, 0.05), rgb(grime))
    col = blend(col, 0.55 * step(value_noise(p, 160, seed + 5), 0.82, 0.04) * step(g, grime_at - 0.08, 0.1), INK)
    rnd = np.random.default_rng(seed)
    for _ in range(scratches):
        a = p[rnd.integers(len(p))]
        d = rnd.normal(size=3) * 0.35 + np.array([0.6, 0.0, -0.8])
        d = (d / np.linalg.norm(d)).astype(np.float32)
        length = rnd.uniform(0.012, 0.045)
        near = np.where(np.abs(p[:, 2] - a[2]) < length + 0.01)[0]
        rel = p[near] - a
        t = np.clip(rel @ d, 0, length)
        dist = np.linalg.norm(rel - t[:, None] * d, axis=1)
        width = 0.0011 * np.sin(np.pi * (t / length) * 0.9 + 0.15)
        hit = near[dist < width]
        col[hit] = col[hit] * 0.3 + INK * 0.7
    return col


def stitch(col, dist, along, colour="1d1618", w=0.0022):
    dash = (np.mod(along, 0.016) < 0.010)
    col[(np.abs(dist) < w) & dash] = rgb(colour)
    col[np.abs(dist - 0.006) < 0.0012] *= 0.7


def stencil_nine(col, p, n, zc):
    """The number on his back, seen from behind: screen right is -X."""
    u, v = -p[:, 0], p[:, 2] - zc
    r = np.hypot(u, v - 0.042)
    ring = np.abs(r - 0.047) < 0.014
    stem = (np.abs(u - 0.047) < 0.014) & (v <= 0.045) & (v > -0.075)
    foot = (np.abs(np.hypot(u - 0.006, v + 0.070) - 0.041) < 0.014) & (v <= -0.070) & (u > -0.035)
    shape = (ring | stem | foot) & (n[:, 1] > 0.25) & (p[:, 1] > 0)
    bridge = (np.abs(u) < 0.0045) & (v > 0.05)
    worn = value_noise(p, 120, 41) > 0.2
    col[shape & ~bridge & worn] = rgb("15100f")


def paint(ob, kind, bvh, chest, size=1024):
    pos, nrm, occ, mask = rasterise(ob, bvh, size)
    p, n, o = pos[mask], nrm[mask], occ[mask]
    who = ob.name.split("_")[0]
    if kind == "skin":
        base = {"nine": "a8785c", "sci": "b59076", "pris": "a58f7c"}[who]
        col = painted(p, n, o, base, 11, "6a4438", 0.67, 90, 0.12)
        head = p[:, 2] > chest + 0.34
        col = blend(col, 0.5 * step(value_noise(p, 420, 7), 0.55, 0.1) * head * (p[:, 2] > chest + 0.43), rgb("332a2c"))
        if who == "pris":
            front = (np.abs(p[:, 0]) < 0.17) & (p[:, 2] < chest) & (p[:, 2] > chest - 0.24)
            rib = np.cos((p[:, 2] + np.abs(p[:, 0]) * 0.5) * math.tau / 0.037)
            col = blend(col, 0.55 * step(rib, 0.55, 0.15) * front * step(np.abs(p[:, 0]), 0.025, 0.01), rgb("4a302c"))
            spine = (np.abs(p[:, 0]) < 0.016) & (n[:, 1] > 0.3) & (p[:, 2] < chest + 0.18) & (p[:, 2] > chest - 0.35)
            col = blend(col, 0.6 * step(np.cos(p[:, 2] * math.tau / 0.045), 0.2, 0.2) * spine, rgb("4a302c"))
            col = blend(col, 0.35 * step(value_noise(p, 18, 23), 0.62, 0.04), rgb("6d5560"))
        if who == "sci":
            col = blend(col, 0.5 * step(value_noise(p, 55, 29), 0.72, 0.05), rgb("7a4c3a"))
        if who == "nine":
            for k, (cx, cz) in enumerate(((0.36, chest - 0.12), (-0.3, chest - 0.02))):
                scar = (np.abs(p[:, 2] - cz - (p[:, 0] - cx) * 0.6) < 0.0035) & (np.abs(p[:, 0] - cx) < 0.05)
                col[scar] = rgb("6a3a36")
    elif kind == "cloth":
        base = {"nine": "77746d", "sci": "34302f", "pris": "635b50"}[who]
        col = painted(p, n, o, base, 21 + len(who), "3d3128", 0.63, 190, 0.11)
        stitch(col, np.abs(p[:, 0]) - 0.125, p[:, 2])
        stitch(col, p[:, 2] - (chest - 0.34), np.arctan2(p[:, 0], p[:, 1]) * 0.17)
        stitch(col, (p[:, 2] - (chest + 0.02)) + 0.25 * np.abs(p[:, 0]), p[:, 0])
        if who == "nine":
            stencil_nine(col, p, n, chest - 0.03)
    elif kind in ("coat", "skirt"):
        col = painted(p, n, o, "aaa79b", 33, "6e573a", 0.6, 220, 0.12)
        col = blend(col, 0.45 * step(value_noise(p, 6, 51), 0.66, 0.03), rgb("7d6544"))
        col = blend(col, 0.7 * step(value_noise(p, 13, 57), 0.74, 0.02), rgb("4f2f22"))
        stitch(col, np.abs(p[:, 0]) - 0.035, p[:, 2], "4a4036")
        stitch(col, np.abs(p[:, 0]) - 0.14, p[:, 2], "4a4036")
        stitch(col, p[:, 2] - (chest - 0.33), p[:, 0], "4a4036")
    elif kind == "bandage":
        col = painted(p, n, o, "c9bfa6", 61, "6b4a35", 0.57, 40)
        wrap = np.mod(p[:, 2] * 0.8 + p[:, 0] * 0.55 + value_noise(p, 30, 8) * 0.008, 0.026)
        col[wrap < 0.0035] = rgb("4a3c32")
        col = blend(col, 0.8 * step(value_noise(p, 22, 63), 0.7, 0.03), rgb("5e2a22"))
    else:  # gloves and shoes
        col = painted(p, n, o, "2b2425", 71, "4a3a2c", 0.6, 60)
    img = np.zeros((size, size, 3), np.float32)
    img[mask] = col
    filled = mask.copy()
    for _ in range(8):
        for axis, d in ((0, 1), (0, -1), (1, 1), (1, -1)):
            src = np.roll(filled, d, axis)
            take = src & ~filled
            img[take] = np.roll(img, d, axis)[take]
            filled |= take
    img[~filled] = img[mask].mean(0)
    name = "%s_%s" % (who, kind)
    bim = bpy.data.images.new(name, size, size, alpha=True)
    rgba = np.ones((size, size, 4), np.float32)
    rgba[:, :, :3] = np.clip(img, 0, 1)
    bim.pixels.foreach_set(rgba.ravel())
    bim.filepath_raw = os.path.join(OUT, "tex", name + ".png")
    bim.file_format = "PNG"
    bim.save()
    set_mat(ob, "person_%s_%s" % (who, kind))


# ---------------------------------------------------------------- posing

class Poser:
    def __init__(self, rig):
        self.rig = rig
        self.pb = rig.pose.bones
        b = rig.data.bones
        self.rest = {x.name: x.matrix_local.copy() for x in b}
        self.dir = {x.name: (x.tail_local - x.head_local).normalized() for x in b}
        self.palm = {}
        for s in "lr":
            d = b["middle_01_" + s].head_local - b["hand_" + s].head_local
            across = b["index_01_" + s].head_local - b["pinky_01_" + s].head_local
            nrm = across.cross(d).normalized()
            if nrm.z > 0:
                nrm = -nrm
            self.palm[s] = (d.normalized(), nrm)

    def reset(self):
        for p in self.pb:
            p.rotation_mode = "QUATERNION"
            p.rotation_quaternion = (1, 0, 0, 0)
            p.location = (0, 0, 0)
        bpy.context.view_layer.update()

    def turn(self, bone, q):
        """Rotates a posed bone about its own head by a rig-space rotation."""
        p = self.pb[bone]
        h = p.head.copy()
        p.matrix = Matrix.Translation(h) @ q.to_matrix().to_4x4() @ Matrix.Translation(-h) @ p.matrix
        bpy.context.view_layer.update()

    def carried(self, bone, rest_vec):
        """Where a rest-pose direction of this bone points now."""
        return (self.pb[bone].matrix.to_3x3() @ self.rest[bone].to_3x3().inverted() @ rest_vec).normalized()

    def aim(self, bone, direction, rest_side=None, side=None, rest_dir=None):
        rd = rest_dir or self.dir[bone]
        direction = direction.normalized()
        self.turn(bone, self.carried(bone, rd).rotation_difference(direction))
        if side is not None:
            now = self.carried(bone, rest_side)
            a = now - direction * now.dot(direction)
            c = side - direction * side.dot(direction)
            if a.length > 1e-4 and c.length > 1e-4:
                ang = a.angle(c)
                if a.cross(c).dot(direction) < 0:
                    ang = -ang
                self.turn(bone, Quaternion(direction, ang))

    def limb(self, upper, lower, end, target, pole):
        """Two-bone IK: `end`'s head goes to target, the middle joint bulges toward pole."""
        b = self.rig.data.bones
        l1 = (b[lower].head_local - b[upper].head_local).length
        l2 = (b[end].head_local - b[lower].head_local).length
        root = self.pb[upper].head.copy()
        to = target - root
        dist = max(min(to.length, (l1 + l2) * 0.998), abs(l1 - l2) + 0.02)
        d = to.normalized()
        perp = pole - d * pole.dot(d)
        perp.normalize()
        a = (l1 * l1 - l2 * l2 + dist * dist) / (2 * dist)
        h = math.sqrt(max(l1 * l1 - a * a, 0.0))
        mid = root + d * a + perp * h
        hinge = perp.cross(d).normalized()
        ru = (b[lower].head_local - b[upper].head_local).normalized()
        rl = (b[end].head_local - b[lower].head_local).normalized()
        rest_hinge = ru.cross(rl).normalized()
        self.aim(upper, mid - root, rest_hinge, hinge, ru)
        self.aim(lower, root + d * dist - mid, rest_hinge, hinge, rl)

    def pose(self, k):
        self.reset()
        # whole body: pitch about X (+90 face down, -90 on the back), then where the hips are
        p = self.pb["pelvis"]
        hips = V(k["hips"])
        rot = Matrix.Rotation(math.radians(k.get("pitch", 0.0)), 4, "X")
        rot = Matrix.Rotation(math.radians(k.get("yaw", 0.0)), 4, "Z") @ rot
        p.matrix = Matrix.Translation(hips) @ rot @ Matrix.Translation(-self.rest["pelvis"].translation) @ self.rest["pelvis"]
        bpy.context.view_layer.update()
        right = rot.to_3x3() @ X
        up = rot.to_3x3() @ Z
        for name, share in (("spine_01", 0.3), ("spine_02", 0.3), ("spine_03", 0.4)):
            self.turn(name, Quaternion(right, math.radians(k.get("bend", 0.0) * share)))
            self.turn(name, Quaternion(up, math.radians(k.get("twist", 0.0) * share)))
        self.turn("neck_01", Quaternion(right, math.radians(k.get("neck", 0.0) * 0.5)))
        self.turn("head", Quaternion(right, math.radians(k.get("neck", 0.0) * 0.5)))
        self.turn("head", Quaternion(self.carried("head", Z), math.radians(k.get("look", 0.0))))
        for s, sx in (("l", 1), ("r", -1)):
            hand = V(k["hand_" + s])
            sh = self.pb["upperarm_" + s].head
            lift = max(min((hand.z - sh.z) * 0.6 + 0.15, 0.35), 0.0)
            self.turn("clavicle_" + s, Quaternion().slerp(self.dir["clavicle_" + s].rotation_difference(
                (self.dir["clavicle_" + s] + Z * 0.6).normalized()), lift))
            self.limb("upperarm_" + s, "lowerarm_" + s, "hand_" + s, hand, V(k["elbow_" + s]))
            fwd = V(k.get("aim_" + s, self.carried("lowerarm_" + s, self.dir["lowerarm_" + s])))
            palm = V(k["palm_" + s]) if "palm_" + s in k else V((-sx, 0, 0))
            rd, rn = self.palm[s]
            # the forearm takes most of the palm's turn, so the wrist does not wring
            axis = (self.pb["hand_" + s].head - self.pb["lowerarm_" + s].head).normalized()
            now = self.carried("hand_" + s, rn)
            a, c = now - axis * now.dot(axis), palm - axis * palm.dot(axis)
            if a.length > 1e-4 and c.length > 1e-4:
                ang = a.angle(c) * (1 if a.cross(c).dot(axis) >= 0 else -1)
                self.turn("lowerarm_" + s, Quaternion(axis, ang * 0.65))
            self.aim("hand_" + s, fwd, rn, palm, rd)
            curl = k.get("curl_" + s, 0.2)
            for finger, amt in (("index", 1.0), ("middle", 1.05), ("ring", 1.1), ("pinky", 1.15)):
                # one hinge for the whole finger, taken while it is still straight
                first = "%s_01_%s" % (finger, s)
                axis = self.carried(first, self.dir[first]).cross(self.carried("hand_" + s, rn)).normalized()
                for joint, deg in (("01", 80), ("02", 95), ("03", 65)):
                    self.turn("%s_%s_%s" % (finger, joint, s), Quaternion(axis, math.radians(deg * curl * amt)))
            # the thumb folds over the curled first and middle fingers
            for joint, share in (("01", 0.55), ("02", 0.7), ("03", 0.7)):
                name = "thumb_%s_%s" % (joint, s)
                over = self.pb["middle_02_" + s].head + self.carried("hand_" + s, rn) * 0.012
                d = self.carried(name, self.dir[name])
                q = d.rotation_difference((over - self.pb[name].head).normalized())
                self.turn(name, Quaternion().slerp(q, min(share * curl, 1.0)))
            foot = V(k["foot_" + s])
            self.limb("thigh_" + s, "calf_" + s, "foot_" + s, foot, V(k["knee_" + s]))
            if "toe_" + s in k:
                fd = V(k["toe_" + s])
                self.aim("foot_" + s, fd)
                if k.get("flat_" + s, False):
                    self.aim("ball_" + s, V((fd.x, fd.y, 0.02)))


def animate(rig, poser, name, seconds, keys):
    """keys = [(time, pose dict)] -> one action, keyed on every bone."""
    rig.animation_data_create()
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    last = {}
    baked = []
    for t, k in keys:
        poser.pose(k)
        frame = {}
        for p in rig.pose.bones:
            m = p.matrix_basis
            q = m.to_quaternion()
            if p.name in last:
                q.make_compatible(last[p.name])
            last[p.name] = q
            frame[p.name] = (q, m.to_translation())
        baked.append((t, frame))
    poser.reset()
    rig.animation_data.action = act
    for t, frame in baked:
        f = 1 + round(t * FPS)
        for p in rig.pose.bones:
            q, loc = frame[p.name]
            p.rotation_quaternion = q
            p.keyframe_insert("rotation_quaternion", frame=f)
            if p.name == "pelvis":
                p.location = loc
                p.keyframe_insert("location", frame=f)
    act.use_frame_range = True
    act.frame_start, act.frame_end = 1, 1 + round(seconds * FPS)
    rig.animation_data.action = None
    track = rig.animation_data.nla_tracks.new()
    track.name = name
    strip = track.strips.new(name, 1, act)
    strip.name = name
    track.mute = True
    poser.reset()


def with_(base, **kw):
    out = dict(base)
    out.update(kw)
    return out


# ---------------------------------------------------------------- the poses

def nine_anims(rig, P):
    # on his back, strapped: head toward +Y, arms by his sides, palms in
    back = dict(hips=(0, 0, 0.135), pitch=-90, neck=6, bend=0,
                hand_l=(0.36, -0.10, 0.075), elbow_l=(1, 0, 0.1), aim_l=(0.15, -1, -0.02), palm_l=(-0.3, 0, 1),
                hand_r=(-0.36, -0.10, 0.075), elbow_r=(-1, 0, 0.1), aim_r=(-0.15, -1, -0.02), palm_r=(0.3, 0, 1),
                foot_l=(0.17, -0.90, 0.09), knee_l=(0, 0, 1), foot_r=(-0.17, -0.90, 0.09), knee_r=(0, 0, 1),
                toe_l=(0.25, -0.5, 0.8), toe_r=(-0.25, -0.5, 0.8), curl_l=0.15, curl_r=0.08)
    animate(rig, P, "strapped_fist", 3.0, [
        (0.0, back),
        (0.8, with_(back, curl_r=0.12)),
        (1.3, with_(back, curl_r=0.45, curl_l=0.25, neck=10)),
        (2.0, with_(back, curl_r=0.95, curl_l=0.55, neck=18, bend=6, hips=(0, 0, 0.14),
                    hand_r=(-0.37, -0.10, 0.09), aim_r=(-0.1, -1, 0.12))),
        (2.4, with_(back, curl_r=1.05, curl_l=0.65, neck=20, bend=8, hips=(0, 0, 0.14),
                    hand_r=(-0.37, -0.10, 0.092), aim_r=(-0.1, -1, 0.16))),
        (3.0, with_(back, curl_r=1.05, curl_l=0.6, neck=15, bend=6, hips=(0, 0, 0.14),
                    hand_r=(-0.37, -0.10, 0.09), aim_r=(-0.1, -1, 0.14))),
    ])
    # face down in the sand (head toward -Y), then up to standing; the camera is behind him, at +Y
    prone = dict(hips=(0, 0.30, 0.13), pitch=90, neck=-8, look=20,
                 hand_l=(0.40, -0.30, 0.05), elbow_l=(1, 0.3, 0.5), aim_l=(-0.2, -1, -0.05), palm_l=(0, 0, -1),
                 hand_r=(-0.40, -0.30, 0.05), elbow_r=(-1, 0.3, 0.5), aim_r=(0.2, -1, -0.05), palm_r=(0, 0, -1),
                 foot_l=(0.20, 1.20, 0.09), knee_l=(0, 0, -1), foot_r=(-0.20, 1.20, 0.09), knee_r=(0, 0, -1),
                 toe_l=(0.1, 0.9, -0.4), toe_r=(-0.1, 0.9, -0.4), curl_l=0.35, curl_r=0.35)
    plant = with_(prone, hand_l=(0.30, -0.28, 0.035), hand_r=(-0.30, -0.28, 0.035), curl_l=0.12, curl_r=0.12,
                  elbow_l=(0.7, 1, 0.5), elbow_r=(-0.7, 1, 0.5), neck=-12, look=5)
    press = with_(plant, hips=(0, 0.34, 0.30), pitch=72, bend=-12, neck=-5,
                  foot_l=(0.20, 1.25, 0.11), foot_r=(-0.20, 1.25, 0.11))
    fours = with_(plant, hips=(0, 0.30, 0.54), pitch=78, bend=8, neck=-15,
                  foot_l=(0.18, 0.74, 0.11), foot_r=(-0.18, 0.74, 0.11),
                  knee_l=(0, -0.3, -1), knee_r=(0, -0.3, -1))
    lunge = with_(fours, hips=(0, 0.28, 0.58), pitch=34, bend=14, neck=-20,
                  foot_l=(0.19, -0.02, 0.085), knee_l=(0.25, -1, 0.3), toe_l=(0.05, -0.9, -0.45), flat_l=True,
                  foot_r=(-0.19, 0.74, 0.12), knee_r=(0, -0.5, -1), toe_r=(0, 0.6, -0.8),
                  hand_l=(0.27, -0.12, 0.60), elbow_l=(1, 0.5, 0), aim_l=(-0.2, -0.4, -1), palm_l=(-0.3, 0.8, -0.3),
                  hand_r=(-0.33, -0.22, 0.05), elbow_r=(-0.6, 1, 0.2), curl_l=0.4, curl_r=0.2)
    rise = with_(lunge, hips=(0, 0.14, 0.77), pitch=16, bend=22, neck=-22,
                 foot_r=(-0.20, 0.30, 0.11), knee_r=(-0.15, -1, -0.2), toe_r=(-0.1, -0.7, -0.7), flat_r=True,
                 hand_l=(0.34, -0.14, 0.70), aim_l=(-0.05, -0.3, -1), palm_l=(-1, 0.2, 0),
                 hand_r=(-0.36, -0.08, 0.66), aim_r=(0.05, -0.3, -1), palm_r=(1, 0.2, 0),
                 elbow_r=(-0.5, 1, 0), curl_l=0.6, curl_r=0.7)
    stand = dict(hips=(0, 0.06, 0.965), pitch=2, bend=3, neck=2, look=0,
                 hand_l=(0.37, -0.01, 0.80), elbow_l=(0.6, 1, 0), aim_l=(0.05, -0.15, -1), palm_l=(-1, 0.1, 0),
                 hand_r=(-0.37, -0.01, 0.80), elbow_r=(-0.6, 1, 0), aim_r=(-0.05, -0.15, -1), palm_r=(1, 0.1, 0),
                 foot_l=(0.20, 0.04, 0.078), knee_l=(0.1, -1, 0), toe_l=(0.12, -0.9, -0.42), flat_l=True,
                 foot_r=(-0.20, 0.08, 0.078), knee_r=(-0.1, -1, 0), toe_r=(-0.12, -0.9, -0.42), flat_r=True,
                 curl_l=0.85, curl_r=0.95)
    animate(rig, P, "push_up", 5.0, [
        (0.0, prone), (0.6, with_(prone, curl_r=0.8, look=14)), (1.2, plant), (1.9, press), (2.6, fours),
        (2.95, with_(fours, hips=(0, 0.29, 0.62), pitch=58, foot_l=(0.24, 0.36, 0.28), knee_l=(0.6, -0.6, -0.2),
                           hand_l=(0.36, -0.20, 0.32))), (3.3, lunge), (4.0, rise), (4.7, stand), (5.0, with_(stand, neck=-3)),
    ])


def sci_anims(rig, P, H):
    s = H / 1.75
    feet = dict(foot_l=(0.15, 0.02, 0.085), knee_l=(0.1, -1, 0), toe_l=(0.15, -0.9, -0.4), flat_l=True,
                foot_r=(-0.15, 0.04, 0.085), knee_r=(-0.1, -1, 0), toe_r=(-0.15, -0.9, -0.4), flat_r=True)
    # writing on a board held in the left hand
    write = dict(feet, hips=(0, 0.06, 0.93 * s), pitch=6, bend=24, neck=6, look=-6,
                 hand_l=(0.10, -0.30 * s, 1.08 * s), elbow_l=(1, 0.4, -0.3), aim_l=(-0.9, -0.35, 0.1), palm_l=(0, 0.3, 1),
                 hand_r=(-0.10, -0.33 * s, 1.16 * s), elbow_r=(-1, 0.4, -0.5), aim_r=(0.75, -0.45, -0.3),
                 palm_r=(0.2, 0.1, -1), curl_l=0.3, curl_r=0.65)
    keys = [(0.0, write)]
    for i, (dx, dz) in enumerate(((0.025, 0.0), (0.0, 0.006), (0.04, -0.004), (0.01, 0.004), (0.05, 0.0))):
        keys.append((0.3 + i * 0.3, with_(write, hand_r=(-0.10 + dx, -0.33 * s, 1.16 * s + dz))))
    keys += [(2.2, with_(write, neck=-8, look=8, bend=19, hand_r=(-0.13, -0.31 * s, 1.17 * s))),
             (3.0, write)]
    animate(rig, P, "stand_write", 3.0, keys)
    # both hands planted on a 0.9 m table in front of him
    lean = dict(feet, hips=(0, 0.14, 0.89 * s), pitch=16, bend=32, neck=-20,
                hand_l=(0.29, -0.46, 0.93), elbow_l=(1, 0.6, 0), aim_l=(-0.25, -1, -0.12), palm_l=(0, 0, -1),
                hand_r=(-0.29, -0.46, 0.93), elbow_r=(-1, 0.6, 0), aim_r=(0.25, -1, -0.12), palm_r=(0, 0, -1),
                curl_l=0.12, curl_r=0.12)
    animate(rig, P, "lean_table", 4.0, [
        (0.0, lean), (1.4, with_(lean, bend=36, neck=-12, hips=(0, 0.13, 0.885 * s))),
        (2.4, with_(lean, bend=36, neck=-10, look=16, hips=(0, 0.13, 0.885 * s))),
        (4.0, lean),
    ])


def prisoner_anims(rig, P, H, tank):
    s = H / 1.75
    if tank:
        # propped up on the tank bolted to his back
        lie = dict(hips=(0, 0, 0.13), pitch=-66, bend=-4, neck=-16, look=25)
        hands = dict(hand_l=(0.45, 0.06, 0.05), hand_r=(-0.45, 0.06, 0.05))
    else:
        lie = dict(hips=(0, 0, 0.12), pitch=-90, bend=0, neck=0, look=28)
        hands = dict(hand_l=(0.40, -0.04, 0.05), hand_r=(-0.40, -0.04, 0.05))
    lie.update(hands, elbow_l=(1, 0, 0.1), aim_l=(0.2, -1, -0.02), palm_l=(-0.2, 0, 1),
               elbow_r=(-1, 0, 0.1), aim_r=(-0.2, -1, -0.02), palm_r=(0.2, 0, 1),
               foot_l=(0.20, -0.85 * s, 0.09), knee_l=(0, 0, 1), foot_r=(-0.16, -0.87 * s, 0.09), knee_r=(0, 0, 1),
               toe_l=(0.4, -0.5, 0.7), toe_r=(-0.4, -0.5, 0.7), curl_l=0.3, curl_r=0.3)
    sit = with_(lie, hips=(0, 0, 0.13), pitch=-14, bend=26, neck=-30, look=0,
                hand_l=(0.34, -0.36, 0.42), elbow_l=(1, 0.5, 0), aim_l=(0.1, -1, 0.1), palm_l=(-1, 0, 0.3),
                hand_r=(-0.42, -0.24, 0.52), elbow_r=(-1, 0.4, -0.2), aim_r=(-0.2, -0.8, 0.4), palm_r=(1, 0, 0.3),
                foot_l=(0.20, -0.82 * s, 0.09), foot_r=(-0.17, -0.62 * s, 0.09), curl_l=0.65, curl_r=0.5)
    whip = with_(sit, pitch=-3, bend=14, neck=-42)
    animate(rig, P, "jerk_up", 2.0, [
        (0.0, lie), (0.55, with_(lie, curl_r=0.7)), (0.65, with_(lie, neck=lie["neck"] - 14, curl_r=0.9, curl_l=0.6)),
        (0.95, whip), (1.15, sit), (1.3, with_(sit, look=14, neck=-20, twist=4)), (1.42, with_(sit, look=-10, twist=-3)),
        (1.6, with_(sit, look=6, neck=-26)), (2.0, with_(sit, look=2, bend=30, neck=-18)),
    ])


# ---------------------------------------------------------------- characters

def arm_t(rig, bone, co):
    """0 at the shoulder, 1 at the elbow, 2 at the wrist."""
    if bone.startswith("upperarm"):
        return bone_t(rig, bone, co)
    return 1.0 + bone_t(rig, bone, co)


def finish(name, rig, parts, body, bvh_source, chest):
    bvh = BVHTree.FromObject(bvh_source, bpy.context.evaluated_depsgraph_get())
    for ob, kind in parts:
        if kind:
            paint(ob, kind, bvh, chest, 1024 if kind in ("skin", "cloth", "coat", "skirt") else 512)
    bpy.data.objects.remove(bvh_source)
    bones = {b.name for b in rig.data.bones}
    meshes = [ob for ob, _ in parts]
    for ob in meshes:
        ob.parent = rig
        ob.modifiers.clear()
        for g in list(ob.vertex_groups):
            if g.name not in bones:
                ob.vertex_groups.remove(g)
    bpy.ops.object.select_all(action="DESELECT")
    for ob in meshes:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = body
    bpy.ops.object.join()
    body.name = name + "_mesh"
    body.modifiers.new("Armature", "ARMATURE").object = rig
    rig.name = name + "_rig"
    body.data.calc_loop_triangles()
    print("TRIS", name, len(body.data.loop_triangles))


def export(name, rig):
    bpy.context.scene.render.fps = FPS
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT, "art-src", "cinematic", "people", name + ".blend"),
                                compress=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "glb", name + ".glb"), export_format="GLB",
                              export_animation_mode="NLA_TRACKS", export_force_sampling=True,
                              export_image_format="NONE", export_apply=False, export_yup=True,
                              export_def_bones=False, export_optimize_animation_size=False)


def prepare(macro):
    body, rig = make_body(macro)
    body_ids = group_members(body, "body")
    skirt_ids = group_members(body, "helper-skirt")
    skirt = dup(body, "skirt")
    keep_verts(skirt, skirt_ids)
    keep_verts(body, body_ids)
    body.data.update()
    H = max(v.co.z for v in body.data.vertices)
    chest = rig.data.bones["spine_03"].tail_local.z  # base of the neck area
    return body, rig, skirt, H, chest


def build_nine():
    body, rig, skirt, H, chest = prepare(dict(age=0.5, muscle=0.86, weight=0.42, height=0.6, proportions=0.85))
    bpy.data.objects.remove(skirt)
    body.name = "nine_body"
    source = dup(body, "nine_source")
    waist = rig.data.bones["spine_01"].head_local.z + 0.02

    def shirt(region, bone, co):
        jag = 0.05 * nz(co, 25.0, 2.0) + 0.025 * nz(co, 70.0, 3.0)
        if region == "torso":
            return co.z > waist - 0.05 + jag
        if region == "upperarm":
            return bone_t(rig, bone, co) < (0.72 if bone.endswith("_l") else 0.34) + jag * 3
        return region == "neck" and co.z < chest + 0.075

    def trousers(region, bone, co):
        jag = 0.06 * nz(co, 22.0, 5.0)
        if region == "torso":
            return co.z <= waist + 0.02
        if region == "thigh":
            return True
        return region == "calf" and bone_t(rig, bone, co) < 0.80 + jag * 4

    def bandage(region, bone, co):
        jag = 0.02 * nz(co, 60.0, 8.0)
        return bone == "lowerarm_l" and 0.22 + jag * 3 < bone_t(rig, bone, co) < 0.97 + jag

    parts = [(shell(body, rig, "nine_shirt", shirt, 0.017, 0.010, 10, 2.0), "cloth"),
             (shell(body, rig, "nine_trousers", trousers, 0.028, 0.012, 24, 4.0), "cloth"),
             (shell(body, rig, "nine_bandage", bandage, 0.0045, 0.0012, 0, 6.0), "bandage")]
    for ob in veins(source, rig):
        parts.append((ob, None))
    hide_covered(body, rig, lambda r, b, co: shirt(r, b, co) or trousers(r, b, co), 2)
    set_mat(body, "skin")
    parts.insert(0, (body, "skin"))
    # the two cloth parts share one texture: join them before painting
    bpy.ops.object.select_all(action="DESELECT")
    parts[1][0].select_set(True)
    parts[2][0].select_set(True)
    bpy.context.view_layer.objects.active = parts[1][0]
    bpy.ops.object.join()
    del parts[2]
    finish("nine", rig, parts, body, source, chest)
    P = Poser(rig)
    nine_anims(rig, P)
    export("nine", rig)


def glasses(rig, source):
    head = rig.data.bones["head"]
    bvh = BVHTree.FromObject(source, bpy.context.evaluated_depsgraph_get())
    eye_z = head.head_local.z + (head.tail_local.z - head.head_local.z) * 0.36
    hit = bvh.ray_cast(V((0.032, -0.5, eye_z)), Y, 1.0)
    front = (hit[0].y if hit[0] else -0.12) - 0.014
    out = []
    for sx in (1, -1):
        ring = [V((sx * 0.034 + 0.025 * math.cos(math.tau * i / 16), front, eye_z + 0.019 * math.sin(math.tau * i / 16)))
                for i in range(17)]
        out.append(tube("rim", ring, [0.0032] * 17, "person_frame", 5))
        side = bvh.ray_cast(V((sx * 0.3, front + 0.11, eye_z + 0.008)), V((-sx, 0, 0)), 0.4)[0]
        tx = (side.x if side else sx * 0.078) + sx * 0.004
        out.append(tube("temple", [V((sx * 0.059, front, eye_z + 0.004)), V((tx, front + 0.035, eye_z + 0.01)),
                                   V((tx, front + 0.11, eye_z + 0.008)), V((tx * 0.95, front + 0.13, eye_z - 0.022))],
                        [0.003] * 4, "person_frame", 4))
    out.append(tube("bridge", [V((0.009, front, eye_z + 0.006)), V((-0.009, front, eye_z + 0.006))], [0.0028] * 2,
                    "person_frame", 4))
    for ob in out:
        g = ob.vertex_groups.new(name="head")
        g.add(range(len(ob.data.vertices)), 1.0, "REPLACE")
    return out


def build_sci():
    body, rig, skirt, H, chest = prepare(dict(age=1.0, muscle=0.22, weight=0.32, height=0.5, proportions=0.4))
    body.name = "sci_body"
    source = dup(body, "sci_source")
    waist = rig.data.bones["spine_01"].head_local.z + 0.02

    def coat(region, bone, co):
        if region == "torso":
            return co.z > waist - 0.06
        if region == "upperarm":
            return True
        if region == "lowerarm":
            return bone_t(rig, bone, co) < 0.93
        return region == "neck" and co.z < chest + 0.085

    def trousers(region, bone, co):
        if region == "torso":
            return co.z <= waist + 0.02
        return region == "thigh" or (region == "calf" and bone_t(rig, bone, co) < 0.96)

    def gloves(region, bone, co):
        return region == "hand" or (region == "lowerarm" and bone_t(rig, bone, co) > 0.84)

    def shoes(region, bone, co):
        return region == "foot" or (region == "calf" and bone_t(rig, bone, co) > 0.86)

    top = shell(body, rig, "sci_coat", coat, 0.022, 0.008, 5, 7.0, "coat")
    legs = shell(body, rig, "sci_trousers", trousers, 0.012, 0.006, 5, 8.0)
    hands = shell(body, rig, "sci_gloves", gloves, 0.0028, 0.0006, 0, 9.0, "glove")
    feet = shell(body, rig, "sci_shoes", shoes, 0.016, 0.0, 30, 10.0, "glove")
    # the long tail of the coat: MakeHuman's skirt helper, pushed out, cut at the shin and split in front
    bm = bmesh.new()
    bm.from_mesh(skirt.data)
    bm.normal_update()
    hem = H * 0.22
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if (lambda c: c.z < hem + 0.04 * nz(c, 18.0, 4.0)
                                                       or (abs(c.x) < 0.035 and c.y < 0))(f.calc_center_median())],
                     context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    hip = waist
    for v in bm.verts:
        flare = 1.0 + 0.10 * max(hip - v.co.z, 0.0)
        v.co.x *= flare * 1.04
        v.co.y = v.co.y * flare * 1.08 + 0.008 * nz(v.co, 14.0, 12.0)
    bm.to_mesh(skirt.data)
    bm.free()
    skirt.name = "sci_skirt"
    set_mat(skirt, "coat")
    # the helper's UVs overlap: unwrap round the body instead, with the seam in the front split
    uvs = skirt.data.uv_layers.active.data
    high = max(v.co.z for v in skirt.data.vertices)
    low = min(v.co.z for v in skirt.data.vertices)
    for loop in skirt.data.loops:
        co = skirt.data.vertices[loop.vertex_index].co
        uvs[loop.index].uv = (0.5 + 0.49 * math.atan2(co.x, co.y) / math.pi, 0.01 + 0.98 * (co.z - low) / (high - low))
    surface_weights(source)(skirt)
    hide_covered(body, rig, lambda r, b, co: coat(r, b, co) or trousers(r, b, co) or gloves(r, b, co) or shoes(r, b, co))
    set_mat(body, "skin")
    parts = [(body, "skin"), (top, "coat"), (legs, "cloth"), (hands, "glove"), (skirt, "skirt")]
    bpy.ops.object.select_all(action="DESELECT")
    feet.select_set(True)
    hands.select_set(True)
    bpy.context.view_layer.objects.active = hands
    bpy.ops.object.join()
    for ob in glasses(rig, source):
        parts.append((ob, None))
    finish("sci", rig, parts, body, source, chest)
    P = Poser(rig)
    sci_anims(rig, P, H)
    export("scientist", rig)


def build_prisoner(tank):
    body, rig, skirt, H, chest = prepare(dict(age=0.55, muscle=0.12, weight=0.0, height=0.55, proportions=0.35))
    bpy.data.objects.remove(skirt)
    body.name = "pris_body"
    waist = rig.data.bones["spine_01"].head_local.z + 0.02
    # starve him further: hollow belly, ridged ribs
    me = body.data
    normals = [v.normal.copy() for v in me.vertices]
    for v, n in zip(me.vertices, normals):
        p = v.co
        if abs(p.x) < 0.19 and chest - 0.24 < p.z < chest - 0.01:
            rib = max(math.cos((p.z + abs(p.x) * 0.5) * math.tau / 0.037), 0.0)
            v.co -= n * 0.006 * rib * min(abs(p.x) / 0.04, 1.0)
        if abs(p.x) < 0.13 and waist - 0.06 < p.z < chest - 0.24 and p.y < 0:
            v.co.y += 0.028 * math.sin(math.pi * (p.z - waist + 0.06) / (chest - 0.18 - waist))
    source = dup(body, "pris_source")

    def trousers(region, bone, co):
        jag = 0.06 * nz(co, 24.0, 15.0)
        if region == "torso":
            return co.z <= waist + jag * 0.4
        return region == "thigh" or (region == "calf" and bone_t(rig, bone, co) < 0.55 + jag * 5)

    legs = shell(body, rig, "pris_trousers", trousers, 0.022, 0.010, 18, 16.0)
    hide_covered(body, rig, trousers)
    set_mat(body, "skin")
    finish("pris", rig, [(body, "skin"), (legs, "cloth")], body, source, chest)
    P = Poser(rig)
    prisoner_anims(rig, P, H, tank)
    export("prisoner_tank" if tank else "prisoner", rig)


def main():
    os.makedirs(os.path.join(OUT, "tex"), exist_ok=True)
    os.makedirs(os.path.join(OUT, "glb"), exist_ok=True)
    only = os.environ.get("PEOPLE_ONLY", "")
    for name, fn in (("nine", build_nine), ("sci", build_sci), ("prisoner", lambda: build_prisoner(False)),
                     ("prisoner_tank", lambda: build_prisoner(True))):
        if not only or name in only.split(","):
            fn()
            print("BUILT", name)


try:
    main()
except Exception as e:
    print("BUILD FAILED:", type(e).__name__, str(e)[:300], traceback.format_exc().splitlines()[-4:], file=sys.stderr)
    sys.exit(1)
