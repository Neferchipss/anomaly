# Herald rigid-part rig (task #958). Replaces pipeline steps decimate..controls for a mesh made of rigid parts:
# no UniRig / SkinTokens, every island of the sculpt goes 100 % to one bone (the Herald is segments + stiff tarpaulin).
#   blender -b art-src/enemies/herald/herald.blend --python tools/rig/characters/herald_rig.py -- tools/rig/characters/herald.json [debug]
# Out: <work>/herald_skinned.blend (rigid weights) and <work>/herald_controls.blend (leg IK with BACKWARD knees, the stilts
# are digitigrade). The pipeline's actions / render / sheets steps run from herald_controls.blend; export is herald_export.py.
import bpy, bmesh, math, os, sys, traceback
import numpy as np
from mathutils import Vector
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg

cfg = rigcfg.load()
DEBUG = 'debug' in rigcfg.script_args()
V = lambda *a: Vector(a)

# ---------------------------------------------------------------- skeleton (metres, Z up, faces +Y, feet at z = 0)
HIP_Y = 0.20
S = {}   # joint positions
S['root'] = (V(0, HIP_Y, 0.0), V(0, HIP_Y, 0.25), None)
BONES = {}
def bone(name, head, tail, parent=None, deform=True, connect=False):
    BONES[name] = (Vector(head), Vector(tail), parent, deform, connect)

bone('root', V(0, HIP_Y, 0), V(0, HIP_Y, 0.25), None, False)
bone('hips', V(0, HIP_Y, 1.45), V(0, HIP_Y, 1.80), 'root')
bone('spine_01', V(0, HIP_Y, 1.80), V(0, HIP_Y - 0.03, 2.18), 'hips', connect=True)
bone('spine_02', V(0, HIP_Y - 0.03, 2.18), V(0, HIP_Y - 0.08, 2.52), 'spine_01', connect=True)
bone('spine_03', V(0, HIP_Y - 0.08, 2.52), V(0, HIP_Y - 0.10, 2.72), 'spine_02', connect=True)   # chest, shoulders of the cape
bone('neck', V(0, HIP_Y - 0.10, 2.72), V(0, HIP_Y - 0.04, 2.84), 'spine_03', connect=True)
bone('head', V(0, HIP_Y - 0.04, 2.84), V(0, HIP_Y, 3.20), 'neck', connect=True)
bone('crown', V(0, 0.16, 3.04), V(0, 0.16, 3.50), 'head')            # horn hub (the model's pivot)
for sd, sg in (('L', -1), ('R', 1)):
    bone(f'clavicle_{sd}', V(0, HIP_Y - 0.08, 2.50), V(sg * 0.60, -0.02, 2.16), 'spine_03')
    bone(f'upperarm_{sd}', V(sg * 0.60, -0.02, 2.16), V(sg * 0.76, 0.02, 1.86), f'clavicle_{sd}', connect=True)
    bone(f'forearm_{sd}', V(sg * 0.76, 0.02, 1.86), V(sg * 0.78, 0.32, 1.60), f'upperarm_{sd}', connect=True)
    bone(f'hand_{sd}', V(sg * 0.78, 0.32, 1.60), V(sg * 0.78, 0.42, 1.38), f'forearm_{sd}', connect=True)
    kx = sg * 0.36
    bone(f'thigh_{sd}', V(kx, 0.30, 1.42), V(kx, -0.10, 0.88), 'hips')
    bone(f'shin_{sd}', V(kx, -0.10, 0.88), V(kx, 0.20, 0.12), f'thigh_{sd}', connect=True)
    bone(f'foot_{sd}', V(kx, 0.20, 0.12), V(kx, 0.50, 0.05), f'shin_{sd}', connect=True)
# stiff tarpaulin sections: rigid flaps hinged at the waist / shoulders
bone('tarp_front', V(0, 0.38, 1.50), V(0, 0.42, 0.70), 'hips')
bone('tarp_L', V(-0.30, 0.10, 1.50), V(-0.36, 0.12, 0.70), 'hips')
bone('tarp_R', V(0.30, 0.10, 1.50), V(0.36, 0.12, 0.70), 'hips')
bone('tarp_back', V(0, -0.40, 1.50), V(0, -0.44, 0.70), 'hips')
bone('cape_L', V(-0.30, -0.05, 2.60), V(-0.72, -0.05, 2.05), 'spine_03')
bone('cape_R', V(0.30, -0.05, 2.60), V(0.72, -0.05, 2.05), 'spine_03')

# ---------------------------------------------------------------- texture sampling (island classification + preview colours)
img = bpy.data.images['herald_albedo']
W, H = img.size
PIX = np.array(img.pixels[:], dtype=np.float32).reshape(H, W, 4)[:, :, :3]
def sample(uv):
    x = int(min(max(uv[0] % 1.0, 0), 0.9999) * W); y = int(min(max(uv[1] % 1.0, 0), 0.9999) * H)
    return PIX[y, x]

body = bpy.data.objects['body']; crown = bpy.data.objects['horn_crown']; broken = bpy.data.objects['horn_crown_broken']
stilts = {'L': bpy.data.objects['stilt_l'], 'R': bpy.data.objects['stilt_r']}
for o in (body, crown, broken, *stilts.values()):
    mw = o.matrix_world.copy(); o.parent = None; o.matrix_world = mw
    me = o.data; me.transform(mw); o.matrix_world = o.matrix_world.__class__.Identity(4)   # bake world transform
broken.matrix_world = broken.matrix_world.__class__.Identity(4)
# the broken crown was authored about the hub: put it where the crown is
for v in broken.data.vertices: v.co += V(0, 0.16, 3.04)

def islands_of(me):
    par = list(range(len(me.vertices)))
    def f(x):
        while par[x] != x: par[x] = par[par[x]]; x = par[x]
        return x
    for e in me.edges:
        a, b = f(e.vertices[0]), f(e.vertices[1])
        if a != b: par[a] = b
    out = {}
    for v in me.vertices: out.setdefault(f(v.index), []).append(v.index)
    return list(out.values())

def paint(o, imgname):
    """'Col' corner colours from the albedo (preview look + game reference); the textured material stays for the export."""
    pix = PIX if imgname == 'herald_albedo' else None
    me = o.data; uvl = me.uv_layers['UVMap'].data
    ca = me.color_attributes.new('Col', 'BYTE_COLOR', 'CORNER')
    for li, loop in enumerate(me.loops):
        c = sample(uvl[li].uv) if pix is not None else (0.86, 0.62, 0.12)
        ca.data[li].color = (float(c[0]) ** 2.2, float(c[1]) ** 2.2, float(c[2]) ** 2.2, 1.0)

# ---------------------------------------------------------------- classify the robe/body islands
def classify(c, lum, sat):
    x, y, z = c; ax = abs(x); sd = 'L' if x < 0 else 'R'
    light = lum > 0.40 and sat < 0.35
    if z > 2.62 and ax < 0.52: return 'head' if z > 2.74 else 'neck'
    if light:
        if z < 1.52:
            if y < -0.25: return 'tarp_back'
            if ax < 0.20: return 'tarp_front'
            return f'tarp_{sd}'
        if z > 2.05 and ax > 0.34: return f'cape_{sd}'
        if z > 2.05: return 'spine_03' if z > 2.38 else 'spine_02'
        return 'spine_01' if z < 1.80 else 'spine_02'
    # dark: metal, cables, mask-straps, hoses
    if ax > 0.50 and z < 2.40:
        if z > 1.88: return f'upperarm_{sd}'
        return f'forearm_{sd}'      # forearm + fist + the cables that hang from it are ONE rigid piece (hand_X carries the tell anchor only)
    if ax > 0.50: return f'clavicle_{sd}'
    if z < 1.78: return 'hips' if z < 1.55 else 'spine_01'
    if z < 2.20: return 'spine_01' if z < 1.95 else 'spine_02'
    return 'spine_03'

me = body.data; uvl = me.uv_layers['UVMap'].data
facecol = {}
for p in me.polygons:
    cs = np.mean([sample(uvl[li].uv) for li in p.loop_indices], axis=0)
    facecol[p.index] = cs
vfaces = {}
for p in me.polygons:
    for v in p.vertices: vfaces.setdefault(v, []).append(p.index)
stats = {}
for isl in islands_of(me):
    pts = [me.vertices[i].co for i in isl]
    c = sum(pts, Vector()) / len(pts)
    fs = {f for i in isl for f in vfaces.get(i, [])}
    if not fs: continue                      # loose vertices: weighted to the hips below
    cs = np.mean([facecol[f] for f in fs], axis=0)
    lum = float(0.2126 * cs[0] + 0.7152 * cs[1] + 0.0722 * cs[2]); mx, mn = float(cs.max()), float(cs.min())
    sat = (mx - mn) / mx if mx > 1e-4 else 0.0
    b = classify(c, lum, sat)
    g = body.vertex_groups.get(b) or body.vertex_groups.new(name=b)
    g.add(isl, 1.0, 'REPLACE')
    stats.setdefault(b, []).append(len(isl))
for b, n in sorted(stats.items()): print("BODY", b, "islands", len(n), "verts", sum(n))

# ---------------------------------------------------------------- stilts: thigh above the knee, shin below, blended over the knee band
KNEE_Z, BAND = 0.88, 0.07
for sd, o in stilts.items():
    gt = o.vertex_groups.new(name=f'thigh_{sd}'); gs = o.vertex_groups.new(name=f'shin_{sd}'); gf = o.vertex_groups.new(name=f'foot_{sd}')
    for v in o.data.vertices:
        z = v.co.z
        if z < 0.20 and v.co.y > -0.05 and False: pass
        t = min(max((z - (KNEE_Z - BAND)) / (2 * BAND), 0.0), 1.0)          # 0 below the band, 1 above
        if t > 0: gt.add([v.index], t, 'REPLACE')
        if t < 1:
            # the ankle plate (z < 0.20) rides the foot bone so it stays flat on the floor
            if z < 0.20: gf.add([v.index], 1.0 - t, 'REPLACE')
            else: gs.add([v.index], 1.0 - t, 'REPLACE')

# ---------------------------------------------------------------- join stilts into the body, paint, crown groups
bpy.ops.object.select_all(action='DESELECT')
for o in (body, *stilts.values()): o.select_set(True)
bpy.context.view_layer.objects.active = body
bpy.ops.object.join()
body = bpy.context.view_layer.objects.active
body.name = 'herald'; body.data.name = 'herald'
paint(body, 'herald_albedo')
for o in (crown, broken):
    o.vertex_groups.new(name='crown').add(list(range(len(o.data.vertices))), 1.0, 'REPLACE')
    paint(o, 'herald_horn_albedo')
    o.data.name = o.name

# ---------------------------------------------------------------- armature
ad = bpy.data.armatures.new('herald_rig'); arm = bpy.data.objects.new('herald_rig', ad)
bpy.context.scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode='EDIT')
for n, (h, t, par, dfm, con) in BONES.items():
    eb = ad.edit_bones.new(n); eb.head = h; eb.tail = t; eb.use_deform = dfm
    if abs((t - h).normalized().dot(Vector((0, 0, 1)))) < 0.999: eb.roll = 0.0
for n, (h, t, par, dfm, con) in BONES.items():
    if par: ad.edit_bones[n].parent = ad.edit_bones[par]; ad.edit_bones[n].use_connect = False
bpy.ops.object.mode_set(mode='OBJECT')
for o in (body, crown, broken):
    o.parent = arm
    for m in list(o.modifiers): o.modifiers.remove(m)
    md = o.modifiers.new('Armature', 'ARMATURE'); md.object = arm
body.name = 'herald'
# each vertex must have at least one deform group: unweighted vertices go to hips
bad = [v.index for v in body.data.vertices if not v.groups]
print("UNWEIGHTED", len(bad))
if bad: (body.vertex_groups.get('hips') or body.vertex_groups.new(name='hips')).add(bad, 1.0, 'REPLACE')
# groups that are not deform bones (none expected)
names = {b.name for b in ad.bones}
for o in (body, crown, broken):
    for g in o.vertex_groups:
        if g.name not in names: print("NO BONE FOR GROUP", o.name, g.name)

p = cfg.blend('skinned'); bpy.ops.wm.save_as_mainfile(filepath=p); print("[rig] saved", p)

# ---------------------------------------------------------------- controls: leg IK with backward knees
bpy.context.view_layer.objects.active = arm
for o in bpy.data.objects: o.select_set(o == arm)
bpy.ops.object.mode_set(mode='EDIT'); eb = ad.edit_bones
for sd in 'LR':
    f = eb[f'foot_{sd}']
    ik = eb.new(f'foot_ik_{sd}'); ik.head = f.head.copy(); ik.tail = f.tail.copy(); ik.roll = f.roll; ik.parent = eb['root']; ik.use_deform = False
    pole = eb.new(f'knee_pole_{sd}'); pole.head = eb[f'shin_{sd}'].head + V(0, -0.8, 0); pole.tail = pole.head + V(0, -0.1, 0)
    pole.parent = eb['root']; pole.use_deform = False
bpy.ops.object.mode_set(mode='POSE')
for sd in 'LR':
    pb = arm.pose.bones[f'shin_{sd}']
    c = pb.constraints.new('IK'); c.target = arm; c.subtarget = f'foot_ik_{sd}'; c.pole_target = arm; c.pole_subtarget = f'knee_pole_{sd}'
    c.chain_count = 2; c.use_tail = True; c.use_stretch = False; pb.ik_stretch = 0
    cr = arm.pose.bones[f'foot_{sd}'].constraints.new('COPY_ROTATION'); cr.target = arm; cr.subtarget = f'foot_ik_{sd}'
bpy.ops.object.mode_set(mode='OBJECT')
def rest_err(sd, ang):
    arm.pose.bones[f'shin_{sd}'].constraints['IK'].pole_angle = ang
    bpy.context.view_layer.update()
    pb = arm.pose.bones[f'shin_{sd}']; b = ad.bones[f'shin_{sd}']
    return sum((pb.matrix.col[i].to_3d() - b.matrix_local.col[i].to_3d()).length for i in range(3))
for sd in 'LR':
    best = min((rest_err(sd, math.radians(a)), a) for a in range(-180, 180))
    rest_err(sd, math.radians(best[1])); print("pole", sd, best[1], "deg, rest error", round(best[0], 5))
for pb in arm.pose.bones: pb.rotation_mode = 'QUATERNION'
p = cfg.blend('controls'); bpy.ops.wm.save_as_mainfile(filepath=p); print("[rig] saved", p)
