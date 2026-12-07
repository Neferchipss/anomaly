"""Snap a retopo onto the target surface and relax it tangentially (Wrap's final "project" step).

    blender -b --factory-startup -P project_relax.py -- MESH[::OBJ] TARGET[::OBJ] --out FILE.blend
        [--iters 6] [--relax 0.5] [--max-move 0.05] [--keep-boundary]

Each iteration: tangential Laplacian relax (moves verts along the surface only, evening out quads
without shrinking), then snap to the nearest target surface point within --max-move metres
(a cap so a vert never jumps to the wrong limb). Point order, UVs, groups, shape-key deltas kept.
"""
import bpy, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

kw = _lib.kwargs({"iters": "6", "relax": "0.5", "max_move": "0.05"})
a = _lib.args()
_lib.clear_scene()
ob = _lib.load(a[0])
tg = _lib.load(a[1])
dg = bpy.context.evaluated_depsgraph_get()
bvh = BVHTree.FromObject(tg, dg)          # target in its local space; convert
Wt = np.array(tg.matrix_world); Wti = np.linalg.inv(Wt)
W = np.array(ob.matrix_world); Wi = np.linalg.inv(W)
me = ob.data
co = np.array([v.co for v in me.vertices]) @ W[:3, :3].T + W[:3, 3]
orig = co.copy()
nb = [[] for _ in range(len(co))]
for e in me.edges:
    i, j = e.vertices; nb[i].append(j); nb[j].append(i)
bnd = np.zeros(len(co), bool)
if kw.get("keep_boundary"):
    import bmesh
    bm = bmesh.new(); bm.from_mesh(me)
    for v in bm.verts:
        bnd[v.index] = v.is_boundary
cap = float(kw["max_move"]); lam = float(kw["relax"])


def snap(p):
    out = p.copy(); nrm = np.zeros_like(p)
    for i, x in enumerate(p):
        q = Wti[:3, :3] @ x + Wti[:3, 3]
        hit = bvh.find_nearest(Vector(q))
        if hit[0] is None: continue
        w = Wt[:3, :3] @ np.array(hit[0]) + Wt[:3, 3]
        n = Wt[:3, :3] @ np.array(hit[1]); n /= np.linalg.norm(n) + 1e-12
        nrm[i] = n
        if np.linalg.norm(w - orig[i]) <= cap:
            out[i] = w
    return out, nrm


for it in range(int(kw["iters"])):
    co, nrm = snap(co)
    avg = np.array([co[n].mean(0) if n else co[i] for i, n in enumerate(nb)])
    d = avg - co
    d -= (np.sum(d * nrm, axis=1))[:, None] * nrm   # tangential only
    d[bnd] = 0
    co = co + lam * d
co, _ = snap(co)
moved = np.linalg.norm(co - orig, axis=1)
loc = co @ Wi[:3, :3].T + Wi[:3, 3]
keys = me.shape_keys
if keys:
    basis = np.array([v.co for v in keys.reference_key.data])
    for kb in keys.key_blocks:
        dd = np.array([v.co for v in kb.data]) - basis
        kb.data.foreach_set("co", (loc + dd).ravel())
me.vertices.foreach_set("co", loc.ravel()); me.update()
bpy.data.objects.remove(tg)
_lib.save_blend(kw["out"])
print(f"PROJECT {ob.name}: {int(kw['iters'])} iters, moved mean {1000 * moved.mean():.1f} mm, max {1000 * moved.max():.1f} mm -> {kw['out']}")
