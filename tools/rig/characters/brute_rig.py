# Step 1 for the Brute (task #957): builds the armature from the config's `hinge.bones` + `hinge.legs`, parents every rigid
# part to its bone (BONE parenting = 100 % rigid, no weights) and skins the four legs by their distance along the leg.
# No UniRig, no SkinTokens: the team's parts are already separate shells.
#   rigid parts: body, torso, head, gatling_arm, gatling_barrel, feed_drum (weakpoint), rear_tank (weakpoint)
#   legs: thigh_<id> > shin_<id> > hoof_<id>; the two-bone IK is solved from code (brute_actions.py) and keyed as FK
# Also bakes each part's colour (albedo texture, else the material's colour) into a 'Col' layer for the comic preview.
# Run: blender -b <source.blend> --python tools/rig/characters/brute_rig.py -- <character.json>
# Out: <name>_hinge.blend
import bpy, os, sys, math
import numpy as np
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg, meshparts as MP

cfg = rigcfg.load()
H = cfg.sub('hinge')
for n in H.get('drop_objects', []):
    o = bpy.data.objects.get(n)
    if o: bpy.data.objects.remove(o, do_unlink=True)
origin = {o.name: o.matrix_world.translation.copy() for o in bpy.data.objects}
world = {o.name: o.matrix_world.copy() for o in bpy.data.objects}


def pt(spec):
    if isinstance(spec, str): return origin[spec[1:]].copy()
    if isinstance(spec[0], str): return origin[spec[0][1:]] + Vector(spec[1:])
    return Vector(spec)


def smooth(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def knee_of(hip, ankle, l1, l2, hint):
    """The two-bone solution (same formula as the actions module) so the rest pose is exactly the IK rest pose."""
    d = (ankle - hip).length; u = (ankle - hip) / d
    v = (hint - u * hint.dot(u)).normalized()
    a = (l1 * l1 - l2 * l2 + d * d) / (2 * d); h = math.sqrt(max(l1 * l1 - a * a, 0))
    return hip + u * a + v * h


rig_name = cfg.sub('objects.rig')
ad = bpy.data.armatures.new(rig_name); arm = bpy.data.objects.new(rig_name, ad)
bpy.context.scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm; arm.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
for b in H['bones']:
    eb = ad.edit_bones.new(b['name']); eb.head = pt(b['head']); eb.tail = pt(b['tail'])
    if b.get('parent'): eb.parent = ad.edit_bones[b['parent']]
hint = Vector(H['knee_hint'])
LEGS = []
for lg in H['legs']:
    hip, ankle, toe = Vector(lg['hip']), Vector(lg['ankle']), Vector(lg['toe'])
    knee = knee_of(hip, ankle, lg['l1'], lg['l2'], hint)
    i = lg['id']
    t = ad.edit_bones.new(f'thigh_{i}'); t.head, t.tail = hip, knee; t.parent = ad.edit_bones['body']
    s = ad.edit_bones.new(f'shin_{i}'); s.head, s.tail = knee, ankle; s.parent = t
    h = ad.edit_bones.new(f'hoof_{i}'); h.head, h.tail = ankle, toe; h.parent = s
    LEGS.append((lg, hip, knee, ankle))
    print("LEG", i, "knee", tuple(round(x, 3) for x in knee), "lengths", round((knee - hip).length, 3), round((ankle - knee).length, 3))
bpy.ops.object.mode_set(mode='OBJECT')
ad.display_type = 'OCTAHEDRAL'

# ---- colours for the preview: albedo sampled at each corner's UV, else the material's colour
_img = {}
def pixels(img):
    if img.name not in _img:
        w, h = img.size; a = np.empty(w * h * 4, dtype=np.float32); img.pixels.foreach_get(a)
        _img[img.name] = (a.reshape(h, w, 4), w, h)
    return _img[img.name]


def mat_colour(m):
    if m and m.node_tree:
        for n in m.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED': return tuple(n.inputs['Base Color'].default_value)
    return tuple(m.diffuse_color) if m else (0.6, 0.6, 0.6, 1.0)


def bake_col(ob):
    me = ob.data
    img = None
    for m in me.materials:
        if m and m.node_tree:
            for n in m.node_tree.nodes:
                if n.type == 'TEX_IMAGE' and n.image and n.image.name.endswith('albedo'): img = n.image
    if img is not None and me.uv_layers:
        px, w, h = pixels(img)
        uv = np.empty(len(me.loops) * 2, dtype=np.float32); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2)
        x = np.clip((uv[:, 0] % 1.0) * (w - 1), 0, w - 1).astype(int); y = np.clip((uv[:, 1] % 1.0) * (h - 1), 0, h - 1).astype(int)
        col = px[y, x].copy()
    else:
        col = np.tile(np.array(mat_colour(me.materials[0] if me.materials else None), dtype=np.float32), (len(me.loops), 1))
    for a in list(me.color_attributes): me.color_attributes.remove(a)
    ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER')
    ca.data.foreach_set('color', col.reshape(-1))
    me.color_attributes.active_color = ca


# ---- rigid parenting: part -> bone (Blender's bone-parent space has its origin at the bone TAIL)
for b in H['bones']:
    part = b.get('part')
    if not part: continue
    ob = bpy.data.objects[part]
    bake_col(ob)
    bone = ad.bones[b['name']]
    ob.parent = None
    ob.parent = arm; ob.parent_type = 'BONE'; ob.parent_bone = b['name']
    ob.matrix_basis = Matrix.Identity(4)
    pm = arm.matrix_world @ bone.matrix_local @ Matrix.Translation((0, bone.length, 0))
    ob.matrix_parent_inverse = pm.inverted() @ world[part]
bpy.context.view_layer.update()
for b in H['bones']:
    part = b.get('part')
    if part:
        d = (bpy.data.objects[part].matrix_world.translation - world[part].translation).length
        assert d < 1e-4, f"{part} moved {d} when parented"

# ---- legs: skinned by distance along the hip -> ankle axis
k0, k1 = H['knee_band']; a0, a1 = H['ankle_band']
for lg, hip, knee, ankle in LEGS:
    ob = bpy.data.objects[lg['mesh']]; i = lg['id']
    bake_col(ob)
    ob.parent = None; ob.parent = arm; ob.parent_type = 'OBJECT'; ob.matrix_parent_inverse = arm.matrix_world.inverted() @ world[lg['mesh']]
    ob.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    ax = ankle - hip; L = ax.length; ax.normalize()
    vg = {n: ob.vertex_groups.new(name=f'{n}_{i}') for n in ('thigh', 'shin', 'hoof')}
    mw = ob.matrix_world
    for v in ob.data.vertices:
        p = mw @ v.co; t = (p - hip).dot(ax) / L
        wh = float(smooth(t, a0, a1)); wt = 1.0 - float(smooth(t, k0, k1)); wt *= (1.0 - wh); ws = max(0.0, 1.0 - wt - wh)
        for n, w in (('thigh', wt), ('shin', ws), ('hoof', wh)):
            if w > 1e-4: vg[n].add([v.index], w, 'REPLACE')
    mod = ob.modifiers.new('Armature', 'ARMATURE'); mod.object = arm
bpy.context.view_layer.update()
for o in bpy.data.objects:
    if o.type == 'MESH':
        print("PART", o.name, "->", o.parent_bone or ('skinned' if o.modifiers else '?'), "tris", MP.tris(o.data))
print("TRIS total", sum(MP.tris(o.data) for o in bpy.data.objects if o.type == 'MESH'))
MP.save(cfg, 'hinge')
