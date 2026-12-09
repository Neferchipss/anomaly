"""Builds the Scrap Kite from NEFER's approved Higgsfield model (#522): cut into ten rigid parts, decimated,
re-UVed, baked to a 2K set, exported as game/art/enemies/scrap_kite/scrap_kite.glb.

Run from the repo root with `node scripts/agent-tools.mjs blender` (.swarm/blender.json points at this script),
or `blender -b --factory-startup --python <this file>`. Needs the source mesh in `.swarm/src/higgsfield-scrap-kite.glb`
(not committed; download link in kb/references/scrap-kite.md). `-- --nobake` (or .swarm/nobake) = geometry only.

Blender space: Z up, the Kite faces +Y (Godot -Z), wings spread along X (`*_l_*` on -X). Origin = body centre.
Ten rigid parts, pivots at the joints (see kite_segments.py); no skeleton. Only the glass of `lift_core` glows
(material `kite_core`); the rest of the model, including the other parts of the core cluster, is material `scrap_kite`.
Also exports `scrap_kite_core_broken.glb`: the lift core after the weakpoint breaks (dark, cracked, one canister gone).
"""
import math
import os
import random
import sys
import time
import traceback

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import kite_segments as ks  # noqa: E402

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
SRC_GLB = os.path.join(ROOT, ".swarm", "src", ks.SOURCE_GLB)
BLEND = os.path.join(HERE, "scrap_kite.blend")
TEXDIR = os.path.join(HERE, "textures")
GLB = os.path.join(ROOT, "game", "art", "enemies", "scrap_kite", "scrap_kite.glb")
GLB_BROKEN = os.path.join(ROOT, "game", "art", "enemies", "scrap_kite", "scrap_kite_core_broken.glb")
NOBAKE = "--nobake" in sys.argv or os.path.exists(os.path.join(ROOT, ".swarm", "nobake"))
RES = 2048
HARPOON_TIP_Z = 0.86  # ScrapKiteVisual.HARPOON_TIP_Z: the harpoon's origin sits this far behind its tip

# Triangle targets per part (sum about 12.5k, budget 8k-15k). Wings are two thin sheets, so they need many.
TARGET_TRIS = {"body": 1600, "head": 1300, "wing_l_inner": 1250, "wing_l_outer": 1750, "wing_r_inner": 1250,
               "wing_r_outer": 1750, "tail": 650, "harpoon_winch": 800, "harpoon": 900, "lift_core": 2300}


def log(*a):
    print(*a)
    sys.stdout.flush()


def tri_count(me):
    me.calc_loop_triangles()
    return len(me.loop_triangles)


def decimate_part(ob, target):
    cur = tri_count(ob.data)
    mod = ob.modifiers.new("dec", "DECIMATE")
    mod.decimate_type = "COLLAPSE"
    mod.ratio = min(1.0, target / max(cur, 1))
    mod.use_collapse_triangulate = True
    dg = bpy.context.evaluated_depsgraph_get()
    new = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
    ob.modifiers.remove(mod)
    old = ob.data
    ob.data = new
    bpy.data.meshes.remove(old)
    new.name = ob.name
    return cur


def clean_part(ob):
    """Drops specks, welds, smooth shading with sharp edges past 50 degrees, fresh UV layer."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_area() < 1e-9], context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    drop = []  # floating specks (the source has hundreds): under 24 faces and no bigger than 6 cm
    seen = set()
    for f0 in bm.faces:
        if f0.index in seen:
            continue
        comp, stack = [], [f0]
        seen.add(f0.index)
        while stack:
            g = stack.pop()
            comp.append(g)
            for e in g.edges:
                for h in e.link_faces:
                    if h.index not in seen:
                        seen.add(h.index)
                        stack.append(h)
        if len(comp) < 24:
            vs = [v.co for g in comp for v in g.verts]
            size = max(max(v[i] for v in vs) - min(v[i] for v in vs) for i in range(3))
            if size < 0.06:
                drop.extend(comp)
    bmesh.ops.delete(bm, geom=drop, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    for f in bm.faces:
        f.smooth = True
    for e in bm.edges:
        if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > math.radians(50):
            e.smooth = False
    bm.to_mesh(ob.data)
    bm.free()
    me = ob.data
    while me.uv_layers:
        me.uv_layers.remove(me.uv_layers[0])
    me.uv_layers.new(name="UVMap")


def shift_mesh(ob, delta):
    ob.data.transform(Matrix.Translation(delta))


def unwrap(objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.context.scene.tool_settings.use_uv_select_sync = True
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(89), island_margin=0.0015, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, margin=0.0035)
    bpy.ops.object.mode_set(mode="OBJECT")


def new_image(name, colorspace, fill):
    img = bpy.data.images.new(name, RES, RES, alpha=False)
    img.colorspace_settings.name = colorspace
    img.generated_color = fill
    return img


def setup_gpu():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    prefs = bpy.context.preferences.addons["cycles"].preferences
    for backend in ("OPTIX", "CUDA"):
        try:
            prefs.compute_device_type = backend
            prefs.get_devices()
            used = 0
            for dev in prefs.devices:
                dev.use = dev.type != "CPU"
                used += dev.use
            if used:
                scene.cycles.device = "GPU"
                log("bake device", backend)
                return
        except Exception as exc:
            log("gpu", backend, exc)
    log("bake device CPU")


def source_images(src):
    imgs = {}
    for node in src.data.materials[0].node_tree.nodes:
        if node.type == "TEX_IMAGE" and node.image:
            n = node.image.name
            key = "mr" if "metallic" in n else "normal" if n.endswith("normal") else "albedo"
            imgs[key] = node.image
    return imgs


def make_emit_material(name, img):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    emit = nt.nodes.new("ShaderNodeEmission")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    nt.links.new(tex.outputs[0], emit.inputs[0])
    nt.links.new(emit.outputs[0], out.inputs[0])
    return m


def bake_pass(src, parts, img, kind, tmp_mat, **kw):
    node = tmp_mat.node_tree.nodes["bake_target"]
    node.image = img
    tmp_mat.node_tree.nodes.active = node
    for ob in parts:
        bpy.ops.object.select_all(action="DESELECT")
        src.select_set(True)
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.bake(type=kind, margin=8, use_clear=False, **kw)
    log("baked", img.name)


def save_png(img, path):
    img.filepath_raw = path
    img.file_format = "PNG"
    img.save()


def bake_textures(src, parts):
    scene = bpy.context.scene
    setup_gpu()
    os.makedirs(TEXDIR, exist_ok=True)
    bk = scene.render.bake
    bk.use_selected_to_active = True
    bk.cage_extrusion = 0.02
    bk.max_ray_distance = 0.05
    bk.normal_space = "TANGENT"
    imgs = source_images(src)
    orig_mat = src.data.materials[0]
    tmp = bpy.data.materials.new("bake_tmp")
    tmp.use_nodes = True
    tmp.node_tree.nodes.new("ShaderNodeTexImage").name = "bake_target"
    for ob in parts:
        ob.data.materials.clear()
        ob.data.materials.append(tmp)
    albedo = new_image("scrap_kite_albedo", "sRGB", (0.17, 0.15, 0.15, 1.0))
    normal = new_image("scrap_kite_normal", "Non-Color", (0.5, 0.5, 1.0, 1.0))
    orm = new_image("scrap_kite_orm", "Non-Color", (1.0, 0.85, 0.0, 1.0))
    scene.cycles.samples = 8
    t0 = time.time()
    bake_pass(src, parts, albedo, "DIFFUSE", tmp, pass_filter={"COLOR"})
    bake_pass(src, parts, normal, "NORMAL", tmp)
    src.data.materials[0] = make_emit_material("src_orm", imgs["mr"])
    bake_pass(src, parts, orm, "EMIT", tmp)
    src.data.materials[0] = orig_mat
    log("bake seconds", round(time.time() - t0))
    # ORM: R = occlusion (the Higgsfield albedo already carries its shading, so no extra AO), G rough, B metal
    px = np.empty(RES * RES * 4, np.float32)
    orm.pixels.foreach_get(px)
    px[0::4] = 1.0
    orm.pixels.foreach_set(px)
    save_png(albedo, os.path.join(TEXDIR, "scrap_kite_albedo.png"))
    save_png(normal, os.path.join(TEXDIR, "scrap_kite_normal.png"))
    save_png(orm, os.path.join(TEXDIR, "scrap_kite_orm.png"))
    bpy.data.materials.remove(tmp)
    return albedo, normal, orm


def lin(h):
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    c = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return (c[0], c[1], c[2], 1.0)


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
    if glow:
        bsdf.inputs["Emission Color"].default_value = lin("#ffb21f")
        bsdf.inputs["Emission Strength"].default_value = 0.35
    return m


def glow_faces(ob, albedo):
    """Core faces whose baked colour is the amber glass (hue 28-55 deg, bright, saturated)."""
    px = np.empty(RES * RES * 4, np.float32)
    albedo.pixels.foreach_get(px)
    px = px.reshape(RES, RES, 4)[:, :, :3]
    me = ob.data
    uv = me.uv_layers[0].data
    flags, stats = [], []
    for poly in me.polygons:
        acc = np.zeros(3)
        pts = [uv[li].uv for li in poly.loop_indices]
        pts.append(sum((Vector(p) for p in pts), Vector((0, 0))) / len(pts))
        for p in pts:
            x = min(RES - 1, max(0, int(p[0] * RES)))
            y = min(RES - 1, max(0, int(p[1] * RES)))
            acc += px[y, x]
        r, g, b = acc / len(pts)
        mx, mn = max(r, g, b), min(r, g, b)
        sat = (mx - mn) / mx if mx > 1e-4 else 0.0
        if mx == r:
            hue = 60 * (((g - b) / (mx - mn)) % 6) if mx > mn else 0.0
        else:
            hue = 0.0
        # px values are linear; the glass is bright in linear terms too
        stats.append((hue, sat, mx))
        flags.append(22 <= hue <= 60 and sat > 0.45 and mx > 0.5)
    arr = np.array(stats)
    log("core colour stats: mx>0.5 %d, sat>0.45 %d, hue 22-60 %d, max mx %.2f"
        % ((arr[:, 2] > 0.5).sum(), (arr[:, 1] > 0.45).sum(), ((arr[:, 0] >= 22) & (arr[:, 0] <= 60)).sum(), arr[:, 2].max()))
    return flags


def make_broken_core(core, glow_flags):
    """The lift core after the weakpoint breaks: lower part of the cluster only, jagged crack line, one canister
    gone, shards left hanging. Dark, no glow (material kite_core_broken)."""
    random.seed(522)
    bm = bmesh.new()
    bm.from_mesh(core.data)
    gone = []
    for f in bm.faces:
        c = f.calc_center_median()
        crack = 0.02 + 0.05 * math.sin(41 * c.x + 17 * c.y) + 0.10 * c.x
        if c.z > crack or (c.x > 0.07 and c.z > -0.12) or random.random() < 0.05:
            gone.append(f)
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context="VERTS")
    for v in bm.verts:  # chip the broken rim
        if v.co.z > -0.02:
            v.co += Vector((random.uniform(-0.01, 0.01), random.uniform(-0.01, 0.01), random.uniform(-0.015, 0.0)))
    for k in range(5):  # shards hanging off the rim
        cx, cy = random.uniform(-0.12, 0.05), random.uniform(-0.08, 0.1)
        base = bm.verts.new((cx, cy, 0.0))
        a = bm.verts.new((cx + 0.045, cy, -0.02 - 0.03 * k % 3 * 0.1))
        b = bm.verts.new((cx, cy + 0.04, -0.03))
        t = bm.verts.new((cx + 0.015, cy + 0.015, -0.12 - 0.02 * k))
        for tri in ((base, a, t), (a, b, t), (b, base, t), (base, b, a)):
            try:
                bm.faces.new(tri)
            except ValueError:
                pass
    bm.normal_update()
    me = bpy.data.meshes.new("lift_core_broken")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("lift_core_broken", me)
    return ob


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    src = ks.prepare_source(SRC_GLB)
    parts = ks.split_parts(src)  # cut in source space, then everything moves so the body centre is the origin
    src.data.transform(Matrix.Translation(-ks.BODY_ORIGIN))
    for name, ob in parts.items():
        ob.data.transform(Matrix.Translation(-ks.BODY_ORIGIN))
    objs = [parts[n] for n in ks.ORDER]

    for ob in objs:
        before = decimate_part(ob, TARGET_TRIS[ob.name])
        clean_part(ob)
        log("PART %-14s %6d -> %5d tris" % (ob.name, before, tri_count(ob.data)))

    pivots = {n: Vector(v) for n, v in ks.PIVOTS.items()}
    tip_y = max(v.co.y for v in parts["harpoon"].data.vertices) + (-ks.BODY_ORIGIN.y)
    pivots["harpoon"].y = tip_y - HARPOON_TIP_Z
    log("harpoon tip y=%.3f origin y=%.3f" % (tip_y, pivots["harpoon"].y))
    for ob in objs:
        p = pivots[ob.name] - ks.BODY_ORIGIN
        shift_mesh(ob, -p)
        ob.location = p
    bpy.context.view_layer.update()
    for child, parent in ks.PARENT.items():
        c, p = parts[child], parts[parent]
        c.parent = p
        c.matrix_parent_inverse = Matrix.Identity(4)
        c.location = pivots[child] - pivots[parent]
    bpy.context.view_layer.update()

    unwrap(objs)

    total = sum(tri_count(o.data) for o in objs)
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    log("TOTAL tris=%d size x=%.3f y=%.3f z=%.3f (z %.3f..%.3f)" % (total, hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], lo[2], hi[2]))

    if NOBAKE:
        for o in objs:
            m = bpy.data.materials.new("scrap_kite")
            o.data.materials.append(m)
    else:
        albedo, normal, orm = bake_textures(src, objs)
        body_mat = game_material("scrap_kite", albedo, normal, orm, False)
        core_mat = game_material("kite_core", albedo, normal, orm, True)
        core = parts["lift_core"]
        flags = glow_faces(core, albedo)
        log("core glow faces %d of %d" % (sum(flags), len(flags)))
        for o in objs:
            o.data.materials.clear()
            o.data.materials.append(body_mat)
        core.data.materials.append(core_mat)
        core.data.polygons.foreach_set("material_index", [int(g) for g in flags])
        core.data.update()

    # the broken variant (not part of scrap_kite.glb): same pivot as the core, dark, no glow
    broken = make_broken_core(parts["lift_core"], None)
    broken.location = parts["lift_core"].matrix_world.translation
    bpy.context.scene.collection.objects.link(broken)
    bm_mat = bpy.data.materials.new("kite_core_broken")
    bm_mat.use_nodes = True
    bm_mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = lin("#2b2428")
    bm_mat.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.8
    broken.data.materials.append(bm_mat)
    for f in broken.data.polygons:
        f.use_smooth = False
    log("BROKEN core tris=%d" % tri_count(broken.data))

    bpy.data.objects.remove(src)
    for m in [m for m in bpy.data.materials if m.users == 0]:
        bpy.data.materials.remove(m)
    os.makedirs(os.path.dirname(GLB), exist_ok=True)
    if not NOBAKE:
        os.makedirs(os.path.dirname(BLEND), exist_ok=True)
        bpy.ops.wm.save_as_mainfile(filepath=BLEND, compress=True)
        bpy.ops.file.make_paths_relative()
        bpy.ops.wm.save_mainfile(compress=True)

    broken.hide_set(True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=GLB, export_format="GLB", export_yup=True, export_apply=True,
                              use_selection=True, export_attributes=False)
    log("EXPORTED", GLB, os.path.getsize(GLB))
    broken.hide_set(False)
    bpy.ops.object.select_all(action="DESELECT")
    broken.select_set(True)
    bpy.ops.export_scene.gltf(filepath=GLB_BROKEN, export_format="GLB", export_yup=True, export_apply=True,
                              use_selection=True, export_attributes=False)
    log("EXPORTED", GLB_BROKEN, os.path.getsize(GLB_BROKEN))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    sys.stdout.flush()
    raise
