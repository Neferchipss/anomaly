"""Mesh helpers shared by the Blender steps: per-face `part` attribute, islands, bounds, saving a stage."""
import bpy
from collections import defaultdict
from mathutils import Vector


def vertex_parts(me):
    """vertex index -> sculpt part index (from the per-face int attribute `part` written by decimate.py)."""
    pa = me.attributes['part'].data
    vp = {}
    for p in me.polygons:
        for v in p.vertices:
            vp[v] = pa[p.index].value
    return vp


def islands(me):
    """Connected vertex islands (union-find over edges): {root: [vertex ids]}."""
    par = list(range(len(me.vertices)))

    def f(x):
        while par[x] != x:
            par[x] = par[par[x]]
            x = par[x]
        return x
    for e in me.edges:
        a, b = f(e.vertices[0]), f(e.vertices[1])
        if a != b:
            par[a] = b
    out = defaultdict(list)
    for v in me.vertices:
        out[f(v.index)].append(v.index)
    return out


def bounds(points):
    pts = list(points)
    return (Vector([min(p[i] for p in pts) for i in range(3)]), Vector([max(p[i] for p in pts) for i in range(3)]))


def tris(me):
    return sum(len(p.vertices) - 2 for p in me.polygons)


def body(cfg):
    return bpy.data.objects[cfg.sub('objects.body', cfg['name'])]


def rig(cfg):
    return bpy.data.objects.get(cfg.sub('objects.rig', cfg['name'] + '_rig'))


def save(cfg, stage):
    p = cfg.blend(stage)
    bpy.ops.wm.save_as_mainfile(filepath=p)
    print(f"[rig] saved {p}")
    return p


def purge():
    bpy.ops.outliner.orphans_purge(do_recursive=True)
