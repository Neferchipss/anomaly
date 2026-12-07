"""Give a retopo the skeleton + skin weights of a rigged source (same pose, same space).

    blender -b --factory-startup -P skin_transfer.py -- RETOPO[::OBJ] RIGGED[::OBJ] --out FILE.blend
        [--max-influences 8] [--smooth 1]

Nearest-face-interpolated weights, then normalise, limit influences (8 for UE, 4 for glTF/mobile)
and an optional smoothing pass. The result is deformed by the source's armature, so grade.py can
run its joint and deformation checks with --reference RIGGED.
"""
import bpy, os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import _lib

kw = _lib.kwargs({"max_influences": "8", "smooth": "1"})
a = _lib.args()
_lib.clear_scene()
src = _lib.load(a[1])
arm = _lib.armature_of(src)
if not arm:
    sys.exit("source has no armature")
dst = _lib.load(a[0], join=True)
dst.matrix_world = src.matrix_world.copy() if dst.matrix_world.is_identity else dst.matrix_world
for g in src.vertex_groups:
    if g.name not in dst.vertex_groups:
        dst.vertex_groups.new(name=g.name)
_lib.select_only(dst)
m = dst.modifiers.new("dt", 'DATA_TRANSFER')
m.object = src
m.use_vert_data = True
m.data_types_verts = {'VGROUP_WEIGHTS'}
m.vert_mapping = 'POLYINTERP_NEAREST'
m.layers_vgroup_select_src = 'ALL'
m.layers_vgroup_select_dst = 'NAME'
bpy.ops.object.modifier_apply(modifier=m.name)
deform = {b.name for b in arm.data.bones if b.use_deform}
for g in list(dst.vertex_groups):
    if g.name not in deform:
        dst.vertex_groups.remove(g)
# weights as a matrix: fill gaps from neighbours, smooth, keep top-K, normalise (no paint-mode ops:
# those act on the selection only and silently skipped half of a mirrored QR result)
import numpy as np
me = dst.data; nv, ng = len(me.vertices), len(dst.vertex_groups)
Wt = np.zeros((nv, ng))
for v in me.vertices:
    for g in v.groups: Wt[v.index, g.group] = g.weight
nb = [[] for _ in range(nv)]
for e in me.edges:
    a_, b_ = e.vertices; nb[a_].append(b_); nb[b_].append(a_)
empty = Wt.sum(1) < 1e-6
print(f"after transfer: {int(empty.sum())} verts without weights")
for _ in range(200):
    if not empty.any(): break
    fill = [i for i in np.where(empty)[0] if any(not empty[j] for j in nb[i])]
    for i in fill:
        Wt[i] = np.mean([Wt[j] for j in nb[i] if not empty[j]], axis=0)
    empty[fill] = False
for _ in range(int(kw["smooth"])):
    Wt = 0.5 * Wt + 0.5 * np.array([Wt[n].mean(0) if n else Wt[i] for i, n in enumerate(nb)])
K = int(kw["max_influences"])
if ng > K:
    cut = np.sort(Wt, axis=1)[:, -K][:, None]
    Wt[Wt < cut] = 0
Wt[Wt < 1e-3] = 0
Wt /= np.maximum(Wt.sum(1, keepdims=True), 1e-12)
for g in dst.vertex_groups:
    g.remove(list(range(nv)))
    col = Wt[:, g.index]
    for i in np.nonzero(col)[0]:
        g.add([int(i)], float(col[i]), 'REPLACE')
# drop empty groups
used = set(np.nonzero(Wt.sum(0))[0].tolist())
for nm in [g.name for g in dst.vertex_groups if g.index not in used]:  # by name: removal reindexes
    dst.vertex_groups.remove(dst.vertex_groups[nm])
am = dst.modifiers.new("Armature", 'ARMATURE'); am.object = arm
bpy.data.objects.remove(src)
_lib.save_blend(kw["out"])
print(f"SKIN {dst.name}: {len(dst.vertex_groups)} groups from {arm.name} -> {kw['out']}")
