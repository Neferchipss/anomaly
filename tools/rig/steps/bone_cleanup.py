# Step 3, bone_cleanup (Blender). Turns the best UniRig prediction into a clean, named armature:
#   rename (skeleton.names), symmetrise L/R and put the spine on x = 0, connect the chains, rebuild the feet from
#   measured sole landmarks (UniRig's toes ended 10 cm under the floor), extend the head to the crown, fit the
#   forearm/hand to the prep hook's landmarks (held weapons), add extra bones (pistons, sockets), set rolls.
#   Then exports mesh + armature for the skin predictor.
# Run: blender -b <work>/<name>_decimated.blend --python tools/rig/steps/bone_cleanup.py -- <character.json>
# Out: <name>_skeleton.blend, rig_clean.glb / rig_clean.fbx. Check: X-ray render (rig_xray.png) - no bone leaves the body.
import bpy, json, math, os, sys
from mathutils import Vector
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg, meshparts as MP

cfg = rigcfg.load()
ob = MP.body(cfg); me = ob.data
vs = [v.co for v in me.vertices]
best = json.load(open(cfg.work('skeleton_best.json')))
NAMES = cfg.sub('skeleton.names', {})
P = {NAMES.get(b['name'], b['name']): [Vector(b['head']), Vector(b['tail'])] for b in best['bones']}
PARENT = {NAMES.get(b['name'], b['name']): NAMES.get(b['parent'], b['parent']) for b in best['bones']}
# ---- symmetrise: _L is the character's left (-X; it faces +Y), _R is +X
for n in list(P):
    if n.endswith('_L') and n[:-2] + '_R' in P:
        r = n[:-2] + '_R'
        for i in range(2):
            a, b = P[n][i], P[r][i]
            m = Vector(((b.x - a.x) / 2, (a.y + b.y) / 2, (a.z + b.z) / 2))
            P[r][i] = m.copy(); P[n][i] = Vector((-m.x, m.y, m.z))
    elif not n.endswith(('_L', '_R')):
        for i in range(2): P[n][i].x = 0.0
# ---- connect chains: each child's head = its parent's tail (spine, limbs)
TRUNK = ('hips', 'spine_01', 'spine_02', 'spine_03', 'neck', 'head')
for a, b in zip(TRUNK, TRUNK[1:]):                 # trunk: the parent's tail moves to the child's head
    if a in P and b in P: P[a][1] = P[b][0].copy()
for sd in 'LR':                                     # limbs: the child's head moves to the parent's tail
    for a, b in (('clavicle', 'upperarm'), ('upperarm', 'forearm'), ('forearm', 'hand'), ('thigh', 'shin'), ('shin', 'foot'), ('foot', 'toe')):
        if f'{a}_{sd}' in P and f'{b}_{sd}' in P: P[f'{b}_{sd}'][0] = P[f'{a}_{sd}'][1].copy()
# ---- head to the crown (UniRig stops at the jaw)
if cfg.sub('skeleton.head_tip') and 'head' in P: P['head'][1] = Vector(cfg.sub('skeleton.head_tip'))
# ---- feet from the sole: ankle, ball, toe tip (measured on the mesh, per side)
F = cfg.sub('skeleton.feet')
if F:
    for sd, sg in (('L', -1), ('R', 1)):
        fv = [v for v in vs if 0.0 < v.z < F['zmax'] and 0.05 < v.x * sg < 0.45]
        xm = sum(v.x for v in fv) / len(fv); ymax = max(v.y for v in fv); ymin = min(v.y for v in fv)
        ank = P[f'shin_{sd}'][1]
        ank.z = max(ank.z, F['ankle_min_z']); ank.y = ymin + F['ankle_frac'] * (ymax - ymin)
        ball = Vector((xm, ymin + F['ball_frac'] * (ymax - ymin), F['ball_z'])); tip = Vector((xm, ymax - 0.02, F['tip_z']))
        P[f'shin_{sd}'][1] = ank; P[f'foot_{sd}'] = [ank.copy(), ball]; P[f'toe_{sd}'] = [ball.copy(), tip]
# ---- held weapon: forearm ends at the skin wrist, the hand runs through the fist (landmarks from the prep hook)
LM = json.load(open(cfg.work('landmarks.json'))) if os.path.exists(cfg.work('landmarks.json')) else {}
if cfg.sub('skeleton.hand_from_landmarks') and LM:
    for sd in 'LR':
        P[f'forearm_{sd}'][1] = Vector(LM[sd]['W']); P[f'hand_{sd}'] = [Vector(LM[sd]['W']), Vector(LM[sd]['hand_tail'])]
for e in cfg.sub('skeleton.extra_bones', []):
    for sd in 'LR':
        lm = {k: Vector(v) for k, v in LM.get(sd, {}).items() if isinstance(v, list)}
        n = e['name'].format(s=sd); h = lm[e['head']]
        P[n] = [h.copy(), lm[e['tail']].copy() if 'tail' in e else h + Vector(e['tail_offset'])]
        PARENT[n] = e['parent'].format(s=sd)
# ---- armature
ad = bpy.data.armatures.new(cfg.sub('objects.rig')); arm = bpy.data.objects.new(cfg.sub('objects.rig'), ad)
bpy.data.collections['work'].objects.link(arm)
bpy.context.view_layer.objects.active = arm
for o in bpy.data.objects: o.select_set(o == arm)
bpy.ops.object.mode_set(mode='EDIT'); eb = ad.edit_bones
r = eb.new('root'); r.head = (0, 0, 0); r.tail = (0, 0.35, 0); r.use_deform = False
for n, (h, t) in P.items():
    b = eb.new(n); b.head, b.tail = h, t
for n in P:
    p = PARENT.get(n)
    p = p if p and p in eb else None
    eb[n].parent = eb[p] if p else eb['root']
    eb[n].use_connect = bool(p) and (eb[n].head - eb[p].tail).length < 1e-4 and n != 'hips'
nodeform = {e['name'].format(s=sd) for e in cfg.sub('skeleton.extra_bones', []) if e.get('deform') is False for sd in 'LR'}
for b in eb:
    if b.name == 'root': continue
    b.use_deform = b.name not in nodeform
    trunk = b.name.split('_')[0] in ('hips', 'spine', 'neck', 'head', 'thigh', 'shin')
    b.align_roll(Vector((0, 1, 0)) if trunk else Vector((0, 0, 1)))
for sd in 'LR':
    for n in ('clavicle', 'upperarm', 'forearm'):
        if f'{n}_{sd}' in eb: eb[f'{n}_{sd}'].align_roll(Vector((0, 1, 0)))
    if LM and f'hand_{sd}' in eb: eb[f'hand_{sd}'].align_roll(Vector(LM[sd]['B']))
if 'hips' in eb:                                   # hips: a short upward bone at the pelvis
    eb['hips'].tail = eb['hips'].head + Vector((0, 0, 0.1))
    for c in eb['hips'].children: c.use_connect = False
bpy.ops.object.mode_set(mode='OBJECT')
print("bones", [b.name for b in ad.bones])
# ---- X-ray check render (look at it: bones outside the body = fix the joints above, don't skin yet)
sc = bpy.context.scene; sc.render.engine = 'BLENDER_WORKBENCH'
sh = sc.display.shading; sh.light = 'FLAT'; sh.color_type = 'OBJECT'; sh.show_xray = True; sh.xray_alpha = 0.2
# armatures don't render: draw each deform bone as a thin red box so it shows through the X-ray body
import bmesh
bm = bmesh.new()
for b in ad.bones:
    if not b.use_deform: continue
    h, t = b.head_local, b.tail_local; d = (t - h); L = d.length
    if L < 1e-4: continue
    q = Vector((0, 0, 1)).rotation_difference(d.normalized())
    r = bmesh.ops.create_cone(bm, cap_ends=True, segments=6, radius1=0.018, radius2=0.006, depth=L)
    for v in r['verts']: v.co = h + q @ (v.co + Vector((0, 0, L / 2)))
sk = bpy.data.meshes.new('bones_vis'); bm.to_mesh(sk); bm.free()
skel = bpy.data.objects.new('bones_vis', sk); sc.collection.objects.link(skel); skel.color = (1, 0.1, 0.1, 1)
ob.color = (0.75, 0.72, 0.68, 1)
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); sc.collection.objects.link(cam); sc.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2.6
sc.render.resolution_x, sc.render.resolution_y = 900, 900
for vn, loc in (('front', (0, 6, 0.9)), ('side', (6, 0, 0.9))):
    cam.location = loc; cam.rotation_euler = (Vector((0, 0, 0.9)) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = cfg.work(f'rig_xray_{vn}.png'); bpy.ops.render.render(write_still=True)
bpy.data.objects.remove(skel); bpy.data.meshes.remove(sk)
bpy.data.objects.remove(cam)
# ---- export for the skin predictor (mesh parented to the armature, no animation)
ob.parent = arm
for o in bpy.data.objects: o.select_set(o in (ob, arm))
bpy.context.view_layer.objects.active = arm
bpy.ops.export_scene.fbx(filepath=cfg.work('rig_clean.fbx'), use_selection=True, add_leaf_bones=False, bake_anim=False, mesh_smooth_type='FACE')
bpy.ops.export_scene.gltf(filepath=cfg.work('rig_clean.glb'), use_selection=True, export_animations=False)
ob.parent = None
MP.save(cfg, 'skeleton')
