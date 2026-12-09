"""Builds the Jackal Claw game mesh FROM the team artists' sculpt (#438).

Run with the sculpt open:  .swarm/blender.json { "file": "art-src/enemies/jackal_claw/team_sculpt/jackal_claw_team_sculpt.blend",
                                                 "script": "art-src/enemies/jackal_claw/build_claw_from_sculpt.py" }
Add `--nobake` argument (or .swarm/nobake file) for a fast geometry-only pass.

Recipe (details in kb/references/jackal-claw-model.md):
  1. Game pieces come from the artist's `retopo` collection (modifiers evaluated, subsurf at level 0, one-sided
     pieces mirrored) wherever a Plane.* piece exists. Where the artist has not retopo'd yet (legs, machine claws,
     hands, belt) the mid-poly `Collection` objects are split by side and decimated to the part budget.
  2. Pieces are transformed into game space (faces +Y, feet on the floor, ~1.76 m), split into the rigid parts
     body / head / mask / claw_l / claw_r / leg_l / leg_r with pivots at the joints, and each part is decimated to its budget.
  3. One 2K set: albedo painted per source piece (flat colour ids), tangent normal + AO baked from `hp` and the
     body sculpts onto the game mesh (selected-to-active), ORM from ids + AO.
  4. Exports jackal_claw.glb (same part names and pivots as the old procedural model).
Blender space: Z up, faces +Y (Godot -Z), `_l` on -X.
"""
import math
import os
import sys
import traceback

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(bpy.data.filepath), "..", "..", "..", ".."))
BLEND = os.path.join(ROOT, "art-src", "enemies", "jackal_claw", "jackal_claw.blend")
TEXDIR = os.path.join(ROOT, "art-src", "enemies", "jackal_claw", "textures")
GLB = os.path.join(ROOT, "game", "art", "enemies", "jackal_claw", "jackal_claw.glb")
NOBAKE = "--nobake" in sys.argv or os.path.exists(os.path.join(ROOT, ".swarm", "nobake"))
RES = 2048

SCALE = 0.85            # sculpt metres -> game metres (ears at ~1.76 m)
FORWARD_SHIFT = 0.17    # puts the mask centre inside MaskHitbox (0, 1.39, -0.47), tolerance 0.08
SCULPT_ZMIN = 0.02

PIVOTS = {  # game space (Blender axes), the same joints and heights as the old model
    "body": Vector((0.0, -0.02, 0.80)),
    "head": Vector((0.0, 0.20, 1.33)),
    "mask": Vector((0.0, 0.30, 1.34)),
    "claw_l": Vector((-0.50, -0.05, 1.38)),
    "claw_r": Vector((0.50, -0.05, 1.38)),
    "leg_l": Vector((-0.17, -0.03, 0.76)),
    "leg_r": Vector((0.17, -0.03, 0.76)),
}
PIVOT_SCALE = 0.962
PARENT = {"head": "body", "mask": "head", "claw_l": "body", "claw_r": "body"}
BUDGET = {"body": 6200, "head": 2900, "mask": 700, "claw_l": 1250, "claw_r": 1250, "leg_l": 1000, "leg_r": 1000}

COLORS = {
    "skin": "#c08560", "armor": "#ad2f5f", "armor_dark": "#612439", "leather": "#40262a",
    "teal": "#3f8582", "mane": "#b4622a", "bronze": "#8c6a45", "metal": "#2b2428",
    "ivory": "#cdbf9f", "mask": "#ffb21f", "ink": "#141012",
}
ROUGH = {"skin": 0.85, "armor": 0.6, "armor_dark": 0.7, "leather": 0.85, "teal": 0.6, "mane": 0.9,
         "bronze": 0.5, "metal": 0.55, "ivory": 0.6, "mask": 0.55, "ink": 0.9}
METAL = {"armor": 0.15, "armor_dark": 0.15, "teal": 0.15, "bronze": 0.2, "metal": 0.2}
IDS = list(COLORS)

# source object -> (part or "split", colour id). "split" = machine/leg pieces divided by side into _l/_r.
RETOPO = {  # the artist's own game mesh pieces
    "Plane": ("body", "armor"), "Plane.001": ("body", "armor"), "Plane.002": ("body", "armor"),
    "torso3_2.002": ("body", "armor_dark"), "Plane.004": ("body", "metal"), "Plane.005": ("body", "leather"),
    "Plane.006": ("body", "metal"), "Plane.014": ("body", "skin"), "Plane.015": ("body", "skin"),
    "Plane.007": ("head", "skin"), "Plane.009": ("head", "skin"), "Plane.010": ("head", "skin"),
    "Plane.011": ("head", "skin"), "Plane.012": ("head", "leather"),
    "Plane.008": ("mask", "mask"),
}
MIRROR_X = {"Plane.012", "Plane.015"}  # one-sided in the artist's file
MID = {  # mid-poly pieces where the artist has not retopo'd yet
    "torso4": ("body", "armor_dark"), "torso3.001": ("body", "leather"),
    "PM3D_Sphere3D1_2.002": ("hands", "skin"),
    "PM3D_Sphereinder3D1_4": ("legs", "armor_dark"), "PM3D_Sphereinder3D1_3": ("legs", "armor"),
    "PM3D_Sphereinder3D1_5": ("legs", "armor_dark"), "PM3D_Sphereinder3D1_6": ("legs", "armor_dark"),
    "PM3D_Sphereinder3D1_2": ("legs", "leather"), "PM3D_Cylinder3D1_1": ("legs", "leather"),
    "Cube1": ("legs", "metal"), "Cube_0011": ("legs", "metal"), "Cube_0021": ("legs", "bronze"),
    "Plane1": ("legs", "metal"), "Plane_0011": ("legs", "metal"),
    "Cylinder_0131": ("claws", "armor"), "Plane_0022.001": ("claws", "teal"),
    "PM3D_Sphere3D1_6": ("claws", "teal"), "PM3D_Sphere3D1_7": ("claws", "teal"),
    "Cylinder_0121": ("claws", "armor_dark"), "Cylinder_0101": ("claws", "armor"),
    "Cylinder_0071": ("claws", "bronze"), "Cylinder_0111": ("claws", "metal"),
    "Cube_0111": ("claws", "metal"), "Cube_0061": ("claws", "metal"), "Cube_0091": ("claws", "metal"),
    "Cube_0101": ("claws", "metal"), "PM3D_Cube3D1": ("claws", "bronze"), "PM3D_Cylinder3D1": ("claws", "bronze"),
    "PM3D_Cylinder3D1_2": ("claws", "metal"), "Cylinder_0081.001": ("claws", "bronze"),
}
HAND_Z_MAX = 1.03   # sculpt Z: the mid-poly arm is only used below the artist's retopo arm (Plane.015 starts ~0.96)
RETOPO_SKIP_SUBSURF = True


def lin(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return (c[0], c[1], c[2], 1.0)


def to_game(p):
    """sculpt space (faces -Y) -> game space (faces +Y), feet on the floor."""
    q = Vector((-p.x, -p.y, p.z - SCULPT_ZMIN)) * SCALE
    return q + Vector((0.0, FORWARD_SHIFT, 0.0))


def evaluated_pieces(obj, dg, cid, mirror=False, max_z=None):
    """world-space (verts, faces, colour ids) of an object with its modifiers (subsurf at level 0)."""
    if RETOPO_SKIP_SUBSURF:
        for m in obj.modifiers:
            if m.type == "SUBSURF":
                m.levels = 0
                m.render_levels = 0
    dg.update()
    ev = obj.evaluated_get(dg)
    me = bpy.data.meshes.new_from_object(ev, depsgraph=dg)
    verts = [ev.matrix_world @ v.co for v in me.vertices]
    faces = [tuple(p.vertices) for p in me.polygons]
    bpy.data.meshes.remove(me)
    if max_z is not None:
        keep = [f for f in faces if sum(verts[i].z for i in f) / len(f) < max_z]
        faces = keep
    if mirror:
        n = len(verts)
        verts = verts + [Vector((-v.x, v.y, v.z)) for v in verts]
        faces = faces + [tuple(i + n for i in reversed(f)) for f in faces]
    return compact(verts, faces, cid)


def compact(verts, faces, cid):
    used = sorted({i for f in faces for i in f})
    remap = {o: n for n, o in enumerate(used)}
    return [verts[i] for i in used], [tuple(remap[i] for i in f) for f in faces], [cid] * len(faces)


def tri_count(faces):
    return sum(len(f) - 2 for f in faces)


def loose_parts(verts, faces, cids):
    parent = list(range(len(verts)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a
    for f in faces:
        r = find(f[0])
        for i in f[1:]:
            parent[find(i)] = r
    groups = {}
    for fi, f in enumerate(faces):
        groups.setdefault(find(f[0]), []).append(fi)
    out = []
    for fl in groups.values():
        out.append(compact(verts, [faces[i] for i in fl], cids[fl[0]]))
    return out


def decimate(verts, faces, cids, ratio):
    """collapse-decimate a mesh piece; returns lists again. ratio>=1 keeps it."""
    if ratio >= 0.995 or len(faces) < 12:
        return verts, faces, cids
    me = bpy.data.meshes.new("tmp_dec")
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    ob = bpy.data.objects.new("tmp_dec", me)
    bpy.context.collection.objects.link(ob)
    mod = ob.modifiers.new("d", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = max(0.01, ratio)
    mod.use_collapse_triangulate = False
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    m2 = bpy.data.meshes.new_from_object(ev, depsgraph=dg)
    v2 = [v.co.copy() for v in m2.vertices]
    f2 = [tuple(p.vertices) for p in m2.polygons]
    bpy.data.meshes.remove(m2)
    bpy.data.objects.remove(ob)
    bpy.data.meshes.remove(me)
    cid = cids[0] if cids else 0
    return v2, f2, [cid] * len(f2)


class Piece:
    def __init__(self, verts, faces, cids, kind, name):
        self.verts, self.faces, self.cids, self.kind, self.name = verts, faces, cids, kind, name

    @property
    def tris(self):
        return tri_count(self.faces)


def collect_pieces():
    for lc in bpy.context.view_layer.layer_collection.children:
        lc.exclude = False
    bpy.context.view_layer.update()
    dg = bpy.context.evaluated_depsgraph_get()
    parts = {k: [] for k in PIVOTS}
    mid_pool = {"legs": [], "claws": [], "hands": []}
    ret = bpy.data.collections["retopo"].objects
    col = bpy.data.collections["Collection"].objects
    for name, (part, cid) in RETOPO.items():
        obj = ret[name]
        v, f, c = evaluated_pieces(obj, dg, IDS.index(cid), mirror=name in MIRROR_X)
        parts[part].append(Piece([to_game(x) for x in v], f, c, "retopo", name))
    for name, (grp, cid) in MID.items():
        obj = col[name]
        v, f, c = evaluated_pieces(obj, dg, IDS.index(cid), max_z=HAND_Z_MAX if grp == "hands" else None)
        v = [to_game(x) for x in v]
        # flipped axes (x and y mirrored) keep winding
        for lv, lf, lc in loose_parts(v, f, c):
            if len(lf) < 4:
                continue
            xs = [p.x for p in lv]
            lo, hi = min(xs), max(xs)
            if grp == "claws" or grp == "legs" or grp == "hands":
                if lo < -0.02 and hi > 0.02:
                    target = "body"
                else:
                    side = "l" if (lo + hi) < 0 else "r"
                    target = {"claws": "claw_", "legs": "leg_", "hands": "body"}[grp]
                    target = target + side if target.endswith("_") else target
            else:
                target = grp
            parts[target].append(Piece(lv, lf, lc, "mid", name))
    return parts


def budget_part(name, pieces):
    total = sum(p.tris for p in pieces)
    budget = BUDGET[name]
    ret_t = sum(p.tris for p in pieces if p.kind == "retopo")
    mid_t = total - ret_t
    print("PART-SRC %-7s retopo=%5d mid=%6d budget=%d" % (name, ret_t, mid_t, budget))
    if total <= budget:
        return pieces
    if ret_t and mid_t:
        mid_b = min(mid_t, 0.35 * budget)
        ret_b = budget - mid_b
    elif ret_t:
        mid_b, ret_b = 0, budget
    else:
        mid_b, ret_b = budget, 0
    r_ret = min(1.0, ret_b / ret_t) if ret_t else 1.0
    r_mid = min(1.0, mid_b / mid_t) if mid_t else 1.0
    out = []
    for p in pieces:
        r = r_ret if p.kind == "retopo" else r_mid
        v, f, c = decimate(p.verts, p.faces, p.cids, r)
        out.append(Piece(v, f, c, p.kind, p.name))
    return out


def paint_materials():
    mats = []
    for n in IDS:
        m = bpy.data.materials.new("id_" + n)
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        em = nt.nodes.new("ShaderNodeEmission")
        em.inputs[0].default_value = lin(COLORS[n])
        nt.links.new(em.outputs[0], out.inputs[0])
        mats.append(m)
    return mats


def make_object(name, pieces, mats):
    pivot = PIVOTS[name] * PIVOT_SCALE
    verts, faces, cids = [], [], []
    for p in pieces:
        base = len(verts)
        verts += [v - pivot for v in p.verts]
        faces += [tuple(i + base for i in f) for f in p.faces]
        cids += p.cids
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in verts], [], faces)
    me.update()
    for m in mats:
        me.materials.append(m)
    me.polygons.foreach_set("material_index", cids)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    for poly in me.polygons:
        poly.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(55))
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.location = pivot
    return ob


def select_all(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def unwrap(objs):
    select_all(objs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(89), island_margin=0.0, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(margin=0.004, margin_method="FRACTION", rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")


def image(name, colorspace):
    img = bpy.data.images.new(name, RES, RES, alpha=False)
    img.colorspace_settings.name = colorspace
    return img


def set_target(mats, img):
    for m in mats:
        nt = m.node_tree
        node = nt.nodes.get("bake_target") or nt.nodes.new("ShaderNodeTexImage")
        node.name = "bake_target"
        node.image = img
        nt.nodes.active = node


def save(img, path):
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()


def bake_sources():
    """hp + body sculpts: the high-poly surfaces the game mesh is baked from."""
    names = set()
    for o in bpy.data.collections["hp"].objects:
        if o.type == "MESH":
            names.add(o.name)
    for o in bpy.data.collections["retopo"].objects:
        if o.type == "MESH" and not o.name.startswith("Plane.") and not o.modifiers and len(o.data.polygons) > 5000:
            names.add(o.name)
    names.add("PM3D_Sphere3D1_2.003")  # arm sculpt, lives in the scene collection
    return [bpy.data.objects[n] for n in sorted(names) if n in bpy.data.objects]


def set_gpu(scene):
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for backend in ("OPTIX", "CUDA"):
        try:
            prefs.compute_device_type = backend
            prefs.get_devices()
            for dev in prefs.devices:
                dev.use = dev.type != "CPU"
            scene.cycles.device = "GPU"
            return
        except Exception as exc:
            print("gpu", backend, exc)


def texture_set(objs, mats, srcs):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    set_gpu(scene)
    os.makedirs(TEXDIR, exist_ok=True)
    # temporary joined copy of the game mesh = one bake target
    copies = []
    for o in objs:
        c = o.copy()
        c.data = o.data.copy()
        c.matrix_world = o.matrix_world.copy()
        bpy.context.scene.collection.objects.link(c)
        copies.append(c)
    select_all(copies)
    bpy.ops.object.join()
    target = bpy.context.view_layer.objects.active
    bpy.context.view_layer.update()

    def bake(img, kind, **kw):
        set_target(mats, img)
        scene.render.bake.use_selected_to_active = False
        select_all([target])
        bpy.ops.object.bake(type=kind, margin=8, use_clear=True, **kw)
        print("baked", img.name)

    albedo = image("jackal_claw_albedo", "sRGB")
    scene.cycles.samples = 16
    bake(albedo, "EMIT")
    save(albedo, os.path.join(TEXDIR, "jackal_claw_albedo.png"))

    # high -> low (selected to active): tangent normals and AO from hp + body sculpts
    normal = image("jackal_claw_normal", "Non-Color")
    occl = image("jackal_claw_ao_tmp", "Non-Color")
    saved_mats = []
    for m in mats:  # plain diffuse surfaces so the bake sees a normal
        nt = m.node_tree
        saved_mats.append(m)
    for s in srcs:
        s.hide_render = False
        s.hide_set(False)
        s.select_set(True)
    for kind, img, samples in (("NORMAL", normal, 8), ("AO", occl, 24)):
        set_target(mats, img)
        scene.cycles.samples = samples
        scene.render.bake.use_selected_to_active = True
        scene.render.bake.cage_extrusion = 0.03
        scene.render.bake.max_ray_distance = 0.08
        bpy.ops.object.select_all(action="DESELECT")
        for s in srcs:
            s.select_set(True)
        target.select_set(True)
        bpy.context.view_layer.objects.active = target
        bpy.ops.object.bake(type=kind, margin=8, use_clear=True)
        print("baked", img.name)
    scene.render.bake.use_selected_to_active = False
    save(normal, os.path.join(TEXDIR, "jackal_claw_normal.png"))

    # ids -> roughness / metallic through emission; AO into the red channel
    for name, m in zip(IDS, mats):
        emit = next(n for n in m.node_tree.nodes if n.type == "EMISSION")
        emit.inputs[0].default_value = (0.0, ROUGH[name], METAL.get(name, 0.0), 1.0)
    orm = image("jackal_claw_orm", "Non-Color")
    scene.cycles.samples = 1
    bake(orm, "EMIT")
    a, o = np.empty(RES * RES * 4, np.float32), np.empty(RES * RES * 4, np.float32)
    occl.pixels.foreach_get(a)
    orm.pixels.foreach_get(o)
    o[0::4] = 0.55 + 0.45 * a[0::4]
    orm.pixels.foreach_set(o)
    save(orm, os.path.join(TEXDIR, "jackal_claw_orm.png"))
    bpy.data.objects.remove(target)
    bpy.data.images.remove(occl)
    return albedo, normal, orm


def game_material(name, albedo, normal, orm, glow):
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
    o = tex(orm)
    nt.links.new(o.outputs[0], sep.inputs[0])
    nt.links.new(sep.outputs[1], bsdf.inputs["Roughness"])
    nt.links.new(sep.outputs[2], bsdf.inputs["Metallic"])
    group = bpy.data.node_groups.get("glTF Material Output")
    if group is None:
        group = bpy.data.node_groups.new("glTF Material Output", "ShaderNodeTree")
        group.interface.new_socket("Occlusion", in_out="INPUT", socket_type="NodeSocketFloat")
    g = nt.nodes.new("ShaderNodeGroup")
    g.node_tree = group
    nt.links.new(sep.outputs[0], g.inputs["Occlusion"])
    if glow:
        bsdf.inputs["Emission Color"].default_value = lin("#ffb21f")
        bsdf.inputs["Emission Strength"].default_value = 0.35
    return m


def main():
    parts = collect_pieces()
    srcs = bake_sources()  # keep references before the scene is cleaned
    keep_names = [s.name for s in srcs]
    final = {}
    for name in PIVOTS:
        final[name] = budget_part(name, parts[name])
    # report
    for name, pcs in final.items():
        print("PART %-7s tris=%5d pieces=%s" % (name, sum(p.tris for p in pcs), sorted({p.name for p in pcs})))
    mats = paint_materials()
    # the sculpt scene stays (bake sources), but its objects are hidden from the render except sources
    for o in bpy.data.objects:
        if o.name not in keep_names:
            o.hide_render = True
            o.hide_viewport = True
    objs = [make_object(n, final[n], mats) for n in PIVOTS]
    by_name = {o.name: o for o in objs}
    bpy.context.view_layer.update()
    for child, parent in PARENT.items():
        c, p = by_name[child], by_name[parent]
        c.parent = p
        c.matrix_parent_inverse = Matrix.Identity(4)
        c.location = (PIVOTS[child] - PIVOTS[parent]) * PIVOT_SCALE
    bpy.context.view_layer.update()

    total = 0
    for o in objs:
        o.data.calc_loop_triangles()
        total += len(o.data.loop_triangles)
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    print("TOTAL tris=%d size x=%.2f y=%.2f z=%.2f zmin=%.3f zmax=%.3f" % (total, hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], lo[2], hi[2]))
    mask = by_name["mask"]
    mc = sum((mask.matrix_world @ v.co for v in mask.data.vertices), Vector()) / len(mask.data.vertices)
    print("MASK centre blender=(%.2f, %.2f, %.2f) godot=(%.2f, %.2f, %.2f)" % (mc.x, mc.y, mc.z, mc.x, mc.z, -mc.y))

    if NOBAKE:
        for name, m in zip(IDS, mats):
            m.node_tree.nodes.clear()
            out = m.node_tree.nodes.new("ShaderNodeOutputMaterial")
            bsdf = m.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
            bsdf.inputs["Base Color"].default_value = lin(COLORS[name])
            m.node_tree.links.new(bsdf.outputs[0], out.inputs[0])
    else:
        unwrap(objs)
        albedo, normal, orm = texture_set(objs, mats, srcs)
        body_mat = game_material("jackal_claw", albedo, normal, orm, False)
        mask_mat = game_material("jackal_mask", albedo, normal, orm, True)
        for o in objs:
            glow = [o.name == "mask" and f.material_index == IDS.index("mask") for f in o.data.polygons]
            o.data.materials.clear()
            o.data.materials.append(body_mat)
            if any(glow):
                o.data.materials.append(mask_mat)
            o.data.polygons.foreach_set("material_index", [int(g) for g in glow])
        for m in mats:
            bpy.data.materials.remove(m)
        for img in (albedo, normal, orm):
            img.pack()

    # export only the game objects
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_yup=True, export_apply=True,
                              export_attributes=False, use_selection=True)
    print("EXPORTED", GLB, os.path.getsize(GLB))
    if not NOBAKE:
        # the shipped .blend holds only the game mesh + textures (the sculpt stays in team_sculpt/)
        for o in list(bpy.data.objects):
            if o.name not in by_name:
                bpy.data.objects.remove(o)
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
