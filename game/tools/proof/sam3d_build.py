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
DERED = {"gas_cylinders", "toolbox", "fuel_pump", "car_battery", "generator", "grapple_anchor"}  # saturated red is the reserved Rage colour (art bible)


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
    lo, hi = bounds(high)
    dim = hi - lo
    ref = max(dim) if axis == "max" else dim["xyz".index(axis)]
    s = size / ref
    sz = HEIGHT_OVERRIDE[name] / dim.z if name in HEIGHT_OVERRIDE else s
    centre = Vector(((lo.x + hi.x) / 2, (lo.y + hi.y) / 2, lo.z))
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
