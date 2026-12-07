"""Wrap route, step 2 (hython): Houdini Topo Transfer, template -> target. Point order is kept.

    hython wrap_h22.py DIR [--landmarks lm.json] [--iterations 15] [--levels 3]
        [--rigid-start 1.0] [--rigid-end 0.001] [--nonlinear] [--constraints]

DIR holds template.obj + target.obj (wrap_prefit.py). Writes DIR/wrapped.obj.
lm.json: {"label": {"template": VERTEX_ID or [x,y,z], "target": [x,y,z]}, ...} - paired by label.
--nonlinear  Non Linear solver, for large pose gaps (T-pose vs arms down)
--constraints keep separate pieces (eyes, teeth, nails) rigid-ish (Enable Geometry Constraints)
Template must be manifold (clean it first); remove mouth interiors before wrapping.
"""
import hou, sys, os, json, time

a = sys.argv[1:]
D = os.path.abspath(a[0])
opt = {}
i = 1
while i < len(a):
    k = a[i].lstrip("-")
    if i + 1 < len(a) and not a[i + 1].startswith("--"):
        opt[k] = a[i + 1]; i += 2
    else:
        opt[k] = True; i += 1

t0 = time.time()
g = hou.node("/obj").createNode("geo", "wrap")
tpl = g.createNode("file", "template"); tpl.parm("file").set(os.path.join(D, "template.obj").replace("\\", "/"))
tgt = g.createNode("file", "target"); tgt.parm("file").set(os.path.join(D, "target.obj").replace("\\", "/"))
tt = g.createNode("topotransfer")
tt.setInput(0, tpl); tt.setInput(1, tgt)
tt.parm("iterations").set(int(opt.get("iterations", 15)))
tt.parm("reducedlevels").set(int(opt.get("levels", 3)))
tt.parm("rigidweights1").set(float(opt.get("rigid-start", 1.0)))
tt.parm("rigidweights2").set(float(opt.get("rigid-end", 0.001)))
if opt.get("nonlinear"):
    tt.parm("solvertype").set(1)
if opt.get("constraints"):
    tt.parm("enablegeometryconstraints").set(1)

if opt.get("landmarks"):
    lm = json.load(open(opt["landmarks"]))
    tpl_geo = tpl.geometry()
    def mk(name, pts):
        n = g.createNode("python", name)
        code = ("import json\nnode = hou.pwd(); geo = node.geometry()\n"
                "geo.addAttrib(hou.attribType.Point, 'landmark', '')\n"
                f"for lab, p in json.loads({json.dumps(json.dumps(pts))}):\n"
                "    pt = geo.createPoint(); pt.setPosition(p); pt.setAttribValue('landmark', lab)\n")
        n.parm("python").set(code)
        return n
    tp, gp = [], []
    for lab, d in lm.items():
        t = d["template"]
        if isinstance(t, int):
            t = list(tpl_geo.point(t).position())
        tp.append((lab, t)); gp.append((lab, d["target"]))
    tt.setInput(2, mk("tpl_lm", tp)); tt.setInput(3, mk("tgt_lm", gp))
    tt.parm("enablelandmarks").set(1); tt.parm("uselandmarklabels").set(1)
else:
    tt.parm("enablelandmarks").set(0)

geo = tt.geometry()
errs = tt.errors()
if errs:
    sys.exit("Topo Transfer error: " + "; ".join(errs))
n_in = len(tpl.geometry().points())
if len(geo.points()) != n_in:
    sys.exit(f"point count changed {n_in} -> {len(geo.points())}")
out = os.path.join(D, "wrapped.obj")
geo.saveToFile(out)
print(f"WRAP {len(geo.points())} points in {time.time() - t0:.0f}s ({'landmarks ' + str(len(lm)) if opt.get('landmarks') else 'no landmarks'}) -> {out}")
