# Step 1 for rigid-hinge characters (rig_type "hinge", e.g. the Scrap Kite): no sculpt cleanup, no UniRig, no skin.
# Takes the team's already-split part objects, builds one armature from the config's `hinge.bones` and parents every
# part to its bone (BONE parenting = rigid, no weights). Also bakes the albedo texture into a 'Col' colour layer so
# render.py's comic look has colours to work with (the texture and materials stay on the part for the game export).
# Run: blender -b <source.blend> --python tools/rig/characters/scrap_kite_hinge.py -- <character.json>
# Out: <name>_hinge.blend
import bpy, os, sys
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


rig_name = cfg.sub('objects.rig')
ad = bpy.data.armatures.new(rig_name); arm = bpy.data.objects.new(rig_name, ad)
bpy.context.scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm; arm.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
for b in H['bones']:
    eb = ad.edit_bones.new(b['name']); eb.head = pt(b['head']); eb.tail = pt(b['tail'])
    if b.get('parent'): eb.parent = ad.edit_bones[b['parent']]
bpy.ops.object.mode_set(mode='OBJECT')
ad.display_type = 'OCTAHEDRAL'

# ---- colours for the preview: albedo sampled at each corner's UV
_img = {}
def pixels(img):
    if img.name not in _img:
        w, h = img.size; a = np.empty(w * h * 4, dtype=np.float32); img.pixels.foreach_get(a)
        _img[img.name] = (a.reshape(h, w, 4), w, h)
    return _img[img.name]


def bake_col(ob):
    me = ob.data
    img = None
    for m in me.materials:
        for n in m.node_tree.nodes:
            if n.type == 'TEX_IMAGE' and n.image and n.image.name.endswith('albedo'): img = n.image
    if img is None: return
    px, w, h = pixels(img)
    uv = np.empty(len(me.loops) * 2, dtype=np.float32); me.uv_layers[0].data.foreach_get('uv', uv); uv = uv.reshape(-1, 2)
    x = np.clip((uv[:, 0] % 1.0) * (w - 1), 0, w - 1).astype(int); y = np.clip((uv[:, 1] % 1.0) * (h - 1), 0, h - 1).astype(int)
    col = px[y, x].copy()
    if ob.name == H.get('glass_part'):                       # the weakpoint glass reads amber in the preview (reserved colour)
        gi = [i for i, m in enumerate(me.materials) if m.name == H.get('glass_material')]
        if gi:
            for p in me.polygons:
                if p.material_index == gi[0]:
                    for l in p.loop_indices: col[l] = (*H.get('glass_colour', [1, .7, .12]), 1.0)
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
for o in bpy.data.objects:
    if o.type == 'MESH':
        print("PART", o.name, "->", o.parent_bone, "tris", MP.tris(o.data))
MP.save(cfg, 'hinge')
