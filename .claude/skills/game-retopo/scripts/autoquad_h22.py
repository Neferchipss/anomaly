"""Stage 2 (auto-quad, candidate B): Houdini 22 Quad Remesh SOP, headless (no extra licence).

    hython autoquad_h22.py IN.obj OUT.obj [--quads 12000] [--sym x] [--adapt 0.5]
        [--preremesh 0.01]   Remesh SOP first at this edge length (m): even triangles; the SOP's
                             quality depends on input triangle quality (SideFX)
        [--decimate]         let the SOP decimate dense input itself (default on)

Export the input with to_obj.py (Blender) and read OUT.obj back with any Blender script
(FILE.obj works as a mesh spec). Symmetry mirrors across the plane through the origin.
"""
import hou, sys, os, time

a = sys.argv[1:]
IN, OUT = os.path.abspath(a[0]), os.path.abspath(a[1])
opt, i = {}, 2
while i < len(a):
    k = a[i].lstrip("-")
    if i + 1 < len(a) and not a[i + 1].startswith("--"):
        opt[k] = a[i + 1]; i += 2
    else:
        opt[k] = True; i += 1
t0 = time.time()
g = hou.node("/obj").createNode("geo", "aq")
f = g.createNode("file"); f.parm("file").set(IN.replace("\\", "/"))
src = f
if opt.get("preremesh"):
    rm = g.createNode("remesh::2.0"); rm.setInput(0, f)
    for p in ("targetsize", "targetedgelength"):
        if rm.parm(p): rm.parm(p).set(float(opt["preremesh"])); break
    src = rm
q = g.createNode("quadremesh"); q.setInput(0, src)
q.parm("targetquadcount").set(int(opt.get("quads", 12000)))
q.parm("adaptivityweight").set(float(opt.get("adapt", 0.5)))
for ax in str(opt.get("sym", "")).lower():
    if ax in "xyz": q.parm(ax + "axis").set(1)
geo = q.geometry()
if q.errors():
    sys.exit("Quad Remesh error: " + "; ".join(q.errors()))
prims = geo.prims()
nq = sum(1 for p in prims if len(p.vertices()) == 4)
geo.saveToFile(OUT)
print(f"H22QR {len(prims)} faces ({nq} quads) in {time.time() - t0:.0f}s -> {OUT}")
