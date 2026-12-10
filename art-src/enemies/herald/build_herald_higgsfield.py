"""Builds the Herald from NEFER's approved Higgsfield model (#521). Replaces the procedural #443 build (build_herald.py, kept for history).

Source: .swarm/src/higgsfield-herald.glb (release `art-sources`, Hunyuan3D v3, 40k tris, 4K PBR). Not stored in git.
Steps: import -> 3.5 m, facing +Y -> cut the loose pieces into rigid parts (parts_rules.py) -> collapse-decimate each part
(UVs kept, so the source normal/ORM maps still fit) -> textures to 2K -> crown gets an amber-tinted albedo copy + emission
(material `herald_horn`, the viewer's weakpoint hook) -> shattered crown -> pivots at the joints -> .blend + .glb.
Run: node scripts/agent-tools.mjs blender with .swarm/blender.json { "script": "art-src/enemies/herald/build_herald_higgsfield.py" }
"""
import math
import os
import random
import sys
import traceback

import bmesh
import bpy
import numpy as np
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, HERE)
import parts_rules  # noqa: E402
import split_lib  # noqa: E402

SRC = os.path.join(ROOT, ".swarm", "src", "higgsfield-herald.glb")
BLEND = os.path.join(HERE, "herald.blend")
GLB = os.path.join(ROOT, "game", "art", "enemies", "herald", "herald.glb")
TEX = os.path.join(HERE, "textures")
AMBER = (1.0, 0.698, 0.122)  # #ffb21f
PARTS = ["body", "stilt_l", "stilt_r", "horn_crown"]
TARGET = {"body": 8200, "stilt_l": 1150, "stilt_r": 1150, "horn_crown": 4600}


def tris(o):
    o.data.calc_loop_triangles()
    return len(o.data.loop_triangles)


def decimate(o, target):
    n = tris(o)
    if n <= target:
        return
    m = o.modifiers.new("dec", "DECIMATE")
    m.decimate_type = "COLLAPSE"
    m.ratio = target / n
    m.use_collapse_triangulate = True
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.modifier_apply(modifier=m.name)


def find_image(mat, kind):
    for n in mat.node_tree.nodes:
        if n.type == "TEX_IMAGE" and n.image:
            nm = n.image.name.lower()
            if kind == "normal" and "normal" in nm:
                return n
            if kind == "orm" and "metallic" in nm:
                return n
            if kind == "albedo" and "normal" not in nm and "metallic" not in nm:
                return n
    raise RuntimeError("no %s image in %s" % (kind, mat.name))


def shrink(img, name, size=2048):
    img.scale(size, size)
    img.name = name
    return img


def save_png(img, fname):
    img.filepath_raw = os.path.join(TEX, fname)
    img.file_format = "PNG"
    img.save()


def amber_copy(albedo):
    """Same atlas, recoloured amber (shape shading kept) for the crown. Linear->amber by luminance."""
    w, h = albedo.size
    px = np.empty(w * h * 4, dtype=np.float32)
    albedo.pixels.foreach_get(px)
    px = px.reshape(-1, 4)
    print('ALBEDO', w, h, float(px.mean()), float(px[:, 3].mean()))
    lum = px[:, 0] * 0.3 + px[:, 1] * 0.59 + px[:, 2] * 0.11
    k = np.clip(0.35 + 0.95 * lum, 0.0, 1.1)
    amber_lin = np.array([AMBER[0] ** 2.2, AMBER[1] ** 2.2, AMBER[2] ** 2.2], dtype=np.float32)
    # albedo pixels are sRGB-encoded floats in the image buffer; blend in the same space
    out = px.copy()
    out[:, 3] = 1.0
    for i in range(3):
        out[:, i] = np.clip(AMBER[i] * k, 0, 1)
    return (np.clip(out[:, :3], 0, 1).reshape(h, w, 3)[::-1] * 255 + 0.5).astype(np.uint8)  # image rows are bottom-up


def write_png(path, rgb):
    import struct
    import zlib
    h, w, _ = rgb.shape
    raw = b"".join(b"\x00" + rgb[y].tobytes() for y in range(h))

    def chunk(t, d):
        c = struct.pack(">I", len(d)) + t + d
        return c + struct.pack(">I", zlib.crc32(t + d) & 0xFFFFFFFF)

    with open(path, "wb") as fh:
        fh.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


def broken_crown(crown):
    """Shattered crown: every horn snapped off at a ragged line near its throat, a few loose shards below."""
    rnd = random.Random(521)
    bm = bmesh.new()
    bm.from_mesh(crown.data)
    hub = Vector((0.0, sum(v.co.y for v in bm.verts) / len(bm.verts), sum(v.co.z for v in bm.verts) / len(bm.verts)))
    bm.faces.ensure_lookup_table()
    phase = [rnd.uniform(0, 6.28) for _ in range(3)]
    keep_r = 0.40

    def limit(p):
        d = (p - hub).normalized()
        j = 0.5 * math.sin(7 * d.x + phase[0]) + 0.35 * math.sin(11 * d.z + phase[1]) + 0.25 * math.sin(13 * d.y + phase[2])
        return keep_r * (0.78 + 0.30 * j)

    kill, shards = [], []
    for f in bm.faces:
        c = f.calc_center_median()
        if (c - hub).length > limit(c):
            kill.append(f)
    # shards: group some of the removed faces by a coarse grid cell and keep a handful as loose chunks, dropped and tilted
    cells = {}
    for f in kill:
        c = f.calc_center_median()
        cells.setdefault((round(c.x / 0.45), round(c.y / 0.45), round(c.z / 0.45)), []).append(f)
    big = sorted(cells.values(), key=len, reverse=True)[:5]
    shard_geo = []
    for cell in big:
        faces = [[tuple(v.co) for v in f.verts] for f in cell[: min(len(cell), 70)]]
        shard_geo.append(faces)
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    bmesh.ops.delete(bm, geom=loose, context="VERTS")
    for k, faces in enumerate(shard_geo):
        pts = [Vector(p) for f in faces for p in f]
        cen = sum(pts, Vector()) / len(pts)
        drop = Vector((rnd.uniform(-0.25, 0.25), rnd.uniform(-0.1, 0.1), -rnd.uniform(0.35, 0.8)))
        rot = rnd.uniform(0, 1.0)
        for f in faces:
            vs = []
            for p in f:
                q = Vector(p) - cen
                q.rotate(__import__("mathutils").Euler((rot, rot * 0.7, rot * 1.3)))
                vs.append(bm.verts.new(q + cen + drop))
            try:
                bm.faces.new(vs)
            except ValueError:
                pass
    # carry UVs/material: new faces have none, so give them the first existing loop's material index
    me = bpy.data.meshes.new("horn_crown_broken")
    bm.to_mesh(me)
    bm.free()
    for m in crown.data.materials:
        me.materials.append(m)
    return me


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    src = split_lib.import_source(SRC)
    mat = src.data.materials[0]
    split_lib.to_game_space(src)
    parts = split_lib.split_by(src, parts_rules.classify, PARTS)
    bpy.data.objects.remove(src)
    for n, o in parts.items():
        print("split", n, tris(o))
        decimate(o, TARGET[n])
    bpy.context.view_layer.update()

    # ---- textures: 2K set
    os.makedirs(TEX, exist_ok=True)
    mat.name = "herald"
    a_node, n_node, o_node = find_image(mat, "albedo"), find_image(mat, "normal"), find_image(mat, "orm")
    albedo = shrink(a_node.image, "herald_albedo")
    normal = shrink(n_node.image, "herald_normal")
    orm = shrink(o_node.image, "herald_orm")
    for img, fn in ((albedo, "herald_albedo.png"), (normal, "herald_normal.png"), (orm, "herald_orm.png")):
        save_png(img, fn)
    fresh = bpy.data.images.load(os.path.join(TEX, "herald_albedo.png"))
    write_png(os.path.join(TEX, "herald_horn_albedo.png"), amber_copy(fresh))
    # reload from the saved 2K files so the exporter sees 2K (it re-read the 4K source otherwise)
    for node, fn, nm, cs in ((a_node, "herald_albedo.png", "herald_albedo", "sRGB"), (n_node, "herald_normal.png", "herald_normal", "Non-Color"),
                             (o_node, "herald_orm.png", "herald_orm", "Non-Color")):
        node.image.name = nm + "_old"
        im = bpy.data.images.load(os.path.join(TEX, fn))
        im.name = nm
        im.colorspace_settings.name = cs
        im.pack()
        node.image = im
    horn_albedo = bpy.data.images.load(os.path.join(TEX, "herald_horn_albedo.png"))
    horn_albedo.name = "herald_horn_albedo"
    horn_albedo.colorspace_settings.name = "sRGB"
    horn_albedo.pack()

    horn_mat = mat.copy()
    horn_mat.name = "herald_horn"
    find_image(horn_mat, "albedo").image = horn_albedo
    bsdf = next(n for n in horn_mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Emission Color"].default_value = (*[c ** 2.2 for c in AMBER], 1.0)
    bsdf.inputs["Emission Strength"].default_value = 0.35

    # ---- broken crown
    crown = parts["horn_crown"]
    me_b = broken_crown(crown)
    broken = bpy.data.objects.new("horn_crown_broken", me_b)
    bpy.context.scene.collection.objects.link(broken)
    parts["horn_crown_broken"] = broken

    crown.data.materials.clear()
    crown.data.materials.append(horn_mat)
    broken.data.materials.clear()
    broken.data.materials.append(horn_mat)
    for n in ("body", "stilt_l", "stilt_r"):
        parts[n].data.materials.clear()
        parts[n].data.materials.append(mat)

    # ---- pivots at the joints
    def zmax(o):
        return max(v.co.z for v in o.data.vertices)

    hip_z = 1.5
    pcs = [v.co for v in crown.data.vertices]
    hub = Vector((0.0, sum(p.y for p in pcs) / len(pcs), sum(p.z for p in pcs) / len(pcs)))
    stilt_pivot = {n: Vector((sum(v.co.x for v in parts[n].data.vertices) / len(parts[n].data.vertices), 0.0, hip_z))
                   for n in ("stilt_l", "stilt_r")}
    pivots = {"body": Vector((0.0, hub.y, hip_z)), "stilt_l": stilt_pivot["stilt_l"], "stilt_r": stilt_pivot["stilt_r"],
              "horn_crown": hub, "horn_crown_broken": hub}
    for n, o in parts.items():
        o.data.transform(__import__("mathutils").Matrix.Translation(-pivots[n]))
        o.location = pivots[n]
    bpy.context.view_layer.update()
    for n in ("horn_crown", "horn_crown_broken"):
        o = parts[n]
        o.parent = parts["body"]
        o.matrix_parent_inverse = __import__("mathutils").Matrix.Identity(4)
        o.location = pivots[n] - pivots["body"]
    bpy.context.view_layer.update()

    for o in parts.values():
        for p in o.data.polygons:
            p.use_smooth = True
        print("PART %-18s tris=%5d pivot(blender)=(%.2f, %.2f, %.2f)" % (o.name, tris(o), *pivots[o.name]))
    shown = [o for n, o in parts.items() if n != "horn_crown_broken"]
    total = sum(tris(o) for o in shown)
    pts = [o.matrix_world @ v.co for o in shown for v in o.data.vertices]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    print("TOTAL (shown) tris=%d size x=%.2f y=%.2f z=%.2f zmin=%.3f zmax=%.3f" % (total, hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], lo[2], hi[2]))

    broken.hide_viewport = True
    broken.hide_render = True
    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile(compress=True)
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_yup=True, export_apply=True,
                              export_attributes=False, use_visible=False)
    print("EXPORTED", GLB, os.path.getsize(GLB))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    sys.stdout.flush()
    raise
