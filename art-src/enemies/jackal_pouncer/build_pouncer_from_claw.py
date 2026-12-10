"""Builds the Jackal Pouncer FROM the team Claw game mesh (#484, depends on #438).

Run with the Claw open:
  .swarm/blender.json { "file": "art-src/enemies/jackal_claw/jackal_claw.blend",
                        "script": "art-src/enemies/jackal_pouncer/build_pouncer_from_claw.py" }
It writes art-src/enemies/jackal_pouncer/jackal_pouncer.blend, textures/ and game/art/enemies/jackal_pouncer/jackal_pouncer.glb.
What changes from the Claw (README says the same):
  * body, head, legs: the Claw's meshes, slimmed (x scale), decimated; the amber mask is merged into `head` (violet armour).
  * claw_l / claw_r (the big machine claws) become `arm_l` / `arm_r`: the same mesh, scaled down to short forearm claws.
  * no mane (the team sculpt has none).
  * new, modelled here: two tall upright back pressure bottles `bottle_l` / `bottle_r` (the weakpoints, the only amber).
  * textures: the Claw's baked set is reused (same UVs); the albedo is recoloured indigo-violet, normal and ORM are copied.
    New parts use flat materials (`jackal_bottle` amber, `jackal_pouncer_trim` dark metal), so nothing new is baked.
Blender space: Z up, faces +Y (Godot -Z), `_l` on -X. Same part names and pivots as the old Pouncer export.
"""
import math
import os
import sys
import traceback

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(bpy.data.filepath), "..", "..", ".."))
CLAW_TEX = os.path.join(ROOT, "art-src", "enemies", "jackal_claw", "textures")
TEXDIR = os.path.join(ROOT, "art-src", "enemies", "jackal_pouncer", "textures")
BLEND = os.path.join(ROOT, "art-src", "enemies", "jackal_pouncer", "jackal_pouncer.blend")
GLB = os.path.join(ROOT, "game", "art", "enemies", "jackal_pouncer", "jackal_pouncer.glb")

S = 0.962  # the pivots below are in the old builder's units; game metres = * S
PIVOTS = {
    "body": Vector((0.0, -0.02, 0.80)),
    "head": Vector((0.0, 0.20, 1.33)),
    "arm_l": Vector((-0.36, -0.04, 1.36)),
    "arm_r": Vector((0.36, -0.04, 1.36)),
    "leg_l": Vector((-0.17 * 0.82, -0.03, 0.76)),
    "leg_r": Vector((0.17 * 0.82, -0.03, 0.76)),
    "bottle_l": Vector((-0.125, -0.175, 1.00)),
    "bottle_r": Vector((0.125, -0.175, 1.00)),
}
PARENT = {"head": "body", "arm_l": "body", "arm_r": "body", "bottle_l": "body", "bottle_r": "body"}
SRC = {"body": "body", "head": "head", "arm_l": "claw_l", "arm_r": "claw_r", "leg_l": "leg_l", "leg_r": "leg_r"}
KX = {"body": 0.85, "head": 0.92, "leg_l": 0.85, "leg_r": 0.85}   # slimmer than the Claw (x scale about the centre line)
ARM_SCALE = 0.58           # machine claw -> short forearm claw
ARM_DROP = 0.0
RATIO = {"body": 0.70, "head": 0.85, "arm_l": 0.45, "arm_r": 0.45, "leg_l": 0.72, "leg_r": 0.72}

# Claw palette -> Pouncer palette (sRGB); everything else (skin, bronze, ivory, ink) stays
RECOLOR = {
    "#ad2f5f": "#5b45a8", "#612439": "#35296b", "#40262a": "#241d45", "#3f8582": "#a89fdc",
    "#b4622a": "#35296b", "#2b2428": "#2b2833", "#ffb21f": "#6f58bb",
}
AMBER = "#ffb21f"
TRIM = "#2b2833"


def lin(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return (c[0], c[1], c[2], 1.0)


def rgb(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32)


def load_px(path):
    """8-bit file values as floats 0..1 (loaded as Non-Color so no sRGB conversion)."""
    im = bpy.data.images.load(path)
    im.colorspace_settings.name = "Non-Color"
    size = tuple(im.size)
    px = np.empty(size[0] * size[1] * 4, np.float32)
    im.pixels.foreach_get(px)
    bpy.data.images.remove(im)
    return px.reshape(-1, 4), size


def save_px(px, size, path):
    im = bpy.data.images.new("tmp_" + os.path.basename(path), size[0], size[1], alpha=False)
    im.colorspace_settings.name = "Non-Color"
    im.pixels.foreach_set(px.reshape(-1))
    im.filepath_raw = path
    im.file_format = "PNG"
    im.save()
    bpy.data.images.remove(im)


def recolor_textures():
    os.makedirs(TEXDIR, exist_ok=True)
    px, size = load_px(os.path.join(CLAW_TEX, "jackal_claw_albedo.png"))
    flat = px[:, :3] * 255.0
    keys = list(RECOLOR)
    pal = np.stack([rgb(k) for k in keys])
    d = np.linalg.norm(flat[:, None, :] - pal[None, :, :], axis=2)
    nearest = d.argmin(1)
    close = d.min(1) < 46.0
    out = flat.copy()
    for i, k in enumerate(keys):
        sel = close & (nearest == i)
        src, dst = pal[i], rgb(RECOLOR[k])
        out[sel] = np.clip(flat[sel] * (dst / np.maximum(src, 1.0)), 0, 255)
        print("recolour", k, "->", RECOLOR[k], int(sel.sum()), "px")
    res = px.copy()
    res[:, :3] = out / 255.0
    save_px(res, size, os.path.join(TEXDIR, "jackal_pouncer_albedo.png"))
    for kind in ("normal", "orm"):
        px, size = load_px(os.path.join(CLAW_TEX, "jackal_claw_%s.png" % kind))
        save_px(px, size, os.path.join(TEXDIR, "jackal_pouncer_%s.png" % kind))


def world_copy(src):
    """a detached copy of a Claw part with its parent transform baked into the mesh."""
    me = src.data.copy()
    me.transform(src.matrix_world)
    me.update()
    return me


def to_pivot(me, pivot):
    me.transform(Matrix.Translation(-pivot))
    me.update()


def slim_x(me, k, cx=0.0):
    for v in me.vertices:
        v.co.x = cx + (v.co.x - cx) * k
    me.update()


def scale_about(me, origin, s):
    for v in me.vertices:
        v.co = origin + (v.co - origin) * s
    me.update()


def decimate_mesh(ob, ratio):
    bpy.context.view_layer.objects.active = ob
    mod = ob.modifiers.new("dec", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = ratio
    mod.use_collapse_triangulate = False
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier="dec")


def ring_loft(bm, rings, mat_idx):
    """close a stack of equal-size rings into a capped solid; returns the faces."""
    n = len(rings[0])
    vs = [[bm.verts.new(p) for p in ring] for ring in rings]
    faces = []
    for a, b in zip(vs, vs[1:]):
        for i in range(n):
            j = (i + 1) % n
            faces.append(bm.faces.new((a[i], a[j], b[j], b[i])))
    faces.append(bm.faces.new(list(reversed(vs[0]))))
    faces.append(bm.faces.new(vs[-1]))
    for f in faces:
        f.material_index = mat_idx
    return faces


def circle(c, r, n=16, rx=None, ry=None):
    return [c + Vector((math.cos(2 * math.pi * i / n) * (rx or r), math.sin(2 * math.pi * i / n) * (ry or r), 0)) for i in range(n)]


def build_bottle(side):
    """Tall upright pressure bottle in its own local space (origin = pivot at the base): amber tank with a domed
    top, two dark straps, valve stem + wheel and a rail back to the spine. Slots: 0 tank (amber), 1 trim."""
    bm = bmesh.new()
    prof = [(0.000, 0.038), (0.012, 0.062), (0.040, 0.076), (0.12, 0.081), (0.45, 0.083), (0.74, 0.081),
            (0.85, 0.074), (0.915, 0.056), (0.955, 0.034), (0.975, 0.016)]
    ring_loft(bm, [circle(Vector((0, 0, z)), r, 16) for z, r in prof], 0)
    for z in (0.10, 0.66):  # straps
        ring_loft(bm, [circle(Vector((0, 0, z - 0.026)), 0.090, 14), circle(Vector((0, 0, z + 0.026)), 0.090, 14)], 1)
    ring_loft(bm, [circle(Vector((0, 0, 0.965)), 0.020, 8), circle(Vector((0, 0, 1.030)), 0.020, 8)], 1)  # valve stem
    ring_loft(bm, [circle(Vector((0, 0, 1.000)), 0.040, 10), circle(Vector((0, 0, 1.020)), 0.040, 10)], 1)  # valve wheel
    ring_loft(bm, [circle(Vector((0, 0, -0.03)), 0.058, 12), circle(Vector((0, 0, 0.06)), 0.062, 12)], 1)  # mount block
    # regulator rail from the spine (x = 0 in body space) to the bottle: horizontal tube, bottle-local
    rail = []
    for i in range(8):
        a = 2 * math.pi * i / 8
        rail.append((math.cos(a) * 0.016, math.sin(a) * 0.016))
    x_end = -side * PIVOTS["bottle_l"].x * -1.0  # distance back to the centre line
    ring_rail = lambda x: [Vector((x, 0.0, 0.0)) + Vector((0, u, 0.0 + w)) for u, w in rail]
    ring_loft(bm, [ring_rail(0.0), ring_rail(-side * abs(PIVOTS["bottle_l"].x) * S)], 1)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("bottle_" + ("l" if side < 0 else "r"))
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(50))
    return me


def flat_material(name, color, glow=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = lin(color)
    b.inputs["Roughness"].default_value = 0.5
    b.inputs["Metallic"].default_value = 0.0 if glow else 0.2
    if glow:
        b.inputs["Emission Color"].default_value = lin(AMBER)
        b.inputs["Emission Strength"].default_value = 0.35
    return m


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


def main():
    recolor_textures()
    claw = {o.name: o for o in bpy.data.objects}
    # 1. world-space copies of the Claw parts; mask merges into the head
    meshes = {}
    for new, old in SRC.items():
        meshes[new] = world_copy(claw[old])
    mask = world_copy(claw["mask"])
    bm = bmesh.new()
    bm.from_mesh(meshes["head"])
    bm.from_mesh(mask)
    bm.to_mesh(meshes["head"])
    bm.free()
    bpy.data.meshes.remove(mask)

    # 2. slim, shrink the machine claws into forearm claws, move them under the shoulders
    for n in ("body", "head", "leg_l", "leg_r"):
        slim_x(meshes[n], KX[n])
    for n, side in (("arm_l", -1), ("arm_r", 1)):
        me = meshes[n]
        old_piv = claw[SRC[n]].matrix_world.translation.copy()
        scale_about(me, old_piv, ARM_SCALE)
        me.transform(Matrix.Translation(PIVOTS[n] * S - old_piv + Vector((0, 0, ARM_DROP))))
    # 3. objects with pivots at the joints
    for m in list(bpy.data.objects):
        bpy.data.objects.remove(m)
    for m in list(bpy.data.meshes):
        if m not in meshes.values():
            bpy.data.meshes.remove(m)
    tmpl = None
    base_mat = None
    objs = {}
    for n, me in meshes.items():
        me.name = n
        to_pivot(me, PIVOTS[n] * S)
        ob = bpy.data.objects.new(n, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.location = PIVOTS[n] * S
        for p in me.polygons:
            p.use_smooth = True
        objs[n] = ob
    # 4. decimate to the budget (UVs ride along)
    for n, ob in objs.items():
        decimate_mesh(ob, RATIO[n])
        ob.data.set_sharp_from_angle(angle=math.radians(55))
    # 5. bottles
    for n, side in (("bottle_l", -1), ("bottle_r", 1)):
        me = build_bottle(side)
        me.name = n
        ob = bpy.data.objects.new(n, me)
        bpy.context.scene.collection.objects.link(ob)
        ob.location = PIVOTS[n] * S
        objs[n] = ob
    # 6. parents
    bpy.context.view_layer.update()
    for child, parent in PARENT.items():
        c, p = objs[child], objs[parent]
        c.parent = p
        c.matrix_parent_inverse = Matrix.Identity(4)
        c.location = (PIVOTS[child] - PIVOTS[parent]) * S
    bpy.context.view_layer.update()
    # 7. materials
    imgs = {}
    for kind in ("albedo", "normal", "orm"):
        for i in list(bpy.data.images):
            if i.name == "jackal_claw_" + kind:
                bpy.data.images.remove(i)
        im = bpy.data.images.load(os.path.join(TEXDIR, "jackal_pouncer_%s.png" % kind))
        im.name = "jackal_pouncer_" + kind
        im.colorspace_settings.name = "sRGB" if kind == "albedo" else "Non-Color"
        im.pack()
        imgs[kind] = im
    body_mat = game_material("jackal_pouncer", imgs["albedo"], imgs["normal"], imgs["orm"])
    amber_mat = flat_material("jackal_bottle", AMBER, glow=True)
    trim_mat = flat_material("jackal_pouncer_trim", TRIM)
    for n, ob in objs.items():
        ob.data.materials.clear()
        if n.startswith("bottle_"):
            ob.data.materials.append(amber_mat)
            ob.data.materials.append(trim_mat)
        else:
            ob.data.materials.append(body_mat)
            ob.data.polygons.foreach_set("material_index", [0] * len(ob.data.polygons))
    for m in list(bpy.data.materials):
        if m.users == 0:
            bpy.data.materials.remove(m)

    # 8. report
    total = 0
    for n, ob in objs.items():
        ob.data.calc_loop_triangles()
        t = len(ob.data.loop_triangles)
        total += t
        amber = sum(1 for f in ob.data.polygons if f.material_index == 0 and n.startswith("bottle_"))
        assert (amber > 0) == n.startswith("bottle_"), n
        print("PART %-9s tris=%5d pivot(godot)=(%.2f, %.2f, %.2f)" % (n, t, ob.location.x, ob.location.z, -ob.location.y))
    pts = [o.matrix_world @ v.co for o in objs.values() for v in o.data.vertices]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    print("TOTAL tris=%d size x=%.2f y=%.2f z=%.2f zmin=%.3f zmax=%.3f" % (total, hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], lo[2], hi[2]))

    bpy.ops.object.select_all(action="DESELECT")
    for o in objs.values():
        o.select_set(True)
    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_yup=True, export_apply=True,
                              export_attributes=False, use_selection=True)
    print("EXPORTED", GLB, os.path.getsize(GLB))
    bpy.ops.outliner.orphans_purge(do_recursive=True)
    bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile(compress=True)
    print("SAVED", BLEND)


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    sys.stdout.flush()
    raise
