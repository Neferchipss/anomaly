"""Wrap route, step 3 (Blender): put the wrapped positions back on the template, keeping its UVs,
vertex groups, shape keys and materials (point order is identical after Topo Transfer).

    blender -b --factory-startup -P apply_positions.py -- TEMPLATE[::OBJ] WRAPPED.obj --out FILE.blend
        [--truth TRUTH[::OBJ]]   same-topology ground truth: prints mean/max vertex error (evals)

Shape keys keep their deltas relative to the new basis. The template's armature is dropped
(its rest pose no longer fits); re-skin with skin_transfer.py from a rig fitted to the target.
"""
import bpy, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib
import numpy as np

kw = _lib.kwargs({})
a = _lib.args()
_lib.clear_scene()
tpl = _lib.load(a[0])
before = set(bpy.data.objects)
bpy.ops.wm.obj_import(filepath=os.path.abspath(a[1]), forward_axis='Y', up_axis='Z')
wr = [o for o in bpy.data.objects if o not in before][0]
new = np.array([v.co for v in wr.data.vertices])
if len(new) != len(tpl.data.vertices):
    sys.exit(f"vertex count differs: template {len(tpl.data.vertices)} vs wrapped {len(new)}")
for m in list(tpl.modifiers):
    if m.type == 'ARMATURE': tpl.modifiers.remove(m)
tpl.parent = None
Winv = np.linalg.inv(np.array(tpl.matrix_world))
loc = new @ Winv[:3, :3].T + Winv[:3, 3]
keys = tpl.data.shape_keys
if keys:
    basis = np.array([v.co for v in keys.reference_key.data])
    for kb in keys.key_blocks:
        d = np.array([v.co for v in kb.data]) - basis
        kb.data.foreach_set("co", (loc + d).ravel())
tpl.data.vertices.foreach_set("co", loc.ravel())
tpl.data.update()
bpy.data.objects.remove(wr)
for o in [o for o in bpy.data.objects if o.type == 'ARMATURE']:
    bpy.data.objects.remove(o)
msg = ""
if kw.get("truth"):
    tr = _lib.load(kw["truth"])
    Wt = np.array(tr.matrix_world)
    tc = np.array([v.co for v in tr.data.vertices]) @ Wt[:3, :3].T + Wt[:3, 3]
    e = np.linalg.norm(new - tc, axis=1)
    h = tc[:, 2].max() - tc[:, 2].min()
    msg = f" | vs truth: mean {1000 * e.mean():.1f} mm, p95 {1000 * np.percentile(e, 95):.1f} mm, max {1000 * e.max():.1f} mm (height {h:.2f} m)"
    bpy.data.objects.remove(tr)
_lib.save_blend(kw["out"])
print(f"APPLIED {tpl.name}: {len(new)} verts{msg} -> {kw['out']}")
