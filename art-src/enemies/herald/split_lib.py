"""Helpers for build_herald_higgsfield.py: import the Higgsfield source, fix scale/orientation, split loose pieces into parts."""
import bmesh
import bpy
from mathutils import Vector

SRC_HEIGHT = 1.0963  # source mesh height in its own units (about 1 unit across)
TARGET_HEIGHT = 3.5  # real-world metres
HIP_Z = 1.85         # metres, where the stilts join the body (same pivots as #443)


def import_source(path):
    bpy.ops.import_scene.gltf(filepath=path)
    for n in ("Cube", "Camera", "Light"):
        o = bpy.data.objects.get(n)
        if o is not None:
            bpy.data.objects.remove(o)
    obj = next(o for o in bpy.data.objects if o.type == "MESH")
    bpy.ops.object.select_all(action="DESELECT")
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    obj.parent = None
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return obj


def to_game_space(obj):
    """Scale to 3.5 m, feet on z = 0, centred on x/y, facing +Y (Blender; Godot -Z). Source faces -Y."""
    me = obj.data
    zs = [v.co.z for v in me.vertices]
    xs = [v.co.x for v in me.vertices]
    ys = [v.co.y for v in me.vertices]
    k = TARGET_HEIGHT / (max(zs) - min(zs))
    cx, cy, z0 = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2, min(zs)
    for v in me.vertices:
        # rotate 180 about Z (x, y -> -x, -y) so the face points +Y
        v.co = Vector((-(v.co.x - cx) * k, -(v.co.y - cy) * k, (v.co.z - z0) * k))
    me.update()
    return k


def components(me):
    """Loose pieces as lists of polygon indices (connected by shared vertices)."""
    parent = list(range(len(me.vertices)))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        return a

    for p in me.polygons:
        vs = p.vertices
        r = find(vs[0])
        for v in vs[1:]:
            rv = find(v)
            if rv != r:
                parent[rv] = r
    groups = {}
    for p in me.polygons:
        groups.setdefault(find(p.vertices[0]), []).append(p.index)
    return list(groups.values())


def split_by(obj, classify, names):
    """classify(centroid, bbox_min, bbox_max, face_count) -> part name; returns {name: object}. Loose pieces never get cut."""
    me = obj.data
    comps = components(me)
    assign = {}
    for faces in comps:
        pts = [me.vertices[i].co for fi in faces for i in me.polygons[fi].vertices]
        lo = Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts)))
        hi = Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts)))
        c = (lo + hi) / 2
        name = classify(c, lo, hi, len(faces))
        for fi in faces:
            assign[fi] = name
    parts = {}
    for name in names:
        bm = bmesh.new()
        bm.from_mesh(me)
        bm.faces.ensure_lookup_table()
        kill = [f for f in bm.faces if assign[f.index] != name]
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        nm = bpy.data.meshes.new(name)
        bm.to_mesh(nm)
        bm.free()
        for m in me.materials:
            nm.materials.append(m)
        o = bpy.data.objects.new(name, nm)
        bpy.context.scene.collection.objects.link(o)
        parts[name] = o
    return parts
