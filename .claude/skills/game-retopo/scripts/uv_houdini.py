"""Stage 3, candidate B: flatten + pack the mesh's EXISTING seams in Houdini 22 (UV Flatten 3.0 ABF,
UV Layout 3.0), headless. Same seams as candidate A (uv_seams_parts.py / uv_unwrap.py), different
solver + packer; grade both and let pick.py choose.

    blender -b --factory-startup -P uv_houdini.py -- MESH[::OBJ] --out FILE.blend
        [--tex 2048] [--pad 8] [--method abf|scp] [--rotate none|90] [--hython PATH]

Blender writes the mesh (OBJ, vertex order kept) + its seam edges (JSON); hython runs
File -> seam group -> UV Flatten -> UV Layout (search resolution = texture size, so padding is in
texture pixels) and writes per-corner UVs; Blender puts them back on the original loops (UVs,
weights, uv_weight / uv_part attributes all kept). Layout keeps island scale from Flatten (no
re-weighting): run with a mesh that already has uv_weight if you want density weights applied
(islands are scaled by it before packing).
"""
import bpy, os, sys, json, subprocess, tempfile, glob
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib, _uvlib
import numpy as np

kw = _lib.kwargs({"tex": "2048", "pad": "8", "method": "abf", "rotate": "90"})
spec = _lib.args()[0]
hy = kw.get("hython") or os.environ.get("HYTHON") or (sorted(glob.glob(
    r"C:\Program Files\Side Effects Software\Houdini *\bin\hython.exe")) or [None])[-1]
if not hy: sys.exit("hython not found: pass --hython")
_lib.clear_scene()
ob = _lib.load(spec)
me = ob.data
tmp = tempfile.mkdtemp(prefix="uvh_")
_lib.select_only(ob)
for m in list(ob.modifiers): ob.modifiers.remove(m)
bpy.ops.wm.obj_export(filepath=os.path.join(tmp, "in.obj"), export_selected_objects=True, apply_modifiers=False,
                      export_uv=False, export_normals=False, export_materials=False, forward_axis='Y', up_axis='Z')
seams = [list(e.vertices) for e in me.edges if e.use_seam]
json.dump(seams, open(os.path.join(tmp, "seams.json"), "w"))
HS = r'''
import hou, json, sys
tmp, tex, pad, method, rot = sys.argv[1], int(sys.argv[2]), int(sys.argv[3]), sys.argv[4], sys.argv[5]
g = hou.node("/obj").createNode("geo")
f = g.createNode("file"); f.parm("file").set(tmp + "/in.obj")
py = g.createNode("python"); py.setInput(0, f)
py.parm("python").set("""import json
node = hou.pwd(); geo = node.geometry()
grp = geo.createEdgeGroup("seams")
pts = geo.points()
es = []
for a, b in json.load(open(r'%s/seams.json')):
    e = geo.findEdge(pts[a], pts[b])
    if e is not None: es.append(e)
grp.add(es)
""" % tmp)
fl = g.createNode("uvflatten::3.0"); fl.setInput(0, py)
fl.parm("method").set(1 if method == "abf" else 0); fl.parm("seamgroup").set("seams")
lay = g.createNode("uvlayout::3.0"); lay.setInput(0, fl)
lay.parm("resolution").set(5); lay.parm("customresolution").set(tex)       # 'custom'
lay.parm("padding").set(pad)
lay.parm("rotstep").set(0 if rot == "none" else 2)                        # none | PI2 (90 deg)
lay.parm("axisalignislands").set(1)
geo = lay.geometry()
if lay.errors() or fl.errors(): sys.exit("houdini: " + "; ".join(fl.errors() + lay.errors()))
uv = geo.findVertexAttrib("uv")
out = [[[v.point().number(), v.attribValue(uv)[0], v.attribValue(uv)[1]] for v in p.vertices()] for p in geo.prims()]
json.dump(out, open(tmp + "/uv.json", "w"))
print("HOU", len(out), "prims")
'''
open(os.path.join(tmp, "h.py"), "w").write(HS)
r = subprocess.run([hy, os.path.join(tmp, "h.py"), tmp.replace("\\", "/"), kw["tex"], kw["pad"], kw["method"], kw["rotate"]],
                   capture_output=True, text=True)
if r.returncode or not os.path.exists(os.path.join(tmp, "uv.json")):
    sys.exit("hython failed: " + (r.stderr or r.stdout).strip()[-400:])
prims = json.load(open(os.path.join(tmp, "uv.json")))
if len(prims) != len(me.polygons):
    sys.exit(f"face count changed {len(me.polygons)} -> {len(prims)}")
if not me.uv_layers: me.uv_layers.new(name="UVMap")
uvd = me.uv_layers.active.data
miss = 0
for p, pr in zip(me.polygons, prims):
    lut = {pt: (u, v) for pt, u, v in pr}
    for li in p.loop_indices:
        x = lut.get(me.loops[li].vertex_index)
        if x is None: miss += 1; continue
        uvd[li].uv = x
# Houdini winds polygons the other way: islands can come back mirrored. Un-mirror any island
# whose signed UV area is negative (u -> 2*cx - u, in place, bbox unchanged).
import uvqa
me.calc_loop_triangles()
uv = np.array([d.uv for d in uvd])
tl = np.array([t.loops for t in me.loop_triangles]); tv = np.array([t.vertices for t in me.loop_triangles])
isl = uvqa._islands(tv, tl, uv)
U = uv[tl]
A2 = 0.5 * ((U[:, 1, 0] - U[:, 0, 0]) * (U[:, 2, 1] - U[:, 0, 1]) - (U[:, 2, 0] - U[:, 0, 0]) * (U[:, 1, 1] - U[:, 0, 1]))
nfix = 0
for k in np.unique(isl):
    m = isl == k
    if A2[m].sum() < 0:
        loops = np.unique(tl[m]); cx = 0.5 * (uv[loops, 0].min() + uv[loops, 0].max())
        uv[loops, 0] = 2 * cx - uv[loops, 0]; nfix += 1
uvd.foreach_set("uv", uv.ravel())
_lib.save_blend(kw["out"])
print(f"UVHOU ({nfix} mirrored islands fixed) {ob.name}: {len(seams)} seam edges, flatten {kw['method']}, layout @ {kw['tex']} pad {kw['pad']} px"
      f"{', ' + str(miss) + ' corners unmatched' if miss else ''} -> {kw['out']}")
