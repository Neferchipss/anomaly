# Boss Piston Arm, step "prep" (Blender): the arm's parts are rigid, so there is no UniRig / SkinTokens: parts are
# re-parented to a new 7-bone rig (mount, upper, forearm, fist, joint, piston + piston_target helper), every part 100 % on
# one bone. Takes art-src/enemies/boss/piston_arm.blend (the #560 model, untouched) and saves the work-dir stage
# <work>/boss_piston_arm_controls.blend that `rig.py ... --from actions` continues from.
# Run: blender -b art-src/enemies/boss/piston_arm.blend --python tools/rig/characters/boss_piston_arm_prep.py -- tools/rig/characters/boss_piston_arm.json
import bpy, os, sys, traceback
import numpy as np
from mathutils import Vector
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg


def flat_mat(name, col):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    o = nt.nodes.new('ShaderNodeOutputMaterial'); e = nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value = col
    nt.links.new(e.outputs[0], o.inputs[0]); return m


def main():
    cfg = rigcfg.load(None if '--' in sys.argv else os.path.join(os.path.dirname(os.path.abspath(__file__)), 'boss_piston_arm.json'))
    spec = cfg['bones']
    # ---- remove the #560 armature (parts keep their world transform: it sat at the origin, unrotated)
    old = bpy.data.objects.get('piston_arm_rig')
    parts = {o.name: o for o in bpy.data.objects if o.type == 'MESH'}
    for o in parts.values():
        o.parent = None
        for m in list(o.modifiers): o.modifiers.remove(m)
        o.vertex_groups.clear()
    if old: bpy.data.objects.remove(old)
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)       # the #560 actions: rebuilt by the actions step
    # ---- new armature
    arm = bpy.data.armatures.new('boss_piston_arm_rig'); rig = bpy.data.objects.new('boss_piston_arm_rig', arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig; rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for n, b in spec.items():
        eb = arm.edit_bones.new(n); eb.head, eb.tail, eb.roll = Vector(b['head']), Vector(b['tail']), 0.0
        eb.use_deform = b.get('deform', True)
    for n, b in spec.items():
        if b.get('parent'): arm.edit_bones[n].parent = arm.edit_bones[b['parent']]
    bpy.ops.object.mode_set(mode='OBJECT')
    # ---- constraints (the piston rod follows the forearm's bracket: rotates and stretches)
    bpy.ops.object.mode_set(mode='POSE')
    for c in cfg.sub('controls.constraints', []):
        k = rig.pose.bones[c['bone']].constraints.new(c['type'])
        k.target = rig; k.subtarget = c['subtarget']; k.head_tail = c.get('head_tail', 0.0)
        if c['type'] == 'STRETCH_TO': k.volume = c.get('volume', 'NO_VOLUME')
    bpy.ops.object.mode_set(mode='OBJECT')
    # ---- rigid weights: part -> bone, 100 %
    bone_of = {p: n for n, b in spec.items() for p in b.get('parts', [])}
    missing = [p for p in parts if p not in bone_of]
    assert not missing, f"parts without a bone: {missing}"
    for name, o in parts.items():
        g = o.vertex_groups.new(name=bone_of[name]); g.add(list(range(len(o.data.vertices))), 1.0, 'REPLACE')
    # ---- two meshes: the body (one object, one draw call) and the weakpoint joint (own material 'piston_knuckle')
    joint_parts = [p for p in parts if bone_of[p] == 'joint']
    body_parts = [parts[p] for p in parts if p not in joint_parts]
    for o in bpy.data.objects: o.select_set(False)
    with bpy.context.temp_override(active_object=body_parts[0], selected_editable_objects=body_parts, selected_objects=body_parts):
        bpy.ops.object.join()
    body = bpy.context.view_layer.objects.active if bpy.context.view_layer.objects.active in parts.values() else body_parts[0]
    body.name = body.data.name = 'boss_piston_arm'
    jt = parts[joint_parts[0]]; jt.name = jt.data.name = 'boss_piston_arm_joint'
    for o in (body, jt):
        m = o.modifiers.new('Armature', 'ARMATURE'); m.object = rig; o.parent = rig
    # amber stays on the joint mesh only (hero rule); the body keeps the single painted material
    amber = [p.index for p in body.data.polygons if body.data.materials[p.material_index].name == 'piston_knuckle']
    assert not amber, "amber faces on the body mesh"
    body.data.materials.clear(); body.data.materials.append(bpy.data.materials['piston_arm'])
    jt.data.materials.clear(); jt.data.materials.append(bpy.data.materials['piston_knuckle'])
    for p in jt.data.polygons: p.material_index = 0
    # ---- preview colours: the atlas albedo sampled per corner into 'Col' (render.py's toon look reads it; never exported)
    img = bpy.data.images['piston_arm_albedo']; w, h = img.size
    px = np.empty(w * h * 4, np.float32); img.pixels.foreach_get(px); px = px.reshape(h, w, 4)
    for o in (body, jt):
        me = o.data; uv = me.uv_layers.active.data
        n = len(me.loops); u = np.empty(n * 2, np.float32); uv.foreach_get('uv', u); u = u.reshape(-1, 2)
        xi = np.clip((u[:, 0] * w).astype(int), 0, w - 1); yi = np.clip((u[:, 1] * h).astype(int), 0, h - 1)
        col = px[yi, xi]; col[:, 3] = 1
        ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER'); ca.data.foreach_set('color', col.ravel())
    # ---- preview hall: floor and wall (never exported). The arm axis is hall.arm_height_m above the floor.
    z = -cfg.sub('hall.arm_height_m', 4.5)
    bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, z)); g = bpy.context.object; g.name = 'ground'
    g.data.materials.append(flat_mat('ground_mat', (0.83, 0.55, 0.30, 1)))
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -0.9, 0)); wl = bpy.context.object; wl.name = 'hall_wall'
    wl.scale = (60, 1.0, 40); wl.data.materials.append(flat_mat('wall_mat', (0.46, 0.34, 0.30, 1)))
    # ---- the parry tell (preview only): a cyan ring around the joint, its size driven by the rig's custom property
    # "tell", which the jab action keys. A plain empty carries it, so render.py's body-toon pass leaves it alone.
    rig['tell'] = 0.0
    bpy.ops.object.empty_add(type='PLAIN_AXES', location=(0, 0, 0)); em = bpy.context.object; em.name = 'tell_pivot'
    em.parent = rig; em.parent_type = 'BONE'; em.parent_bone = 'joint'
    em.location = (0, 0.3, 0)       # bone-local: the bone's tail is +Y; head sits at the joint's centre
    bpy.ops.mesh.primitive_torus_add(major_radius=2.7, minor_radius=0.22, major_segments=48, minor_segments=8)
    ring = bpy.context.object; ring.name = 'tell_ring'; ring.data.materials.append(flat_mat('tell_mat', (0.21, 0.94, 1.0, 1)))
    ring.parent = em; ring.rotation_euler = (1.5708, 0, 0)
    ring.scale = (0.001, 0.001, 0.001)
    for i in range(3):
        d = ring.driver_add('scale', i).driver; d.type = 'AVERAGE'
        v = d.variables.new(); v.name = 'tell'; v.type = 'SINGLE_PROP'; v.targets[0].id = rig; v.targets[0].data_path = '["tell"]'
    bpy.context.view_layer.update()
    tris = sum(len(p.vertices) - 2 for o in (body, jt) for p in o.data.polygons)
    print("PREP bones", [b.name for b in arm.bones], "tris", tris, "meshes", [body.name, jt.name])
    bpy.ops.wm.save_as_mainfile(filepath=cfg.blend('controls'))
    print("[rig] saved", cfg.blend('controls'))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout); sys.stdout.flush(); raise
