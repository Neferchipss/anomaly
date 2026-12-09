"""Builds the Jackal Pouncer (fodder B): the Claw's slim indigo-violet sibling with two tall back pressure bottles.

Made FROM the Claw's builders: this script loads `claw_builders_legacy.py` (the Claw's old procedural builders, kept here for it; the Claw itself now comes from the team sculpt, #438; minus its main), swaps the
palette, drops the mane and the machine claw arms, slims torso/legs/head, and adds short forearm claws and the bottles.
Rigid parts, pivots at the joints, named for what `jackal_pouncer_visual.gd` drives:
  body > head, arm_l, arm_r, bottle_l, bottle_r ; leg_l, leg_r
Run: `node scripts/agent-tools.mjs blender` with .swarm/blender.json { "script": "art-src/enemies/jackal_pouncer/build_jackal_pouncer.py" }.
`-- --nobake` (or .swarm/nobake) = fast geometry-only pass. Blender space: Z up, faces +Y (Godot -Z), `_l` on -X.
The two bottle tanks are the only amber (#ffb21f); no cyan, rage red or acid green.
"""
import math
import os
import sys
import traceback

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))

with open(os.path.join(HERE, "claw_builders_legacy.py"), encoding="utf8") as fh:
    SRC = fh.read()
SRC = SRC[:SRC.index("\ntry:\n    main()")]
head_src, rest = SRC.split("def paint_material", 1)
paint_src, tail_src = rest.split("def make_object", 1)
paint_src = paint_src.replace('"mask"', '"amber"').replace("#e0607f", "#9a84e6")  # amber specials move to the bottle id
SRC = head_src + "def paint_material" + paint_src + "def make_object" + tail_src
SRC = SRC.replace("jackal_claw", "jackal_pouncer")
ns = {"__file__": os.path.join(HERE, "build_jackal_pouncer.py"), "__name__": "claw_builders"}
exec(compile(SRC, "build_jackal_claw.py(as pouncer)", "exec"), ns)

V, Part, loft, tube, cyl, stud, spline, superellipse = (ns[k] for k in ("V", "Part", "loft", "tube", "cyl", "stud", "spline", "superellipse"))

# ---------------------------------------------------------------- palette (sRGB); ids keep the Claw's names
COLORS = {
    "skin": "#c08560", "armor": "#5b45a8", "armor_dark": "#35296b", "leather": "#241d45",
    "teal": "#a89fdc", "mane": "#35296b", "bronze": "#8c6a45", "metal": "#2b2833",
    "ivory": "#cdbf9f", "mask": "#6f58bb", "ink": "#141012", "amber": "#ffb21f",
}
ROUGH = dict(ns["ROUGH"], mask=0.6, amber=0.5, teal=0.6)
METAL = dict(ns["METAL"], teal=0.1)
ns["COLORS"], ns["ROUGH"], ns["METAL"] = COLORS, ROUGH, METAL
ns["IDS"] = IDS = list(COLORS)
for k in ("BLEND", "TEXDIR", "GLB"):
    print(k, ns[k])

SCALE = ns["SCALE"]  # 0.962: ear tips at the placeholder height
KX_BODY, KX_LEG, KX_HEAD = 0.78, 0.82, 0.90  # slimmer than the Claw
PIVOTS = {
    "body": V(0.0, -0.02, 0.80),
    "head": V(0.0, 0.20, 1.33),
    "arm_l": V(-0.36, -0.04, 1.36),
    "arm_r": V(0.36, -0.04, 1.36),
    "leg_l": V(-0.17 * KX_LEG, -0.03, 0.76),
    "leg_r": V(0.17 * KX_LEG, -0.03, 0.76),
    "bottle_l": V(-0.125, -0.265, 1.00),
    "bottle_r": V(0.125, -0.265, 1.00),
}
PARENT = {"head": "body", "arm_l": "body", "arm_r": "body", "bottle_l": "body", "bottle_r": "body"}
ns["PIVOTS"] = PIVOTS
ns["build_mane"] = lambda p: None  # no mane
ns["build_arm"] = lambda p, s: None  # the Claw's organic arms are rebuilt as arm_l / arm_r


def build_arm_part(p, s):
    """Organic upper arm, violet forearm, armoured fist and three short claws (no machine claw arm)."""
    X = lambda x, y, z: V(s * x, y, z)
    up = spline([(0.34, -0.04, 1.36, 0.064), (0.375, -0.03, 1.24, 0.072), (0.395, -0.01, 1.10, 0.060),
                 (0.40, 0.01, 1.00, 0.050)], 8)
    tube(p, [X(*q[:3]) for q in up], [float(q[3]) for q in up], "skin", n=12, up=(0, 1, 0))
    tube(p, [X(0.34, -0.04, 1.37), X(0.365, -0.035, 1.31)], [(0.082, 0.080), (0.090, 0.086)], "armor_dark", n=12,
         e=3.0, bevel=0.006)  # pauldron cuff at the shoulder joint
    fore = [X(0.40, 0.01, 1.02), X(0.40, 0.06, 0.93), X(0.395, 0.13, 0.84), X(0.39, 0.19, 0.765)]
    tube(p, fore, [(0.050, 0.050), (0.074, 0.070), (0.072, 0.068), (0.052, 0.050)], "armor", n=12, e=2.8, bevel=0.006)
    tube(p, [X(0.39, 0.165, 0.800), X(0.39, 0.195, 0.762)], [(0.062, 0.058)] * 2, "armor_dark", n=12, e=2.8,
         bevel=0.003)
    stud(p, X(0.455, 0.07, 0.93), (s, 0.2, 0), 0.026, h=0.018, n=8)
    tube(p, [X(0.39, 0.19, 0.765), X(0.385, 0.235, 0.705), X(0.385, 0.275, 0.665)],
         [(0.050, 0.044), (0.060, 0.050), (0.046, 0.036)], "armor_dark", n=12, e=3.4, bevel=0.004)
    for o, ln in ((-0.040, 0.085), (0.0, 0.105), (0.040, 0.085)):
        root = X(0.385 + o * s, 0.275, 0.675)
        path = spline([tuple(root), tuple(root + V(s * o * 0.25, 0.06, -0.055)),
                       tuple(root + V(s * o * 0.45, 0.07 + ln, -0.05 - ln * 0.9))], 7)
        radii = [(0.014 * f, 0.026 * f) for f in (1.0, 1.0, 0.9, 0.72, 0.5, 0.28, 0.04)]
        tube(p, path, radii, "teal", n=6, e=1.6, up=(0, 1, 0.5), tips=[i / 6 for i in range(7)])


def build_bottle(p, s):
    """Tall upright pressure bottle: amber tank with a domed top, dark straps, metal valve. Pivot at its base."""
    base = PIVOTS["bottle_" + ("l" if s < 0 else "r")]
    ax = lambda z: V(base.x, base.y, base.z + z)
    prof = [(0.000, 0.038), (0.012, 0.062), (0.040, 0.076), (0.12, 0.081), (0.45, 0.083), (0.74, 0.081),
            (0.85, 0.074), (0.915, 0.056), (0.955, 0.034), (0.975, 0.016)]
    n = 16
    rings = [[ax(z) + V(u, v, 0) for u, v in superellipse(n, r, r, 2.0)] for z, r in prof]
    loft(p, rings, "amber", bevel=0.0)
    for z, r in ((0.10, 0.092), (0.66, 0.092)):  # straps
        tube(p, [ax(z - 0.026), ax(z + 0.026)], [(r, r)] * 2, "armor_dark", n=12, e=2.0, bevel=0.004)
    cyl(p, ax(0.965), ax(1.030), 0.020, "metal", n=10)  # valve stem
    cyl(p, ax(1.000), ax(1.020), 0.040, "bronze", n=12, bevel=0.0)  # valve wheel
    # mounting block that bolts the bottle to the back
    tube(p, [ax(-0.03), ax(0.06)], [(0.058, 0.058), (0.062, 0.062)], "metal", n=12, e=2.4, bevel=0.004)


def slim(part, kx):
    part.verts = [Vector((v.x * kx, v.y, v.z)) for v in part.verts]


def make_all():
    parts = {n: Part(n) for n in PIVOTS}
    ns["build_body"](parts["body"])
    for s in (-1, 1):  # regulator rails from the spine to each bottle
        cyl(parts["body"], V(0, -0.235, 1.00), V(s * 0.125, -0.265, 1.00), 0.016, "metal", n=8)
    slim(parts["body"], KX_BODY)
    ns["build_head"](parts["head"])
    ns["build_mask"](parts["head"])
    slim(parts["head"], KX_HEAD)
    for suffix, s in (("l", -1), ("r", 1)):
        build_arm_part(parts["arm_" + suffix], s)
        ns["build_leg"](parts["leg_" + suffix], s)
        slim(parts["leg_" + suffix], KX_LEG)
        build_bottle(parts["bottle_" + suffix], s)
    return parts


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = [ns["paint_material"](n) for n in IDS]
    parts = make_all()
    objs = [ns["make_object"](parts[n], mats) for n in PIVOTS]
    by_name = {o.name: o for o in objs}
    bpy.context.view_layer.update()
    for child, parent in PARENT.items():
        c, par = by_name[child], by_name[parent]
        c.parent = par
        c.matrix_parent_inverse = Matrix.Identity(4)
        c.location = (PIVOTS[child] - PIVOTS[parent]) * SCALE
    bpy.context.view_layer.update()

    total, quads, faces, ngons, open_edges = 0, 0, 0, 0, 0
    amber_i = IDS.index("amber")
    for o in objs:
        o.data.calc_loop_triangles()
        tris = len(o.data.loop_triangles)
        total += tris
        quads += sum(1 for f in o.data.polygons if len(f.vertices) == 4)
        faces += len(o.data.polygons)
        amber = sum(1 for f in o.data.polygons if f.material_index == amber_i)
        bm = bmesh.new()
        bm.from_mesh(o.data)
        ngons += sum(1 for f in bm.faces if len(f.verts) > 4)
        open_edges += sum(1 for e in bm.edges if not e.is_manifold)
        bm.free()
        print("PART %-9s tris=%5d faces=%5d amber_faces=%4d pivot(godot)=(%.2f, %.2f, %.2f)"
              % (o.name, tris, len(o.data.polygons), amber, PIVOTS[o.name].x * SCALE, PIVOTS[o.name].z * SCALE,
                 -PIVOTS[o.name].y * SCALE))
        assert (amber > 0) == o.name.startswith("bottle_"), "amber must be only on the bottles: " + o.name
    pts = [o.matrix_world @ v.co for o in objs for v in o.data.vertices]
    lo = [min(p[i] for p in pts) for i in range(3)]
    hi = [max(p[i] for p in pts) for i in range(3)]
    print("TOTAL hygiene ngons=%d non_manifold_edges=%d" % (ngons, open_edges))
    print("TOTAL tris=%d quads=%.1f%% size x=%.2f y=%.2f z=%.2f zmin=%.3f zmax=%.3f"
          % (total, 100 * quads / faces, hi[0] - lo[0], hi[1] - lo[1], hi[2] - lo[2], lo[2], hi[2]))

    nobake = "--nobake" in sys.argv or os.path.exists(os.path.join(ROOT, ".swarm", "nobake"))
    if nobake:
        for name, m in zip(IDS, mats):
            m.node_tree.nodes.clear()
            out = m.node_tree.nodes.new("ShaderNodeOutputMaterial")
            bsdf = m.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
            bsdf.inputs["Base Color"].default_value = ns["lin"](COLORS[name])
            m.node_tree.links.new(bsdf.outputs[0], out.inputs[0])
    else:
        ns["unwrap"](objs)
        albedo, normal, orm = ns["texture_set"](objs, mats)
        body_mat = ns["game_material"]("jackal_pouncer", albedo, normal, orm, False)
        bottle_mat = ns["game_material"]("jackal_bottle", albedo, normal, orm, True)
        for o in objs:
            glow = [f.material_index == amber_i for f in o.data.polygons]
            o.data.materials.clear()
            o.data.materials.append(body_mat)
            if any(glow):
                o.data.materials.append(bottle_mat)
            o.data.polygons.foreach_set("material_index", [int(g) for g in glow])
        for m in mats:
            bpy.data.materials.remove(m)

    blend, glb = ns["BLEND"], ns["GLB"]
    os.makedirs(os.path.dirname(blend), exist_ok=True)
    os.makedirs(os.path.dirname(glb), exist_ok=True)
    if not nobake:
        bpy.ops.wm.save_as_mainfile(filepath=blend, compress=True)
        bpy.ops.file.make_paths_relative()
        bpy.ops.wm.save_mainfile(compress=True)
    bpy.ops.export_scene.gltf(filepath=glb, export_format="GLB", export_yup=True, export_apply=True,
                              export_attributes=False)
    print("EXPORTED", glb, os.path.getsize(glb))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout)
    sys.stdout.flush()
    raise
