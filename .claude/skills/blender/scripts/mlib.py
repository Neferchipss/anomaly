"""Shared helpers for modeling verification scripts (Blender 5.1, also written to run on 4.2+).
Import with: sys.path.insert(0, os.path.dirname(__file__)); import mlib
"""
import bpy, bmesh, math, os
from mathutils import Vector, Matrix, kdtree

V = bpy.app.version


def clean_scene():
    for ob in list(bpy.data.objects):
        bpy.data.objects.remove(ob, do_unlink=True)
    for coll in (bpy.data.meshes, bpy.data.curves, bpy.data.cameras, bpy.data.lights, bpy.data.materials):
        for d in list(coll):
            if d.users == 0:
                coll.remove(d)


def obj_from_bmesh(name, bm, collection=None, free=True):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    if free:
        bm.free()
    ob = bpy.data.objects.new(name, me)
    (collection or bpy.context.scene.collection).objects.link(ob)
    return ob


def evaluated_mesh_copy(ob):
    """Return a temporary bmesh of the evaluated (modifiers applied) object in object space."""
    dg = bpy.context.evaluated_depsgraph_get()
    ev = ob.evaluated_get(dg)
    me = ev.to_mesh()
    bm = bmesh.new()
    bm.from_mesh(me)
    ev.to_mesh_clear()
    return bm


def mesh_report(ob, evaluated=True, merge_dist=1e-5, apply_world_scale=True):
    """Numeric health report. Works on evaluated geometry by default.
    Returns dict; 'problems' lists human-readable issues."""
    bm = evaluated_mesh_copy(ob) if evaluated else _bm_from(ob)
    if apply_world_scale:
        bm.transform(ob.matrix_world)  # so distances/areas are in world units
    bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table()
    r = {}
    r["verts"], r["edges"], r["faces"] = len(bm.verts), len(bm.edges), len(bm.faces)
    sides = [len(f.verts) for f in bm.faces]
    r["tris"] = sum(1 for s in sides if s == 3)
    r["quads"] = sum(1 for s in sides if s == 4)
    r["ngons"] = sum(1 for s in sides if s > 4)
    r["tri_count_game"] = sum(s - 2 for s in sides)
    r["non_manifold_edges"] = sum(1 for e in bm.edges if not e.is_manifold and not e.is_boundary and e.link_faces)
    r["boundary_edges"] = sum(1 for e in bm.edges if e.is_boundary)
    r["wire_edges"] = sum(1 for e in bm.edges if e.is_wire)
    r["loose_verts"] = sum(1 for v in bm.verts if not v.link_edges)
    r["zero_area_faces"] = sum(1 for f in bm.faces if f.calc_area() < 1e-10)
    r["zero_len_edges"] = sum(1 for e in bm.edges if e.calc_length() < 1e-7)
    # inconsistent winding: on a 2-face edge the two loops must run in opposite directions
    bad = 0
    for e in bm.edges:
        if len(e.link_loops) == 2:
            l1, l2 = e.link_loops
            if l1.vert == l2.vert:
                bad += 1
    r["flipped_winding_edges"] = bad
    # doubles
    kd = kdtree.KDTree(len(bm.verts))
    for i, v in enumerate(bm.verts):
        kd.insert(v.co, i)
    kd.balance()
    dup = 0
    for v in bm.verts:
        if len(kd.find_range(v.co, merge_dist)) > 1:
            dup += 1
    r["double_verts"] = dup
    # poles (interior verts with valence != 4) - only meaningful for quad meshes
    r["poles_3"] = sum(1 for v in bm.verts if not v.is_boundary and len(v.link_edges) == 3)
    r["poles_5plus"] = sum(1 for v in bm.verts if not v.is_boundary and len(v.link_edges) >= 5)
    # islands
    r["islands"] = _count_islands(bm)
    # signed volume (closed meshes): negative => normals point inward
    if r["boundary_edges"] == 0 and r["non_manifold_edges"] == 0 and bm.faces:
        r["volume"] = bm.calc_volume(signed=True)
    else:
        r["volume"] = None
    bm.free()
    # object level
    r["scale"] = tuple(round(s, 4) for s in ob.scale)
    r["negative_scale"] = ob.matrix_world.determinant() < 0
    r["dimensions"] = tuple(round(d, 4) for d in ob.dimensions)
    p = []
    if any(abs(s - 1) > 1e-4 for s in ob.scale): p.append(f"unapplied scale {r['scale']}")
    if r["negative_scale"]: p.append("negative scale (normals will flip on apply)")
    if r["non_manifold_edges"]: p.append(f"{r['non_manifold_edges']} non-manifold edges (>2 faces)")
    if r["boundary_edges"]: p.append(f"{r['boundary_edges']} open boundary edges")
    if r["wire_edges"]: p.append(f"{r['wire_edges']} wire edges")
    if r["loose_verts"]: p.append(f"{r['loose_verts']} loose verts")
    if r["zero_area_faces"]: p.append(f"{r['zero_area_faces']} zero-area faces")
    if r["double_verts"]: p.append(f"{r['double_verts']} overlapping verts")
    if r["flipped_winding_edges"]: p.append(f"{r['flipped_winding_edges']} edges with inconsistent winding")
    if r["volume"] is not None and r["volume"] < 0: p.append("normals point inward (negative volume)")
    r["problems"] = p
    return r


def _bm_from(ob):
    bm = bmesh.new()
    if ob.mode == 'EDIT':
        bm = bmesh.from_edit_mesh(ob.data).copy()
    else:
        bm.from_mesh(ob.data)
    return bm


def _count_islands(bm):
    seen = set(); n = 0
    for v in bm.verts:
        if v.index in seen:
            continue
        n += 1
        stack = [v]
        while stack:
            x = stack.pop()
            if x.index in seen:
                continue
            seen.add(x.index)
            stack.extend(e.other_vert(x) for e in x.link_edges)
    return n


def world_bbox(objs):
    dg = bpy.context.evaluated_depsgraph_get()
    mn = Vector((1e18,) * 3); mx = Vector((-1e18,) * 3)
    # NOTE: evaluated CURVE objects report a bogus (-1..1) bound_box in 5.1 background mode,
    # so measure real evaluated vertices instead (robust for curves, GN, text, etc.).
    for ob in objs:
        ev = ob.evaluated_get(dg)
        try:
            me = ev.to_mesh()
        except RuntimeError:
            continue
        mw = ob.matrix_world
        for v in me.vertices:
            w = mw @ v.co
            mn = Vector(map(min, mn, w)); mx = Vector(map(max, mx, w))
        ev.to_mesh_clear()
    return mn, mx


def render_views(objs, out_dir, prefix="view", res=512, views=("front", "right", "top", "persp"),
                 wire=False, engine="BLENDER_WORKBENCH", isolate=True):
    """Headless multi-angle preview with auto-framed ortho cameras (Workbench, ~0.1 s each).
    wire=True overlays a thin black Wireframe-modifier copy to show topology."""
    sc = bpy.context.scene
    objs = list(objs)
    # remember user settings so a live session is left untouched
    saved = dict(camera=sc.camera, engine=sc.render.engine, rx=sc.render.resolution_x, ry=sc.render.resolution_y,
                 pct=sc.render.resolution_percentage, fp=sc.render.filepath)
    mn, mx = world_bbox(objs)
    ctr = (mn + mx) / 2; size = max((mx - mn).length, 1e-3)
    cam_data = bpy.data.cameras.new("_preview_cam"); cam_data.type = 'ORTHO'
    cam_data.ortho_scale = size * 1.1; cam_data.clip_end = size * 20
    cam = bpy.data.objects.new("_preview_cam", cam_data); sc.collection.objects.link(cam)
    temp = [cam]
    if wire:
        for ob in objs:
            if ob.type != 'MESH':
                continue
            w = ob.copy(); w.name = "_wire_" + ob.name
            sc.collection.objects.link(w)
            m = w.modifiers.new("_wf", 'WIREFRAME'); m.thickness = size * 0.0015
            m.use_replace = True; m.use_even_offset = False
            w.color = (0, 0, 0, 1)
            temp.append(w)
    hidden = []
    if isolate:  # hide everything else from render so neighbours don't occlude the subject
        keep = set(objs) | set(temp)
        for o in sc.objects:
            if o not in keep and not o.hide_render:
                o.hide_render = True; hidden.append(o)
    sc.camera = cam
    sc.render.engine = engine
    sc.render.resolution_x = sc.render.resolution_y = res
    sc.render.resolution_percentage = 100
    if engine == "BLENDER_WORKBENCH":
        sh = sc.display.shading
        sh.light = 'STUDIO'; sh.color_type = 'OBJECT' if wire else 'MATERIAL'
        sh.show_cavity = True; sh.cavity_type = 'WORLD'
        sh.show_object_outline = True
        sh.show_specular_highlight = True
    dirs = {"front": Vector((0, -1, 0)), "back": Vector((0, 1, 0)), "right": Vector((1, 0, 0)),
            "left": Vector((-1, 0, 0)), "top": Vector((0, 0, 1)), "bottom": Vector((0, 0, -1)),
            "persp": Vector((1, -1.2, 0.8)).normalized(), "persp2": Vector((-1, 1.2, 0.6)).normalized()}
    paths = []
    for v in views:
        d = dirs[v]
        if v in ("top", "bottom"):
            d = d + Vector((0, -1e-4, 0))  # avoid gimbal with Z-up tracking
        cam.location = ctr + d * size * 3
        cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
        p = os.path.join(out_dir, f"{prefix}_{v}.png")
        sc.render.filepath = p
        bpy.ops.render.render(write_still=True)
        paths.append(p)
    for o in hidden:
        o.hide_render = False
    sc.camera = saved["camera"]; sc.render.engine = saved["engine"]
    sc.render.resolution_x, sc.render.resolution_y = saved["rx"], saved["ry"]
    sc.render.resolution_percentage = saved["pct"]; sc.render.filepath = saved["fp"]
    for t in temp:
        d = t.data
        bpy.data.objects.remove(t, do_unlink=True)
        if t is cam:
            bpy.data.cameras.remove(d)
    return paths


# ---- spatial-relationship checks (verified in m04) ----
from mathutils.bvhtree import BVHTree

def _bvh(ob, eps=0.0):
    bm = evaluated_mesh_copy(ob); bm.transform(ob.matrix_world)
    t = BVHTree.FromBMesh(bm, epsilon=eps); bm.free(); return t

def self_intersections(ob):
    """Face pairs that intersect inside one object (ignores pairs sharing a vertex). >0 => fused/overlapping parts."""
    bm = evaluated_mesh_copy(ob); bm.transform(ob.matrix_world); bm.faces.ensure_lookup_table()
    tree = BVHTree.FromBMesh(bm); n = 0
    for i, j in tree.overlap(tree):
        if i < j and not (set(bm.faces[i].verts) & set(bm.faces[j].verts)):
            n += 1
    bm.free(); return n

def objects_intersect(a, b, eps=0.0):
    """Number of intersecting face pairs between two objects (world space).
    eps>0 also counts faces that merely touch / lie within eps (face-on-face contact)."""
    return len(_bvh(a, eps).overlap(_bvh(b, eps)))

def gap_between(a, b):
    """Min distance between the surfaces of a and b, sampled at verts, edge midpoints and face centres
    of both (so face-on-face contact reads as ~0). ~0 = touching/embedded, >0 = floating gap."""
    def pts(ob):
        bm = evaluated_mesh_copy(ob); bm.transform(ob.matrix_world)
        p = [v.co.copy() for v in bm.verts] + [(e.verts[0].co + e.verts[1].co) / 2 for e in bm.edges]             + [f.calc_center_median() for f in bm.faces]
        bm.free(); return p
    ta, tb = _bvh(a), _bvh(b)
    d1 = min(ta.find_nearest(p)[3] for p in pts(b))
    d2 = min(tb.find_nearest(p)[3] for p in pts(a))
    return min(d1, d2)

def floating_parts(objs, tol=0.0005):
    """For an assembly: report parts that neither intersect nor touch (within tol) any other part."""
    objs = [o for o in objs if o.type in {'MESH', 'CURVE'}]
    out = []
    for o in objs:
        others = [x for x in objs if x is not o]
        if not others: break
        if not any(objects_intersect(o, x, eps=tol) or gap_between(x, o) <= tol for x in others):
            out.append((o.name, round(min(gap_between(x, o) for x in others), 4)))
    return out
