"""#900: turns the raw SAM 3D lifts in art-src/props/sam3d into game meshes + textures.
Run from the repo root: node scripts/agent-tools.mjs blender with
.swarm/blender.json = {"script": "game/tools/proof/sam3d_build.py"}.
Per prop: scale to world size (base on the floor), weld + collapse-decimate, new UVs,
bake the original colour onto them, export <name>.glb + textures/<name>.png."""
import colorsys
import math
import os
import sys
import traceback
from pathlib import Path

import bpy
import bmesh
import numpy as np
from mathutils import Matrix, Vector

ROOT = Path(__file__).resolve().parents[3]
SRC = ROOT / "art-src/props/sam3d"
OUT = ROOT / "game/art/props/sam3d"

# name: (size axis, target metres, triangle target, texture px)
PROPS = {
    "padlock": ("z", 0.70, 2900, 512),
    "furnace_vent": ("x", 3.00, 5800, 1024),
    "sandbags": ("max", 1.20, 5800, 1024),
    "jerry_can": ("z", 0.45, 2900, 512),
    "gas_cylinders": ("z", 1.40, 5800, 1024),
    "cable_spool": ("max", 1.10, 5800, 1024),
    "toolbox": ("max", 0.55, 2900, 512),
    "field_radio": ("z", 0.50, 2900, 512),
    "scrap_pile": ("max", 1.60, 5900, 1024),
    "tyre_stack": ("z", 0.95, 5800, 1024),
    "pallet_stack": ("max", 1.20, 5800, 1024),
    "ammo_crate": ("max", 1.00, 5800, 1024),
    "wheelbarrow": ("max", 1.40, 5800, 1024),
    "oil_lantern": ("z", 0.35, 2900, 512),
    # batch 2 (#927)
    "hatch": ("max", 1.00, 5800, 1024),
    "grapple_anchor": ("z", 0.80, 5800, 1024),
    "sealed_vent": ("max", 0.90, 5800, 1024),
    "searchlight": ("z", 1.10, 5800, 1024),
    "road_barrier": ("max", 1.80, 5800, 1024),
    "water_tank": ("max", 1.80, 5800, 1024),
    "barrel": ("z", 0.90, 5800, 1024),
    "fuel_pump": ("z", 1.50, 5800, 1024),
    "generator": ("max", 1.00, 5800, 1024),
    "crate_stack": ("max", 1.20, 5800, 1024),
    "tarp_bundle": ("max", 1.00, 5800, 1024),
    "car_battery": ("max", 0.35, 2900, 512),
    # batch 3 (#1675): level dressing, shaped in SHAPE below before it is scaled
    "wreck_bus": ("max", 10.15, 4800, 1024),
    "wreck_truck": ("max", 5.0, 3800, 1024),
    "market_cart": ("max", 2.90, 3600, 1024),
    "dead_tree": ("z", 4.20, 2400, 1024),
    "rubble_pile": ("x", 2.10, 1500, 1024),
}
HEIGHT_OVERRIDE = {"furnace_vent": 0.35}  # flattened to the greybox vent's curb height
# road_barrier: SAM left a slit along its length. The game mesh is the convex hull of the lift
# (a jersey barrier is convex), so the two slabs become one block; colour is still baked from the lift.
HULL = {"road_barrier"}
# crate_stack: SAM's crates are open-topped. Quads (x0, x1, y0, y1, z, wall z-range) in the lift's own
# Blender frame (before scaling) close each crate; they get the colour of a plain wall plank.
CAPS = {
    "crate_stack": [(-0.286, 0.238, -0.313, 0.210, 0.405, (0.05, 0.38)),
                    (-0.49, 0.49, -0.297, 0.299, 0.02, (-0.38, -0.02))],
}
DERED = {"wreck_truck", "gas_cylinders", "toolbox", "fuel_pump", "car_battery", "generator", "grapple_anchor"}  # saturated red is the reserved Rage colour (art bible)


def bounds(obj):
    pts = [v.co for v in obj.data.vertices]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    return lo, hi


def only(*objs, active=None):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or objs[-1]


def add_caps(obj, caps):
    """Close open crate tops on the lift itself with quads textured from a plain wall plank."""
    me = obj.data
    img = next(nd for nd in me.materials[0].node_tree.nodes if nd.type == "TEX_IMAGE").image
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    for x0, x1, y0, y1, z, (zlo, zhi) in caps:
        uvl = me.uv_layers.active  # fetched per cap: to_mesh below replaces the layer data
        cands = []
        for poly in me.polygons:
            if abs(poly.normal.z) < 0.3 and zlo <= poly.center.z <= zhi:
                uv = np.mean([uvl.data[i].uv[:] for i in poly.loop_indices], axis=0)
                col = px[min(h - 1, int(uv[1] * h)), min(w - 1, int(uv[0] * w)), :3]
                cands.append((col, uv))
        cols = np.array([c for c, _ in cands])
        best = int(np.argmin(np.abs(cols - np.median(cols, axis=0)).sum(axis=1)))
        uv = cands[best][1]
        bm = bmesh.new()
        bm.from_mesh(me)
        layer = bm.loops.layers.uv.active
        quad = bm.faces.new([bm.verts.new(c) for c in ((x0, y0, z), (x1, y0, z), (x1, y1, z), (x0, y1, z))])
        for loop in quad.loops:
            loop[layer].uv = (float(uv[0]), float(uv[1]))
        bm.to_mesh(me)
        bm.free()
    me.update()


def hull_only(obj):
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    res = bmesh.ops.convex_hull(bm, input=bm.verts)
    bmesh.ops.delete(bm, geom=res["geom_interior"] + res["geom_unused"], context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def drop_islands(obj, min_share):
    """Remove loose bits smaller than min_share of the vertices (root tips, pebbles floating off the prop)."""
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    weld = {}  # the lift splits vertices at UV seams: join them by position to find the real islands
    parent = list(range(len(bm.verts)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    bm.verts.ensure_lookup_table()
    for v in bm.verts:
        key = tuple(round(c, 3) for c in v.co)
        if key in weld:
            parent[find(v.index)] = find(weld[key])
        else:
            weld[key] = v.index
    for e in bm.edges:
        parent[find(e.verts[0].index)] = find(e.verts[1].index)
    count = {}
    for v in bm.verts:
        count[find(v.index)] = count.get(find(v.index), 0) + 1
    bad = [v for v in bm.verts if count[find(v.index)] < len(bm.verts) * min_share]
    bmesh.ops.delete(bm, geom=bad, context="VERTS")
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()
    print(f"dropped {len(bad)} loose vertices")


def stretch(obj, axis, knots):
    """Piecewise-linear remap along one axis: [(from, to), ...]. Keeps some parts (wheels) unstretched."""
    src, dst = zip(*knots)
    for v in obj.data.vertices:
        v.co[axis] = float(np.interp(v.co[axis], src, dst))
    obj.data.update()


def colour_box(obj, lo, hi, rgb):
    """Add a plain box to the lift, coloured with the texture's texel closest to rgb (fills see-through hulls)."""
    me = obj.data
    img = next(nd for nd in me.materials[0].node_tree.nodes if nd.type == "TEX_IMAGE").image
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[:, :, :3]
    at = int(np.argmin(np.abs(px - np.array(rgb)).sum(axis=2)))
    uv = ((at % w + 0.5) / w, (at // w + 0.5) / h)
    bm = bmesh.new()
    bm.from_mesh(me)
    layer = bm.loops.layers.uv.active
    c = [bm.verts.new((x, y, z)) for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])]
    for f in ((0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)):
        for loop in bm.faces.new([c[i] for i in f]).loops:
            loop[layer].uv = uv
    bm.to_mesh(me)
    bm.free()
    me.update()


def add_lift(obj, name, size, loc, turn=0.0, squash=1.0):
    """Join another lift into this one: longest side `size`, base centre at `loc`, turned about Z."""
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(SRC / f"{name}.glb"))
    new = [o for o in bpy.context.scene.objects if o not in before]
    part = next(o for o in new if o.type == "MESH")
    only(part)
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    lo, hi = bounds(part)
    s = size / max(hi - lo)
    part.data.transform(Matrix.Translation(loc) @ Matrix.Rotation(math.radians(turn), 4, "Z")
                        @ Matrix.Diagonal((s, s, s * squash, 1.0))
                        @ Matrix.Translation((-(lo.x + hi.x) / 2, -(lo.y + hi.y) / 2, -lo.z)))
    only(part, obj, active=obj)
    bpy.ops.object.join()


def shape_bus(obj):
    """Fit the arena's 2.5 x 2.2 x 10 m cover box: slimmer and lower, with only the body between the wheels
    stretched so the wheels stay round, and a dark cabin inside (SAM left the windows open on both sides)."""
    colour_box(obj, (-0.43, -0.095, -0.085), (0.45, 0.095, 0.105), (0.12, 0.10, 0.10))
    k = 0.255 / 0.333  # height, relative to the length; the body (without its mirrors) is as wide as the box
    obj.data.transform(Matrix.Diagonal((1.0, 0.85, k, 1.0)))
    stretch(obj, 0, [(-0.5, -0.5), (-0.36, -0.36 - 0.02), (-0.24, -0.38 + 0.12 * k), (0.23, 0.35 - 0.11 * k),
                     (0.34, 0.35), (0.5, 0.5)])
    obj.data.transform(Matrix.Rotation(math.radians(-90), 4, "Z"))  # cab toward Godot -Z like the old hull


def shape_cart(obj):
    """Fill the empty bed: SAM dropped the sacks and the cloth, so two earlier lifts lie in it."""
    add_lift(obj, "sandbags", 0.36, (0.0, 0.20, 0.06), 90, 1.3)
    add_lift(obj, "tarp_bundle", 0.37, (0.0, -0.13, 0.04), 20, 1.0)
    obj.data.transform(Matrix.Rotation(math.radians(-90), 4, "Z"))  # handles toward -X like the old cart
    obj.data.transform(Matrix.Diagonal((1.0, 0.80, 0.90, 1.0)))


def shape_tree(obj):
    """Drop loose root tips and pull the wide roots in, so the tree sits on a narrow ledge."""
    drop_islands(obj, 0.02)
    for v in obj.data.vertices:
        low = max(0.0, min(1.0, (-0.22 - v.co.z) / 0.2))
        r = math.hypot(v.co.x, v.co.y)
        if low > 0 and r > 0.16:
            f = (0.16 + (r - 0.16) * (1 - 0.6 * low)) / r
            v.co.x *= f
            v.co.y *= f
    obj.data.update()


def shape_rubble(obj):
    """SAM left a ring with a hole: drop stray pebbles and heap a smaller turned copy on the middle."""
    drop_islands(obj, 0.004)
    add_lift(obj, "rubble_pile", 0.62, (0.04, -0.02, -0.10), 140, 1.15)
    obj.data.transform(Matrix.Diagonal((1.0, 1.0, 1.25, 1.0)))


# Where the origin sits (lift units, after SHAPE) when it is not the middle of the bounds, and how deep the base is sunk (m).
PIVOT = {"market_cart": (0.13, 0.0), "dead_tree": (0.0, 0.0)}
SINK = {"wreck_bus": 0.25, "dead_tree": 0.08, "rubble_pile": 0.05, "wreck_truck": 0.06}
SHAPE = {"wreck_bus": shape_bus, "market_cart": shape_cart, "dead_tree": shape_tree, "rubble_pile": shape_rubble}


def tris(obj):
    obj.data.calc_loop_triangles()
    return len(obj.data.loop_triangles)


def build(name, axis, size, budget, tex_px):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    bpy.ops.import_scene.gltf(filepath=str(SRC / f"{name}.glb"))
    meshes = [o for o in scene.objects if o.type == "MESH"]
    only(*meshes)
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    if len(meshes) > 1:
        bpy.ops.object.join()
    high = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if name in CAPS:
        add_caps(high, CAPS[name])
    if name in SHAPE:
        SHAPE[name](high)
    lo, hi = bounds(high)
    dim = hi - lo
    ref = max(dim) if axis == "max" else dim["xyz".index(axis)]
    s = size / ref
    sz = HEIGHT_OVERRIDE[name] / dim.z if name in HEIGHT_OVERRIDE else s
    px, py = PIVOT.get(name, ((lo.x + hi.x) / 2, (lo.y + hi.y) / 2))
    centre = Vector((px, py, lo.z + SINK.get(name, 0.0) / sz))
    high.data.transform(Matrix.Diagonal((s, s, sz, 1.0)) @ Matrix.Translation(-centre))
    high.data.update()
    lo, hi = bounds(high)
    dim = hi - lo
    longest = max(dim)

    low = high.copy()
    low.data = high.data.copy()
    low.name = name
    low.data.name = name
    high.name = "high"
    scene.collection.objects.link(low)
    while low.data.uv_layers:
        low.data.uv_layers.remove(low.data.uv_layers[0])
    only(low)
    if name in HULL:
        hull_only(low)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=longest * 0.0008)
    bpy.ops.mesh.quads_convert_to_tris()
    bpy.ops.object.mode_set(mode="OBJECT")
    n = tris(low)
    if n > budget:
        mod = low.modifiers.new("dec", "DECIMATE")
        mod.ratio = budget / n
        mod.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.ops.object.shade_smooth_by_angle(angle=math.radians(40))
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.003)
    bpy.ops.object.mode_set(mode="OBJECT")

    # bake: source colour as emission on the high mesh, onto the low mesh's new UVs
    for slot in high.material_slots:
        nt = slot.material.node_tree
        tex = next(nd for nd in nt.nodes if nd.type == "TEX_IMAGE")
        out = next(nd for nd in nt.nodes if nd.type == "OUTPUT_MATERIAL")
        emit = nt.nodes.new("ShaderNodeEmission")
        nt.links.new(tex.outputs["Color"], emit.inputs["Color"])
        nt.links.new(emit.outputs["Emission"], out.inputs["Surface"])
    img = bpy.data.images.new(name, tex_px, tex_px, alpha=False)
    mat = bpy.data.materials.new(f"sam3d_{name}")
    mat.use_nodes = True
    node = mat.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = img
    mat.node_tree.nodes.active = node
    low.data.materials.clear()
    low.data.materials.append(mat)
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 4
    only(high, low, active=low)
    bpy.ops.object.bake(type="EMIT", use_selected_to_active=True, cage_extrusion=longest * 0.012,
                        max_ray_distance=longest * (0.25 if name in HULL else 0.05), margin=8, use_clear=True)

    if name in DERED:
        px = np.array(img.pixels[:], dtype=np.float32).reshape(-1, 4)
        r, g, b = px[:, 0], px[:, 1], px[:, 2]
        red = (r > g * 1.8) & (r > b * 1.5) & (r > 0.12)
        # pull reserved red toward a dull rust: less saturated, hue nudged to orange-brown
        lum = r[red] * 0.62
        px[red, 0] = lum
        px[red, 1] = np.maximum(g[red], lum * 0.55)
        px[red, 2] = np.maximum(b[red], lum * 0.40)
        img.pixels = px.ravel().tolist()

    (OUT / "textures").mkdir(parents=True, exist_ok=True)
    img.filepath_raw = str(OUT / "textures" / f"{name}.png")
    img.file_format = "PNG"
    img.save()
    mat.node_tree.nodes.remove(node)  # keep the glb texture-free: the scene's material owns it
    only(low)
    bpy.ops.export_scene.gltf(filepath=str(OUT / f"{name}.glb"), export_format="GLB",
                              use_selection=True, export_apply=True)
    print(f"RESULT {name} tris={tris(low)} size=({dim.x:.3f}, {dim.y:.3f}, {dim.z:.3f}) tex={tex_px}")
    sys.stdout.flush()


try:
    only_names = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    only_names = only_names or [n for n in os.environ.get("SAM3D_ONLY", "").split(",") if n]
    cfg = ROOT / ".swarm/blender.json"  # {"script": ..., "only": ["hatch", ...]} when run by agent-tools
    if not only_names and cfg.exists():
        import json
        only_names = json.loads(cfg.read_text()).get("only", [])
    for prop, spec in PROPS.items():
        if not only_names or prop in only_names:
            build(prop, *spec)
except Exception:
    traceback.print_exc(file=sys.stdout)
