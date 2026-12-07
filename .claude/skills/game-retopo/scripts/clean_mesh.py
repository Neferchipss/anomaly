"""Stage 2b: fix the mechanical defects a remesher leaves (any candidate, before grading).

    blender -b --factory-startup -P clean_mesh.py -- MESH[::OBJ] --out FILE.blend [--name OBJ]

1. (--merge) weld coincident verts; dissolve zero-area faces / zero-length edges
2. non-manifold edges (3+ faces): drop the smallest extra faces, then fill the holes left
3. n-gons: triangulate (beauty) and re-join the triangles into quads where they pair up cleanly
4. loose verts/edges removed, normals made consistent
Houdini 22 Quad Remesh output typically needs this (yak: 4 n-gons, 4 non-manifold, 10 degenerate).
Does not touch 6-poles: those are a flow problem (guides/density/count), not a defect.
"""
import bpy, bmesh, os, sys, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib
import numpy as np

kw = _lib.kwargs({})
spec = _lib.args()[0]
_lib.clear_scene()
ob = _lib.load(spec)
if kw.get("name"):
    ob.name = ob.data.name = kw["name"]
bm = bmesh.new(); bm.from_mesh(ob.data)
co = np.array([v.co for v in bm.verts]); diag = float(np.linalg.norm(co.max(0) - co.min(0)))
log = {}
n0 = len(bm.verts)
if kw.get("merge"):   # opt-in: welding touching parts (horns on a head) creates bow-tie verts + flips
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=diag * 1e-6)
log["merged"] = n0 - len(bm.verts)
nf = len(bm.faces)
bmesh.ops.dissolve_degenerate(bm, dist=diag * 1e-5, edges=bm.edges)
tiny = [f for f in bm.faces if f.calc_area() < (diag * 1e-5) ** 2]
bmesh.ops.delete(bm, geom=tiny, context='FACES')
log["degenerate"] = nf - len(bm.faces)
# non-manifold: keep the two largest faces on each 3+ face edge
nm = [e for e in bm.edges if len(e.link_faces) > 2]
drop = set()
for e in nm:
    fs = sorted(e.link_faces, key=lambda f: -f.calc_area())
    drop.update(fs[2:])
bmesh.ops.delete(bm, geom=list(drop), context='FACES')
log["non_manifold_faces_dropped"] = len(drop)
if drop:
    r = bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=8)
    new = set(r["faces"])
    for f in new:   # orient each fill face to match its old neighbours (no global recalc)
        if any(not e.is_contiguous for e in f.edges if any(g not in new for g in e.link_faces)):
            f.normal_flip()
    bmesh.ops.triangulate(bm, faces=[f for f in new if f.is_valid and len(f.verts) > 4])
    log["holes_filled"] = len(new)
# n-gons -> tris -> quads
ng = [f for f in bm.faces if len(f.verts) > 4]
log["ngons"] = len(ng)
if ng:
    t = bmesh.ops.triangulate(bm, faces=ng, quad_method='BEAUTY', ngon_method='BEAUTY')
    bmesh.ops.join_triangles(bm, faces=t["faces"], angle_face_threshold=math.radians(40),
                             angle_shape_threshold=math.radians(40))
loose = [v for v in bm.verts if not v.link_faces]
bmesh.ops.delete(bm, geom=loose, context='VERTS')
bm.to_mesh(ob.data); bm.free(); ob.data.update()
bm = bmesh.new(); bm.from_mesh(ob.data)
log["flipped_left"] = sum(1 for e in bm.edges if e.is_manifold and not e.is_contiguous); bm.free()
for o in [o for o in bpy.data.objects if o is not ob]:
    bpy.data.objects.remove(o)
_lib.save_blend(kw["out"])
print("CLEAN " + ", ".join(f"{k} {v}" for k, v in log.items()) + f" -> {kw['out']}::{ob.name}")
