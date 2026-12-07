"""Stage 6b: UE static-mesh collision as UCX_<Mesh>_NN convex hulls in the same .blend.

    blender -b --factory-startup -P collision.py -- MESH[::OBJ] --out FILE.blend
        [--method parts|coacd|box] [--name RENDER_MESH_NAME] [--into]   (--into: open the whole
        .blend and save it with the hulls added, so export_ue.py --with-collision finds them) [--threshold 0.05] [--max-hulls 16]

parts  one convex hull per loose part (fast, no dependencies; good for kitbash/props)
coacd  CoACD convex decomposition via the system python (`pip install coacd`): fewer, more faithful
       hulls than V-HACD, 10-100x slower, slightly inflated. --threshold = concavity (lower = more hulls)
box    one UBX_ box
UE rules: hulls convex and non-intersecting, named UCX_<RenderMeshName>_## and exported in the SAME
FBX; only the first mesh of a multi-mesh FBX gets collision. Characters use a Physics Asset instead.
(UCX import broke under Interchange in 5.5 - UE-248981; legacy importer: Interchange.FeatureFlags.Import.FBX 0)
"""
import bpy, bmesh, os, sys, subprocess, json, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib
import numpy as np

kw = _lib.kwargs({"method": "parts", "threshold": "0.05", "max_hulls": "16"})
spec = _lib.args()[0]
f_, o_ = _lib.split_spec(spec)
if kw.get("into") and f_.lower().endswith(".blend"):   # keep everything: hulls land next to the LODs
    bpy.ops.wm.open_mainfile(filepath=os.path.abspath(f_)); ob = bpy.data.objects[o_]
else:
    _lib.clear_scene(); ob = _lib.load(spec)
name = kw.get("name") or ob.name.split("_LOD")[0]   # UE pairs UCX_<RenderMeshName>_NN
W = np.array(ob.matrix_world)
co = np.array([v.co for v in ob.data.vertices]) @ W[:3, :3].T + W[:3, 3]
hulls = []

def add_hull(points, i, prefix="UCX"):
    me = bpy.data.meshes.new(f"{prefix}_{name}_{i:02d}")
    bm = bmesh.new()
    for p in points: bm.verts.new(p)
    bmesh.ops.convex_hull(bm, input=bm.verts)
    bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(me.name, me); bpy.context.scene.collection.objects.link(o)
    hulls.append(o)

if kw["method"] == "box":
    lo, hi = co.min(0), co.max(0)
    add_hull([[x, y, z] for x in (lo[0], hi[0]) for y in (lo[1], hi[1]) for z in (lo[2], hi[2])], 0, "UBX")
elif kw["method"] == "coacd":
    tmp = tempfile.mkdtemp()
    tris = [list(p.vertices) for p in ob.data.polygons]
    np.save(os.path.join(tmp, "v.npy"), co)
    json.dump(tris, open(os.path.join(tmp, "f.json"), "w"))
    code = ("import coacd, numpy as np, json, sys\n"
            f"v = np.load(r'{tmp}/v.npy'); f = json.load(open(r'{tmp}/f.json'))\n"
            "tri = []\n"
            "for p in f:\n    tri += [[p[0], p[k], p[k+1]] for k in range(1, len(p)-1)]\n"
            f"parts = coacd.run_coacd(coacd.Mesh(v, np.array(tri)), threshold={float(kw['threshold'])}, max_convex_hull={int(kw['max_hulls'])})\n"
            f"json.dump([np.asarray(p[0]).tolist() for p in parts], open(r'{tmp}/out.json','w'))\n")
    r = subprocess.run(["python", "-I", "-c", code], capture_output=True, text=True)
    if r.returncode:
        sys.exit("CoACD failed (pip install coacd?): " + r.stderr.strip()[-300:])
    for i, pts in enumerate(json.load(open(os.path.join(tmp, "out.json")))):
        add_hull(pts, i)
else:
    bm = bmesh.new(); bm.from_mesh(ob.data); bm.verts.ensure_lookup_table()
    lab = -np.ones(len(bm.verts), int); k = 0
    for v in bm.verts:
        if lab[v.index] >= 0: continue
        st = [v]; lab[v.index] = k
        while st:
            x = st.pop()
            for e in x.link_edges:
                y = e.other_vert(x)
                if lab[y.index] < 0: lab[y.index] = k; st.append(y)
        k += 1
    for i in range(k):
        add_hull(co[lab == i], i)
_lib.save_blend(kw["out"])
print(f"COLLISION {kw['method']}: {len(hulls)} hull(s) {[h.name for h in hulls[:4]]}{' ...' if len(hulls) > 4 else ''} -> {kw['out']}")
