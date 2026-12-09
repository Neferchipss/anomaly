"""Exports the unique pieces of base08.blend as game .glb files (#439) and writes pieces.json.

Run: node scripts/agent-tools.mjs blender   (.swarm/blender.json: this script + base08.blend)
Per unique piece: bake the 0.01 object scale, move the origin to the bottom centre of the bounding box,
decimate to the lane budget (planar dissolve first, collapse only if still over), export a materialless
.glb (one UV layer: the two source layers are identical), and work out collision (boxes, or a coarse
trimesh for the platforms and stairs). `tools/build_b08_scenes.py` turns pieces.json into the .tscn files.
"""
import json
import math
import os
import sys
import traceback

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import b08_common as C  # noqa: E402
import b08_write as W  # noqa: E402

REPO = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT_DIR = os.path.join(REPO, "game", "art", "env", "kit_base08")
GRID = 1.28

# Hand names for the pieces the artists clearly built as landmarks (key: representative source object).
HERO = {
    "Cube.002": "bunker_hub_cone",
    "Cube.004": "bunker_wall_slope",
    "Cube.005": "bunker_corner_slope",
    "Cube.006": "stair_block_tall",
    "Cube.076": "stair_block_wide",
    "Cube.077": "stair_block_wide_b",
    "Cube.048": "pylon_post",
    "Cube.049": "bunker_gatehouse",
    "Cube.050": "louvre_wall",
    "Cube.051": "louvre_wall_b",
    "Cube.052": "support_post",
    "Cube.054": "locker_tower",
    "Cube.055": "stair_run_long",
    "Cube.056": "stair_run_short",
    "Cube.057": "stair_run_mid",
    "Cube.058": "stair_run_narrow_long",
    "Cube.059": "stair_run_wide_short",
    "Cube.060": "stair_run_wide_mid",
    "Cube.061": "window_frame_square",
    "Cube.062": "window_frame_wide",
    "Cube.066": "wall_beam_5m",
    "Cube.078": "bunker_gate_wall",
    "Cube.090": "catwalk_rail_2m",
    "Cube.091": "catwalk_rail_1m",
    "Cube.095": "catwalk_rail_corner",
    "Cube.097": "catwalk_rail_pocket",
    "Cube.098": "catwalk_rail_corner_b",
    "Cube.102": "catwalk_rail_corner_c",
    "Cube.106": "catwalk_rail_2m_b",
    "Cube.129": "platform_deck",
    "Cube.130": "platform_walled",
    "Cube.131": "platform_ground_decal",
    "Cube.132": "platform_edge_line",
    "Cube.133": "gate_arch",
    "Cube.138": "gate_arch_frame",
    "Cube.139": "gate_arch_hall",
    "Cube.142": "bunker_hall_wall",
}
TRIMESH_KINDS = ("platform_deck", "platform_walled", "stair_")
ORANGE = {"Cube.078", "Cube.133", "Cube.138", "Cube.139", "Cube.002", "Cube.005", "Cube.052", "Cube.048"}


def grid_label(v):
    """Dimension in grid units, short: 1, 2, 0.5, 3.4 (rounded to 1/8 grid)."""
    g = max(1, round(v / GRID * 8)) / 8
    if abs(g - round(g)) < 1e-6:
        return str(int(round(g)))
    return ("%g" % g).replace(".", "p")


def classify(d):
    """Generic name for the unnamed pieces, from the bounding box (x, y, z up)."""
    x, y, z = d
    s = sorted(d)
    big = max(d)
    if s[1] < 0.03:
        return "trim_strip" if big > 0.3 else "greeble_chip"
    if big < 0.5:
        return "greeble"
    if z <= 0.15 and x >= 0.5 and y >= 0.5:
        return "floor"
    if (y <= 0.15 or x <= 0.15) and z >= 0.5 and max(x, y) >= 0.5:
        return "wall"
    if z <= 0.15:
        return "trim_plate"
    if big >= 4.0:
        return "bunker_block"
    if x >= 1.0 and y <= 0.9 and z <= 0.9:
        return "duct"
    return "block"


def make_names(clusters):
    names, used = [], {}
    for c in clusters:
        rep = c["rep"].name
        if rep in HERO:
            base = "b08_" + HERO[rep]
        else:
            k = classify(c["dims"])
            base = "b08_%s_%sx%sx%s" % (k, grid_label(c["dims"][0]), grid_label(c["dims"][1]), grid_label(c["dims"][2]))
        n = used.get(base, 0)
        used[base] = n + 1
        names.append(base if n == 0 else "%s_%s" % (base, chr(ord("a") + n)))
    # the first of a repeated name gets "_a" too, so variants read as a set
    for i, nm in enumerate(names):
        if used.get(nm, 0) > 1 and not nm.endswith("_a"):
            names[i] = nm + "_a"
    return names


def budget(d):
    x, y, z = d
    big = max(d)
    if big < 0.6:
        return 1500
    if big <= 1.7 and min(d) <= 0.15:
        return 1000
    return 6000


def piece_mesh(obj, name, local_frame=False):
    me = obj.data.copy()
    # Wall and floor panels (named from the object's local box) are built in that local frame, scale only, so a wall
    # stays standing and a floor flat whatever angle the artists rotated that copy to in the source scene. Every
    # other piece keeps its placed orientation (the gate arch, bunkers and stairs are modelled rotated).
    me.transform(Matrix.Diagonal(obj.matrix_world.to_scale()).to_4x4() if local_frame else obj.matrix_world)
    me.update()
    new =bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(new)
    xs = [v.co.x for v in me.vertices]
    ys = [v.co.y for v in me.vertices]
    zs = [v.co.z for v in me.vertices]
    off = Vector(((min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2, min(zs)))
    me.transform(__import__("mathutils").Matrix.Translation(-off))
    me.update()
    # drop the duplicate second UV layer
    while len(me.uv_layers) > 1:
        me.uv_layers.remove(me.uv_layers[-1])
    return new


def tris(me):
    return sum(len(p.vertices) - 2 for p in me.polygons)


def decimate(obj, limit):
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    me = obj.data
    start = tris(me)
    if start <= limit:
        return start
    m = obj.modifiers.new("dissolve", "DECIMATE")
    m.decimate_type = "DISSOLVE"
    m.angle_limit = math.radians(1.0)
    m.delimit = {"UV"}
    bpy.ops.object.modifier_apply(modifier=m.name)
    if tris(obj.data) > limit:
        m = obj.modifiers.new("collapse", "DECIMATE")
        m.decimate_type = "COLLAPSE"
        m.ratio = max(0.02, limit / float(tris(obj.data)) * 0.97)
        m.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=m.name)
    return start


def bbox_of(me):
    xs = [v.co.x for v in me.vertices]
    ys = [v.co.y for v in me.vertices]
    zs = [v.co.z for v in me.vertices]
    return (min(xs), min(ys), min(zs)), (max(xs), max(ys), max(zs))


def voxel_boxes(me, lo, hi, vox, max_boxes=40):
    """Solid voxels = surface voxels plus anything enclosed; opening stays empty. Greedy box merge."""
    while True:
        n = [max(1, int(math.ceil((hi[i] - lo[i]) / vox))) for i in range(3)]
        grid = set()

        def cell(p):
            return tuple(min(n[i] - 1, max(0, int((p[i] - lo[i]) / vox))) for i in range(3))

        me.calc_loop_triangles()
        for lt in me.loop_triangles:
            a, b, c = (me.vertices[i].co for i in lt.vertices)
            k = max(2, int(math.ceil(max((b - a).length, (c - a).length, (c - b).length) / (vox * 0.5))))
            for i in range(k + 1):
                for j in range(k + 1 - i):
                    p = a + (b - a) * (i / k) + (c - a) * (j / k)
                    grid.add(cell(p))
        # flood the outside through a one-cell padding; whatever is not reached and not surface is inside
        reach = set()
        stack = [(-1, -1, -1)]
        reach.add(stack[0])
        while stack:
            cx, cy, cz = stack.pop()
            for dx, dy, dz in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1)):
                q = (cx + dx, cy + dy, cz + dz)
                if q in reach or q in grid:
                    continue
                if not (-1 <= q[0] <= n[0] and -1 <= q[1] <= n[1] and -1 <= q[2] <= n[2]):
                    continue
                reach.add(q)
                stack.append(q)
        solid = set()
        for x in range(n[0]):
            for y in range(n[1]):
                for z in range(n[2]):
                    if (x, y, z) not in reach:
                        solid.add((x, y, z))
        boxes, used = [], set()
        for z in range(n[2]):
            for y in range(n[1]):
                for x in range(n[0]):
                    if (x, y, z) not in solid or (x, y, z) in used:
                        continue
                    x2 = x
                    while x2 + 1 < n[0] and (x2 + 1, y, z) in solid and (x2 + 1, y, z) not in used:
                        x2 += 1
                    y2 = y
                    while y2 + 1 < n[1] and all((xx, y2 + 1, z) in solid and (xx, y2 + 1, z) not in used for xx in range(x, x2 + 1)):
                        y2 += 1
                    z2 = z
                    while z2 + 1 < n[2] and all((xx, yy, z2 + 1) in solid and (xx, yy, z2 + 1) not in used for xx in range(x, x2 + 1) for yy in range(y, y2 + 1)):
                        z2 += 1
                    for xx in range(x, x2 + 1):
                        for yy in range(y, y2 + 1):
                            for zz in range(z, z2 + 1):
                                used.add((xx, yy, zz))
                    boxes.append(((x, y, z), (x2 + 1, y2 + 1, z2 + 1)))
        if len(boxes) <= max_boxes or vox > max(hi[i] - lo[i] for i in range(3)) / 3:
            break
        vox *= 1.4
    out = []
    for (a, b) in boxes:
        mn = [lo[i] + a[i] * vox for i in range(3)]
        mx = [min(hi[i], lo[i] + b[i] * vox) for i in range(3)]
        out.append({"center": [round((mn[i] + mx[i]) / 2, 4) for i in range(3)], "size": [round(mx[i] - mn[i], 4) for i in range(3)]})
    return out, solid, n


def collision_for(name, me, lo, hi):
    size = [hi[i] - lo[i] for i in range(3)]
    s = sorted(size)
    if s[1] < 0.02:
        return {"mode": "none", "why": "decal-thin greeble"}
    if any(name.startswith("b08_" + k) for k in TRIMESH_KINDS):
        m = me.copy()
        bm = bmesh.new()
        bm.from_mesh(m)
        bmesh.ops.triangulate(bm, faces=bm.faces[:])
        bm.to_mesh(m)
        bm.free()
        o = bpy.data.objects.new(name + "_col", m)
        bpy.context.scene.collection.objects.link(o)
        limit = 600
        if len(m.polygons) > limit:
            bpy.ops.object.select_all(action="DESELECT")
            bpy.context.view_layer.objects.active = o
            o.select_set(True)
            md = o.modifiers.new("c", "DECIMATE")
            md.decimate_type = "COLLAPSE"
            md.ratio = limit / float(len(m.polygons))
            md.use_collapse_triangulate = True
            bpy.ops.object.modifier_apply(modifier=md.name)
        m = o.data
        faces = []
        for p in m.polygons:
            for vi in p.vertices:
                faces.append([round(c, 4) for c in m.vertices[vi].co])
        n = len(m.polygons)
        bpy.data.objects.remove(o)
        return {"mode": "trimesh", "faces": faces, "tris": n}
    vox = max(0.08, max(size) / 28.0)
    boxes, solid, n = voxel_boxes(me, lo, hi, vox, max_boxes=24)
    total = n[0] * n[1] * n[2]
    vol_fill = len(solid) / float(total)
    if vol_fill > 0.7 or len(boxes) == 1 or s[0] < 0.2:
        c = [(lo[i] + hi[i]) / 2 for i in range(3)]
        return {"mode": "box", "boxes": [{"center": [round(v, 4) for v in c], "size": [round(v, 4) for v in size]}]}
    pts, hull_vol = convex_points(me)
    solid_vol = len(solid) * vox ** 3
    if pts and solid_vol >= 0.7 * hull_vol:
        return {"mode": "convex", "points": pts}
    return {"mode": "boxes", "boxes": boxes}


def convex_points(me):
    bm = bmesh.new()
    bm.from_mesh(me)
    res = bmesh.ops.convex_hull(bm, input=bm.verts[:])
    hull_geom = res["geom"]
    for f in [g for g in bm.faces if g not in hull_geom]:
        bm.faces.remove(f)
    for v in [v for v in bm.verts if v not in hull_geom]:
        bm.verts.remove(v)
    m = bpy.data.meshes.new("hull")
    bm.to_mesh(m)
    bm.free()
    o = bpy.data.objects.new("hull", m)
    bpy.context.scene.collection.objects.link(o)
    if len(m.vertices) > 64:
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = o
        o.select_set(True)
        md = o.modifiers.new("c", "DECIMATE")
        md.decimate_type = "COLLAPSE"
        md.ratio = max(0.05, 64.0 / len(m.polygons) / 2.0)
        bpy.ops.object.modifier_apply(modifier=md.name)
        m = o.data
    pts = [[round(v.co.x, 4), round(v.co.y, 4), round(v.co.z, 4)] for v in m.vertices]
    bm2 = bmesh.new()
    bm2.from_mesh(m)
    vol = abs(bm2.calc_volume())
    bm2.free()
    bpy.data.objects.remove(o)
    return pts, vol


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    clusters = C.unique_pieces()
    names = make_names(clusters)
    print("SOURCE", len(C.source_meshes()), "UNIQUE", len(clusters))
    records = []
    for c, name in zip(clusters, names):
        rep = c["rep"]
        d = c["dims"]
        obj = piece_mesh(rep, name, rep.name not in HERO and name.split('_')[1] in ('wall', 'floor'))
        before = tris(obj.data)
        decimate(obj, budget(d))
        me = obj.data
        after = tris(me)
        lo, hi = bbox_of(me)
        col = collision_for(name, me, lo, hi)
        path = os.path.join(OUT_DIR, name + ".glb")
        bpy.ops.object.select_all(action="DESELECT")
        bpy.context.view_layer.objects.active = obj
        obj.select_set(True)
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_apply=True,
                                  export_materials="NONE", export_yup=True, export_texcoords=True,
                                  export_normals=True, export_cameras=False, export_lights=False)
        records.append({
            "name": name, "rep": rep.name, "members": [m.name for m in c["members"]], "count": len(c["members"]),
            "size_m": [round(v, 3) for v in (hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2])],
            "tris_src": before, "tris": after, "budget": budget(d),
            "bbox_lo": [round(v, 4) for v in lo], "bbox_hi": [round(v, 4) for v in hi],
            "accent": rep.name in ORANGE, "collision": col,
        })
        bpy.data.objects.remove(obj)
        print("P", name, c["key"], before, "->", after, col["mode"])
    slim = [dict(r, collision={k: v for k, v in r["collision"].items() if k not in ("faces", "points")}) for r in records]
    with open(os.path.join(HERE, "pieces.json"), "w", encoding="utf8") as f:
        json.dump(slim, f, indent=1)
    tex = os.path.join(OUT_DIR, "textures")
    os.makedirs(tex, exist_ok=True)
    for src, dst in (("Image_0", "b08_slate.png"), ("Image_1", "b08_orange_grunge.png"), ("Image_2", "b08_trim_normal.png")):
        im = bpy.data.images[src]
        im.filepath_raw = os.path.join(tex, dst)
        im.file_format = "PNG"
        im.save()
    W.write_all(OUT_DIR, records, len(C.source_meshes()))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
