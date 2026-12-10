# Step 2b, skeleton_score (Blender; called by unirig_skeleton.py, or by hand on any UniRig FBX).
# Imports a predicted skeleton, maps its joints into the working mesh's world space by matching the bounds of the
# mesh UniRig saw (unirig_input_bounds.json), and scores it. Lower is better:
#   |bones - expect_bones| * 3   + bones outside the body * 2   + bones under the floor * 2   + asymmetry (cm)
# "Outside" = 2+ of 7 samples along the bone not enclosed by the body (an axis ray misses). A heuristic: ALWAYS look at
# the X-ray renders of the kept skeleton too (bone_cleanup.py writes them).
# Run: blender -b <work>/<name>_unirig_input.blend --python tools/rig/steps/skeleton_score.py -- <character.json> <skel.fbx>
import bpy, json, os, sys
from mathutils import Vector
from mathutils.bvhtree import BVHTree
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg, meshparts as MP

cfg = rigcfg.load(); fbx = rigcfg.script_args()[1]
ob = MP.body(cfg)
B = json.load(open(cfg.work('unirig_input_bounds.json'))); mlo, mhi = Vector(B['lo']), Vector(B['hi'])
before = set(bpy.data.objects)
bpy.ops.import_scene.fbx(filepath=fbx)
new = [o for o in bpy.data.objects if o not in before]
sa = next(o for o in new if o.type == 'ARMATURE')
src = max([o for o in new if o.type == 'MESH'], key=lambda o: len(o.data.vertices))
lo, hi = MP.bounds([src.matrix_world @ v.co for v in src.data.vertices])
s = (mhi.x - mlo.x) / (hi.x - lo.x)
W = lambda p: ((sa.matrix_world @ p) - (lo + hi) / 2) * s + (mlo + mhi) / 2
bones = [dict(name=b.name, parent=b.parent.name if b.parent else None, head=list(W(b.head_local)), tail=list(W(b.tail_local)))
         for b in sa.data.bones]
for o in new: bpy.data.objects.remove(o, do_unlink=True)
dg = bpy.context.evaluated_depsgraph_get(); bvh = BVHTree.FromObject(ob, dg)


AXES = [Vector(v) for v in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))]


def enclosed(p):
    """True if a ray along every axis direction hits the body. Ray PARITY and nearest-face normals both fail on meshes
    of overlapping, inconsistently wound shells (the Jackal: every bone came out "outside"); enclosure doesn't."""
    return all(bvh.ray_cast(p, d)[0] is not None for d in AXES)


outside, under = [], []
for b in bones:
    h, t = Vector(b['head']), Vector(b['tail'])
    pts = [h.lerp(t, k / 6) for k in range(7)]
    if sum(not enclosed(p) for p in pts) >= 2: outside.append(b['name'])
    if min(h.z, t.z) < mlo.z - 0.01: under.append(b['name'])
# asymmetry: mirrored joint pairs (x -> -x) after pairing each joint with its nearest mirror
J = [Vector(b['head']) for b in bones] + [Vector(b['tail']) for b in bones]
asym = sum(min((Vector((-p.x, p.y, p.z)) - q).length for q in J) for p in J) / max(len(J), 1)
n = len(bones); exp = cfg.sub('skeleton.expect_bones', n)
score = abs(n - exp) * 3 + len(outside) * 2 + len(under) * 2 + asym * 100
seed = os.path.splitext(os.path.basename(fbx))[0].split('_')[-1]
json.dump(dict(fbx=fbx, n_bones=n, outside=outside, under_floor=under, asym_m=asym, score=score, bones=bones),
          open(cfg.work(f'skel_{seed}.json'), 'w'), indent=1)
print("SCORE", fbx, n, "outside", outside, "under", under, "asym", round(asym, 3), "->", round(score, 2))
