# Step 4b, skin_apply (Blender). Puts the predicted weights on our mesh and cleans them:
#   1. import skin_skintokens.glb, map its bone_N ids to our bones by joint position, transfer weights by nearest vertex
#      (3 neighbours, inverse distance) after matching bounds;
#   2. every hard-surface island (armour, gauntlets, pack, straps, mask, boots) goes 100 % to ONE bone: its dominant
#      bone, or the one the config forces (held weapon -> hand, pistons -> piston bones, pack -> chest). Rigid parts
#      that share weights between two bones BEND like rubber: that was the Jackal's "armour bending";
#   3. the held fist is 100 % hand, blended over a few cm before the wrist;
#   4. organic parts (skin, body sculpt) keep the predicted weights, smoothed; every vertex limited to 4 bones, normalised.
# Blender's own automatic weights fail on part-built meshes ("Bone Heat Weighting: failed to find solution for one or
# more bones": many separate shells) - don't fall back to them.
# Run: blender -b <work>/<name>_skeleton.blend --python tools/rig/steps/skin_apply.py -- <character.json>
# Out: <name>_skinned.blend
import bpy, json, os, sys
from collections import defaultdict
from mathutils import Vector
from mathutils.kdtree import KDTree
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg, meshparts as MP

cfg = rigcfg.load(); S = cfg['skin']
ob = MP.body(cfg); arm = MP.rig(cfg); me = ob.data
deform = [b.name for b in arm.data.bones if b.use_deform]
mylo, myhi = MP.bounds([v.co for v in me.vertices])
# ---- 1. transfer
before = set(bpy.data.objects)
bpy.ops.import_scene.gltf(filepath=cfg.work('skin_skintokens.glb'))
new = [o for o in bpy.data.objects if o not in before]
src = max([o for o in new if o.type == 'MESH'], key=lambda o: len(o.data.vertices))
svs = [src.matrix_world @ v.co for v in src.data.vertices]
lo, hi = MP.bounds(svs); s = (myhi.x - mylo.x) / (hi.x - lo.x)
M = lambda p: (p - (lo + hi) / 2) * s + (mylo + myhi) / 2
kd = KDTree(len(svs))
for i, p in enumerate(svs): kd.insert(M(p), i)
kd.balance()
gname = {g.index: g.name for g in src.vertex_groups}
sarm = [o for o in new if o.type == 'ARMATURE']
if sarm and any(n.startswith('bone_') for n in gname.values()):
    sa = sarm[0]; ren = {}
    for b in sa.data.bones:
        h, t = M(sa.matrix_world @ b.head_local), M(sa.matrix_world @ b.tail_local)
        ren[b.name] = min(arm.data.bones, key=lambda mb: (mb.head_local - h).length + (mb.tail_local - t).length).name
    gname = {k: ren.get(v, v) for k, v in gname.items()}
sw = [{} for _ in svs]
for v in src.data.vertices:
    for g in v.groups:
        if g.weight > 1e-4: sw[v.index][gname[g.group]] = g.weight
W = []
for v in me.vertices:
    acc = {}
    for co, idx, d in kd.find_n(v.co, 3):
        for n, x in sw[idx].items(): acc[n] = acc.get(n, 0) + x / (d + 1e-4)
    tot = sum(acc.values()) or 1
    W.append({n: x / tot for n, x in acc.items() if n in deform})
for o in new: bpy.data.objects.remove(o, do_unlink=True)
# ---- 2. rigid islands
vpart = MP.vertex_parts(me)
ORGANIC = cfg.part_ids(S.get('organic_parts'))
TO_BONE = {pid: bone for bone, parts in S.get('rigid_to_bone', {}).items() for pid in cfg.part_ids(parts)}
TO_SIDE = {pid: bone for bone, parts in S.get('rigid_to_side_bone', {}).items() for pid in cfg.part_ids(parts)}
nrig = 0; isl = MP.islands(me)
for vids in isl.values():
    part = vpart.get(vids[0], -1)
    if part in ORGANIC: continue
    avg = defaultdict(float)
    for i in vids:
        for n, w in W[i].items(): avg[n] += w
    if not avg: continue
    xs = sum(me.vertices[i].co.x for i in vids) / len(vids); sd = 'L' if xs < 0 else 'R'
    if part in TO_BONE: bone = TO_BONE[part]
    elif part in TO_SIDE and abs(xs) > S.get('side_min_abs_x', 0.0): bone = f"{TO_SIDE[part]}_{sd}"
    else: bone = max(avg, key=avg.get)
    for i in vids: W[i] = {bone: 1.0}
    nrig += 1
print("rigid islands", nrig, "of", len(isl))
# ---- 3. the fist is one rigid unit with the hand (and the held weapon)
FIST = set(); fs = S.get('fist'); LMp = cfg.work('landmarks.json')
if fs and os.path.exists(LMp):
    LM = json.load(open(LMp)); fist_part = cfg.part_ids([fs['part']])
    for i, v in enumerate(me.vertices):
        if vpart.get(i) not in fist_part: continue
        sd = 'L' if v.co.x < 0 else 'R'; Wp = Vector(LM[sd]['W']); t = (v.co - Wp).dot(Vector(LM[sd]['D']))
        if (v.co - Wp).length < fs['radius'] and t > fs['start_m']:
            a = min(1.0, (t - fs['start_m']) / fs['blend_m'])
            w = {k: x * (1 - a) for k, x in W[i].items() if k != f'hand_{sd}'}
            w[f'hand_{sd}'] = W[i].get(f'hand_{sd}', 0) * (1 - a) + a; W[i] = w
            if a >= 1.0: FIST.add(i)
    print("fist rigid verts", len(FIST))
# ---- 4. write, smooth organic only, limit, normalise
ob.vertex_groups.clear()
for b in deform: ob.vertex_groups.new(name=b)
for i, w in enumerate(W):
    for n, x in w.items(): ob.vertex_groups[n].add([i], x, 'REPLACE')
org = {i for i in range(len(me.vertices)) if vpart.get(i) in ORGANIC and i not in FIST}
for v in me.vertices: v.select = v.index in org
bpy.context.view_layer.objects.active = ob
for o in bpy.data.objects: o.select_set(o == ob)
bpy.ops.object.mode_set(mode='WEIGHT_PAINT')
me.use_paint_mask_vertex = True
bpy.ops.object.vertex_group_smooth(group_select_mode='ALL', factor=S.get('smooth_factor', 0.5), repeat=S.get('smooth_repeat', 3))
me.use_paint_mask_vertex = False
bpy.ops.object.vertex_group_limit_total(group_select_mode='ALL', limit=S.get('limit', 4))
bpy.ops.object.vertex_group_normalize_all(lock_active=False)
bpy.ops.object.mode_set(mode='OBJECT')
for v in me.vertices: v.select = False
ob.parent = arm
if 'Armature' not in ob.modifiers: ob.modifiers.new('Armature', 'ARMATURE').object = arm
MP.purge(); MP.save(cfg, 'skinned')
