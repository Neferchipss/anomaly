"""Builds the Brute (centaur gunner) from NEFER's approved Higgsfield model: rigid parts, 2K texture set, brute.blend, brute.glb.

SOURCE (NEFER, 2026-12-09): `higgsfield-brute.glb`, a Hunyuan3D v3 mesh (~40k tris, 4K PBR textures, ~1 unit across), approved
from concept version A.  It is NOT in git: download it first (see the task text / kb/references/brute.md):
    python -c "import urllib.request,os; os.makedirs('.swarm/src',exist_ok=True); u='https://github.com/Neferchipss/anomaly/releases/download/art-sources/'; urllib.request.urlretrieve(u+'higgsfield-brute.glb', '.swarm/src/higgsfield-brute.glb')"
Run:  node scripts/agent-tools.mjs blender  with .swarm/blender.json { "script": "art-src/enemies/brute/build_brute.py" }

What it does (the design, proportions and palette of the source are NOT changed):
  1. scales it to real size (4x: ~3.0 m at the shoulder, crest ~3.6 m), turns it 45 degrees so the body axis is +Y (Godot -Z),
     feet on z = 0, body axis on x = 0.  Blender space: Z up, faces +Y, left on -X.
  2. labels every UV island (plate) with a part by region, welds the seams, decimates ~40k -> ~21k tris (UVs are kept, so the
     source texture still fits), cuts the mesh into the 13 rigid parts at the joints and caps the cuts.
  3. 2K texture set from the source's 4K set (albedo, normal, ORM); orange in the albedo that is not on the drum / tank is
     toned to rust so amber #ffb21f is only on the weakpoints.
  4. models the broken versions (feed_drum_stump, rear_tank_burst), pivots at the joints, parents the parts, exports.
Parts: body > torso > head, gatling_arm > gatling_barrel, feed_drum, feed_drum_stump ; body > leg_fl/fr/rl/rr, rear_tank,
rear_tank_burst.  Only feed_drum and rear_tank are amber (material brute_amber).
"""
import colorsys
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
SRC_GLB = os.path.join(ROOT, ".swarm", "src", "higgsfield-brute.glb")
BLEND = os.path.join(HERE, "brute.blend")
TEXDIR = os.path.join(HERE, "textures")
GLB = os.path.join(ROOT, "game", "art", "enemies", "brute", "brute.glb")

SCALE = 4.0
CEN = (-0.2575, -0.5507)          # mean of the four hoof centres in the scaled source frame
SHIFT_X = 0.13                    # puts the body axis on x = 0 (measured on the aligned mesh)
KEEP = 0.5                        # decimate ratio
RES = 2048
AMBER = "#ffb21f"
NOBAKE = os.path.exists(os.path.join(ROOT, ".swarm", "nobake"))
C45 = math.sqrt(0.5)

PARTS = ["body", "torso", "head", "leg_fl", "leg_fr", "leg_rl", "leg_rr", "gatling_arm", "gatling_barrel",
         "feed_drum", "rear_tank"]
PARENT = {"torso": "body", "head": "torso", "gatling_arm": "torso", "gatling_barrel": "gatling_arm",
          "feed_drum": "torso", "feed_drum_stump": "torso", "leg_fl": "body", "leg_fr": "body", "leg_rl": "body",
          "leg_rr": "body", "rear_tank": "body", "rear_tank_burst": "body"}
FEET = {}


def lin(hexstr):
    h = hexstr.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    c = [v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in c]
    return (*c, 1.0)


# ------------------------------------------------------------------------------------------------ classification
def set_feet(co):
    low = co[co[:, 2] < 0.3][:, :2]
    rng = np.random.default_rng(1)
    best = None
    for _ in range(20):
        cen = low[rng.choice(len(low), 4, replace=False)]
        for _ in range(30):
            d = np.linalg.norm(low[:, None] - cen[None], axis=2)
            lab = d.argmin(1)
            cen = np.array([low[lab == k].mean(0) if (lab == k).any() else cen[k] for k in range(4)])
        err = d.min(1).sum()
        if best is None or err < best[0]:
            best = (err, cen.copy())
    cen = best[1]
    order = np.argsort(-cen[:, 1])
    fl, fr = sorted(cen[order[:2]], key=lambda p: p[0])
    rl, rr = sorted(cen[order[2:]], key=lambda p: p[0])
    FEET.update({"leg_fl": fl, "leg_fr": fr, "leg_rl": rl, "leg_rr": rr})


def nearest_leg(p):
    return min(FEET, key=lambda k: (p[0] - FEET[k][0]) ** 2 + (p[1] - FEET[k][1]) ** 2)


def classify_point(p):
    """Region rules on the aligned (unshifted) source: first match wins."""
    x, y, z = p
    if z > 2.9 and -0.55 < x < 0.05 and y > 0.45:
        return "head"
    if -0.62 < x < 0.12 and -0.55 < y < 0.05 and 1.78 < z < 2.3:
        return "rear_tank"
    if -1.05 < x < -0.38 and 0.2 < y < 0.95 and 2.45 < z < 3.2:
        return "feed_drum"
    if y > 1.95 and 1.3 < z < 2.4:
        return "gatling_barrel"
    if y > 1.5 and 1.3 < z < 2.5 and x > -0.45:
        return "gatling_arm"
    if x > 0.17 and y > 0.3 and z > 1.45:
        return "gatling_arm"
    if z < 1.1:
        return nearest_leg(p)
    if y > 0.2 and z < 1.3:
        return nearest_leg(p)
    if y < -0.45 and z < 1.65:
        return nearest_leg(p)
    if (z > 1.95 and y > 0.0) or (z > 1.5 and y > 0.7):
        return "torso"
    return "body"


# ------------------------------------------------------------------------------------------------ textures
def img_pixels(img):
    a = np.empty(len(img.pixels), dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(img.size[1], img.size[0], 4)


def new_image(name, arr, srgb):
    """Write the PNG ourselves (8-bit RGBA, rows top-down) and load it: bpy's pixels setter silently zeroes here."""
    import struct
    import zlib
    h, w = arr.shape[:2]
    rgba = (np.clip(arr, 0, 1) * 255 + 0.5).astype(np.uint8)[::-1]
    raw = b"".join(b"\x00" + rgba[i].tobytes() for i in range(h))

    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)

    png = (b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
           + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))
    os.makedirs(TEXDIR, exist_ok=True)
    path = os.path.join(TEXDIR, name + ".png")
    with open(path, "wb") as fh:
        fh.write(png)
    im = bpy.data.images.load(path)
    im.name = name
    im.colorspace_settings.name = "sRGB" if srgb else "Non-Color"
    return im


def small(img, res):
    im = img.copy()
    im.scale(res, res)
    return img_pixels(im).copy()


def raster_uv_mask(tris_uv, res):
    """Rasterise triangles given as (3,2) uv arrays into a boolean mask (res x res), dilated by 2 px."""
    mask = np.zeros((res, res), dtype=bool)
    for t in tris_uv:
        p = t * res
        x0, y0 = np.floor(p.min(0)).astype(int) - 1
        x1, y1 = np.ceil(p.max(0)).astype(int) + 1
        x0, y0 = max(x0, 0), max(y0, 0)
        x1, y1 = min(x1, res - 1), min(y1, res - 1)
        if x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        a, b, c = p
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-9:
            continue
        l1 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den
        l2 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
        l3 = 1 - l1 - l2
        inside = (l1 >= -0.02) & (l2 >= -0.02) & (l3 >= -0.02)
        mask[y0:y1 + 1, x0:x1 + 1] |= inside
    for _ in range(2):
        m = mask.copy()
        m[1:] |= mask[:-1]
        m[:-1] |= mask[1:]
        m[:, 1:] |= mask[:, :-1]
        m[:, :-1] |= mask[:, 1:]
        mask = m
    return mask


def tone_down_orange(rgb, keep_mask):
    """Pixels that read as amber (hue 28-52 deg, bright, saturated) outside `keep_mask` become rust brown."""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx = np.max(rgb, axis=-1)
    mn = np.min(rgb, axis=-1)
    d = mx - mn + 1e-8
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) * 60.0
    s = d / (mx + 1e-8)
    hit = (h > 24) & (h < 55) & (s > 0.5) & (mx > 0.62) & (~keep_mask)
    out = rgb.copy()
    # pull toward a dark rust: keep hue ~ 20 deg, value x0.55, saturation x0.85
    scale = np.where(hit, 0.55, 1.0)
    out[..., 0] = np.where(hit, mx * scale, r)
    out[..., 1] = np.where(hit, mx * scale * 0.52, g)
    out[..., 2] = np.where(hit, mx * scale * 0.26, b)
    return out, int(hit.sum())


# ------------------------------------------------------------------------------------------------ geometry helpers
def faces_by_label(bm, label_idx):
    return [f for f in bm.faces if f.material_index == label_idx]


def split_part(src_mesh, keep_idx, name):
    bm = bmesh.new()
    bm.from_mesh(src_mesh)
    kill = [f for f in bm.faces if f.material_index != keep_idx]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    return me


def cap_holes(me, label):
    """Fill the open cuts so a rotating rigid part never shows its hollow inside. Caps take the mean UV of their rim."""
    bm = bmesh.new()
    bm.from_mesh(me)
    uvl = bm.loops.layers.uv.active
    border = [e for e in bm.edges if e.is_boundary]
    if not border:
        bm.free()
        return 0
    before = set(f.index for f in bm.faces)
    res = bmesh.ops.holes_fill(bm, edges=border, sides=4096)
    new_faces = res["faces"]
    tri = bmesh.ops.triangulate(bm, faces=new_faces)["faces"]
    for f in tri:
        uvs = []
        for v in f.verts:
            for lp in v.link_loops:
                if lp.face not in tri and lp.face not in new_faces:
                    uvs.append(lp[uvl].uv.copy())
        if uvs:
            mean = sum(uvs, Vector((0, 0))) / len(uvs)
        else:
            mean = Vector((0.5, 0.5))
        for lp in f.loops:
            lp[uvl].uv = mean
        f.smooth = False
    n = len(tri)
    bm.to_mesh(me)
    bm.free()
    me.validate()
    return n


def object_from_mesh(me, name):
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def set_origin(ob, pivot):
    pivot = Vector(pivot)
    ob.data.transform(Matrix.Translation(-pivot))
    ob.location = pivot


def tris(ob):
    ob.data.calc_loop_triangles()
    return len(ob.data.loop_triangles)


# ------------------------------------------------------------------------------------------------ broken parts
def make_stump(name, center, radius, height, axis, seed, jag=0.35):
    """A short charred cylinder with a torn rim: the broken feed drum / burst tank (flat dark, no amber)."""
    rng = np.random.default_rng(seed)
    bm = bmesh.new()
    seg = 14
    rings = 3
    verts = []
    for r in range(rings + 1):
        t = r / rings
        ring = []
        for i in range(seg):
            a = 2 * math.pi * i / seg
            top_cut = 1.0 if r < rings else 1.0 - jag * rng.random()
            rad = radius * (1.0 + (0.06 if r == 1 else 0.0)) * (0.86 if r == rings else 1.0)
            h = height * t * (top_cut if r == rings else 1.0)
            ring.append(bm.verts.new((rad * math.cos(a), rad * math.sin(a), h)))
        verts.append(ring)
    for r in range(rings):
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((verts[r][i], verts[r][j], verts[r + 1][j], verts[r + 1][i]))
    bm.faces.new(verts[0][::-1])
    # jagged splinters standing up from the torn rim
    top = verts[rings]
    for i in range(0, seg, 2):
        a, b = top[i], top[(i + 1) % seg]
        tip = bm.verts.new((((a.co.x + b.co.x) / 2) * 0.8, ((a.co.y + b.co.y) / 2) * 0.8,
                            max(a.co.z, b.co.z) + height * (0.25 + 0.35 * rng.random())))
        bm.faces.new((a, b, tip))
    bm.faces.new(top[::-1][:0] or top[::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    # orient the cylinder's axis (z) onto `axis`, then move to `center` (all world space)
    z = Vector((0, 0, 1))
    rot = z.rotation_difference(Vector(axis).normalized()).to_matrix().to_4x4()
    me.transform(Matrix.Translation(Vector(center)) @ rot)
    return me


# ------------------------------------------------------------------------------------------------ materials
def game_material(name, albedo, normal, orm):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")

    def tex(img):
        node = nt.nodes.new("ShaderNodeTexImage")
        node.image = img
        return node

    nt.links.new(tex(albedo).outputs[0], bsdf.inputs["Base Color"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex(normal).outputs[0], nm.inputs["Color"])
    nt.links.new(nm.outputs[0], bsdf.inputs["Normal"])
    sep = nt.nodes.new("ShaderNodeSeparateColor")
    nt.links.new(tex(orm).outputs[0], sep.inputs[0])
    nt.links.new(sep.outputs[1], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs[2], bsdf.inputs["Metallic"])
    group = bpy.data.node_groups.get("glTF Material Output")
    if group is None:
        group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        group.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    g = nt.nodes.new("ShaderNodeGroup")
    g.node_tree = group
    nt.links.new(sep.outputs[0], g.inputs["Occlusion"])
    return m


def flat_material(name, hexcolor, rough, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = lin(hexcolor)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = 0.0
    if emit:
        bsdf.inputs["Emission Color"].default_value = lin(hexcolor)
        bsdf.inputs["Emission Strength"].default_value = emit
    return m


# ------------------------------------------------------------------------------------------------ main
def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=SRC_GLB)
    src = next(o for o in bpy.data.objects if o.type == "MESH")
    me = src.data
    # 1. scale / align (vertex data, no object transform): glTF Y-up -> Z-up, face +Y, 45 deg about Z, feet on z = 0
    bm = bmesh.new()
    bm.from_mesh(me)
    for v in bm.verts:
        x, y, z = v.co
        x, y, z = -x * SCALE, z * SCALE, y * SCALE
        x, y = x - CEN[0], y - CEN[1]
        v.co = (x * C45 - y * C45, x * C45 + y * C45, z)
    bm.to_mesh(me)
    bm.free()
    for ob in (src,):
        ob.rotation_mode = "XYZ"
        ob.rotation_euler = (0, 0, 0)
        ob.rotation_quaternion = (1, 0, 0, 0)
        ob.location = (0, 0, 0)
        ob.scale = (1, 1, 1)
    bpy.context.view_layer.update()
    co = np.array([v.co[:] for v in me.vertices])
    set_feet(co)
    print("FEET", {k: np.round(v, 2).tolist() for k, v in FEET.items()})

    # source textures -> 2K
    imgs = {i.name: i for i in bpy.data.images}
    alb_src = next(i for n, i in imgs.items() if n.endswith("pbr_20250901"))
    nrm_src = next(i for n, i in imgs.items() if n.endswith("_normal"))
    mr_src = next(i for n, i in imgs.items() if "metallic" in n)
    print("SRCIMG", alb_src.name, alb_src.size[:], alb_src.has_data, alb_src.packed_file is not None, mr_src.name, nrm_src.name)
    alb = small(alb_src, RES)
    print("ALB stats", alb.shape, float(alb[..., :3].mean()), float(alb[..., :3].max()))
    nrm = small(nrm_src, RES)
    mr = small(mr_src, RES)

    # 2. label every UV island (separate component) with a part, by the area-weighted vote of its faces
    bm = bmesh.new()
    bm.from_mesh(me)
    bm.faces.ensure_lookup_table()
    parent = list(range(len(bm.faces)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for e in bm.edges:
        fs = e.link_faces
        for i in range(1, len(fs)):
            ra, rb = find(fs[0].index), find(fs[i].index)
            if ra != rb:
                parent[ra] = rb
    islands = {}
    for f in bm.faces:
        islands.setdefault(find(f.index), []).append(f)
    names = PARTS
    uvl = bm.loops.layers.uv.active
    amber_uv = []
    for fs in islands.values():
        votes = {}
        for f in fs:
            k = classify_point(f.calc_center_median())
            votes[k] = votes.get(k, 0.0) + f.calc_area()
        win = max(votes, key=votes.get)
        for f in fs:
            f.material_index = names.index(win)
            if win in ("feed_drum", "rear_tank"):
                amber_uv.append(np.array([lp[uvl].uv[:] for lp in f.loops]))
    # texture: keep the amber only where the drum / tank sit
    keep = raster_uv_mask(amber_uv, RES)
    rgb, hits = tone_down_orange(alb[..., :3], keep)
    print("TONED orange pixels:", hits, "kept amber px:", int(keep.sum()))
    alb[..., :3] = rgb

    # 3. weld the UV seams (loops keep their UVs), triangulate, decimate, drop custom normals
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    labels = np.zeros(len(me.polygons), dtype=np.int32)
    me.polygons.foreach_get("material_index", labels)
    me.materials.clear()
    for n in names:
        me.materials.append(bpy.data.materials.new("lab_" + n))
    me.polygons.foreach_set("material_index", labels)
    bpy.context.view_layer.objects.active = src
    for o in bpy.context.view_layer.objects:
        o.select_set(o == src)
    try:
        bpy.ops.mesh.customdata_custom_splitnormals_clear()
    except Exception:
        pass
    print("WELDED tris", tris(src))
    mod = src.modifiers.new("dec", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = KEEP
    bpy.ops.object.modifier_apply(modifier=mod.name)
    print("DECIMATED tris", tris(src))
    me = src.data

    # 4. cut into parts, cap, shift onto x = 0
    part_meshes = {}
    for i, n in enumerate(names):
        pm = split_part(me, i, n)
        capped = cap_holes(pm, n)
        pm.transform(Matrix.Translation((SHIFT_X, 0, 0)))
        part_meshes[n] = pm
        print("PART", n, "faces", len(pm.polygons), "caps", capped)
    bpy.data.objects.remove(src)

    # 5. textures and materials
    mr_out = np.ones_like(mr)
    mr_out[..., 1] = mr[..., 1]
    mr_out[..., 2] = mr[..., 2]
    nrm[..., 3] = 1.0
    alb[..., 3] = 1.0
    albedo = new_image("brute_albedo", alb, True)
    normal = new_image("brute_normal", nrm, False)
    orm = new_image("brute_orm", mr_out, False)
    body_mat = game_material("brute", albedo, normal, orm)
    amber_mat = flat_material("brute_amber", AMBER, 0.5, emit=0.35)
    burnt_mat = flat_material("brute_burnt", "#2b2a30", 0.85)

    objs = {}
    for n, pm in part_meshes.items():
        ob = object_from_mesh(pm, n)
        pm.materials.clear()
        pm.materials.append(amber_mat if n in ("feed_drum", "rear_tank") else body_mat)
        for p in pm.polygons:
            p.material_index = 0
            p.use_smooth = True
        objs[n] = ob

    # 6. pivots at the joints (world space, shifted frame)
    def vs(n):
        return np.array([v.co[:] for v in objs[n].data.vertices])

    pivots = {"body": (0.0, 0.0, 0.0)}
    v = vs("torso")
    pivots["torso"] = (0.0, 0.75, 1.85)   # the waist, where the human half meets the barrel
    v = vs("head")
    pivots["head"] = (float(v[:, 0].mean()), float(v[:, 1].mean()), float(v[:, 2].min()) + 0.04)
    v = vs("gatling_arm")
    top = v[v[:, 2] > v[:, 2].max() - 0.35]
    pivots["gatling_arm"] = (float(top[:, 0].max()) - 0.15, float(top[:, 1].mean()), float(v[:, 2].max()) - 0.3)
    v = vs("gatling_barrel")
    pivots["gatling_barrel"] = (float(v[:, 0].mean()), float(v[:, 1].min()), float(v[:, 2].mean()))
    v = vs("feed_drum")
    pivots["feed_drum"] = tuple(float(c) for c in v.mean(0))
    v = vs("rear_tank")
    pivots["rear_tank"] = (float(v[:, 0].mean()), float(v[:, 1].mean()), float(v[:, 2].min()))
    for n in ("leg_fl", "leg_fr", "leg_rl", "leg_rr"):
        v = vs(n)
        topv = v[v[:, 2] > v[:, 2].max() - 0.2]
        pivots[n] = (float(FEET[n][0]) + SHIFT_X, float(topv[:, 1].mean()), float(v[:, 2].max()) - 0.2)

    # broken versions, built at the weak parts' own placement
    d = vs("feed_drum")
    dc = d.mean(0)
    stump = make_stump("feed_drum_stump", (dc[0] - 0.12, dc[1], dc[2]), 0.27, 0.34, (-1, 0, 0), 11)
    t = vs("rear_tank")
    tbase = (t[:, 0].mean(), t[:, 1].mean(), t[:, 2].min())
    burst = make_stump("rear_tank_burst", tbase, 0.25, 0.28, (0, 0, 1), 23, jag=0.55)
    for n, pm in (("feed_drum_stump", stump), ("rear_tank_burst", burst)):
        pm.materials.append(burnt_mat)
        ob = object_from_mesh(pm, n)
        ob["hidden_by_default"] = True
        objs[n] = ob
        for p in pm.polygons:
            p.use_smooth = False
    pivots["feed_drum_stump"] = pivots["feed_drum"]
    pivots["rear_tank_burst"] = pivots["rear_tank"]
    for n, ob in objs.items():
        set_origin(ob, pivots[n])
    bpy.context.view_layer.update()
    for child, par in PARENT.items():
        c, p = objs[child], objs[par]
        c.parent = p
        c.matrix_parent_inverse = Matrix.Identity(4)
        c.location = Vector(pivots[child]) - Vector(pivots[par])
    bpy.context.view_layer.update()

    # 7. stats
    total_vis = 0
    for n, ob in objs.items():
        t = tris(ob)
        if n not in ("feed_drum_stump", "rear_tank_burst"):
            total_vis += t
        print("PART %-16s tris=%6d pivot=(%.2f, %.2f, %.2f) hidden=%s" % (n, t, *pivots[n], bool(ob.get("hidden_by_default"))))
    pts = np.array([(ob.matrix_world @ v.co)[:] for n, ob in objs.items() if n not in ("feed_drum_stump", "rear_tank_burst")
                    for v in ob.data.vertices])
    print("TOTAL visible tris=%d (with broken parts %d); size x=%.2f y=%.2f z=%.2f zmin=%.3f"
          % (total_vis, total_vis + tris(objs["feed_drum_stump"]) + tris(objs["rear_tank_burst"]),
             np.ptp(pts[:, 0]), np.ptp(pts[:, 1]), np.ptp(pts[:, 2]), pts[:, 2].min()))
    sh = np.array([(objs["torso"].matrix_world @ v.co)[:] for v in objs["torso"].data.vertices])
    print("SHOULDER z (torso/arm top excluding head):", float(np.array([(objs['gatling_arm'].matrix_world @ v.co).z
                                                                       for v in objs['gatling_arm'].data.vertices]).max()))

    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    if not NOBAKE:
        for im in (albedo, normal, orm):
            im.pack()
        bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_yup=True, export_apply=True,
                              export_extras=True, export_attributes=False)
    print("EXPORTED", GLB, os.path.getsize(GLB))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    sys.stdout.flush()
    raise
