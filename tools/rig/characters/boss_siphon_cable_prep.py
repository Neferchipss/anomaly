# Boss Siphon Cable, step "prep" (Blender): the cable is a chain of rigid segments, so there is no UniRig / SkinTokens. The
# #562 kit (siphon_segment, siphon_end_clamp, siphon_anchor, siphon_anchor_broken) is instanced into one cable: 10 segment
# copies stacked down -Z, the clamp under the last one, every part 100 % on its own bone. Two meshes: the body (segments, clamp,
# broken anchor; no amber) and the weakpoint anchor (material siphon_weakpoint, the only amber). Saves the work-dir stage
# <work>/boss_siphon_cable_controls.blend that `rig.py ... --from actions` continues from.
# Run: blender -b art-src/enemies/boss/siphon_cable.blend --python tools/rig/characters/boss_siphon_cable_prep.py -- tools/rig/characters/boss_siphon_cable.json
import bpy, os, sys, traceback
from mathutils import Vector
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg


def flat_mat(name, col):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    o = nt.nodes.new('ShaderNodeOutputMaterial'); e = nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value = col
    nt.links.new(e.outputs[0], o.inputs[0]); return m


def mat_rgb(m):
    """The material's base colour as sRGB-encoded floats (the preview's 'Col' attribute, like the Piston Arm's atlas samples)."""
    c = None
    if m.use_nodes:
        n = m.node_tree.nodes.get('Principled BSDF')
        if n: c = tuple(n.inputs['Base Color'].default_value)
    if c is None: c = tuple(m.diffuse_color)
    enc = lambda v: 12.92 * v if v <= 0.0031308 else 1.055 * v ** (1 / 2.4) - 0.055
    return [enc(c[0]), enc(c[1]), enc(c[2]), 1.0]


def copy_obj(src, name, loc):
    o = bpy.data.objects.new(name, src.data.copy()); bpy.context.scene.collection.objects.link(o)
    o.location = loc; return o


def main():
    cfg = rigcfg.load(None if '--' in sys.argv else os.path.join(os.path.dirname(os.path.abspath(__file__)), 'boss_siphon_cable.json'))
    n_seg = cfg.sub('hall.segments', 10); L = cfg.sub('hall.segment_m', 1.5)
    src = {n: bpy.data.objects[n] for n in ('siphon_segment', 'siphon_end_clamp', 'siphon_anchor', 'siphon_anchor_broken')}
    for a in list(bpy.data.actions): bpy.data.actions.remove(a)
    # ---- bones
    spec = {k: v for k, v in cfg.sub('bones').items() if not k.startswith('_')}
    for i in range(1, n_seg + 1):
        spec[f'seg_{i:02d}'] = {'head': [0, 0, -(i - 1) * L], 'tail': [0, 0, -i * L], 'parent': f'seg_{i - 1:02d}' if i > 1 else None}
    spec['clamp'] = {'head': [0, 0, -n_seg * L], 'tail': [0, 0, -n_seg * L - 1.1], 'parent': f'seg_{n_seg:02d}'}
    arm = bpy.data.armatures.new('boss_siphon_cable_rig'); rig = bpy.data.objects.new('boss_siphon_cable_rig', arm)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig; rig.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    for n, b in spec.items():
        eb = arm.edit_bones.new(n); eb.head, eb.tail, eb.roll = Vector(b['head']), Vector(b['tail']), 0.0
    for n, b in spec.items():
        if b.get('parent'): arm.edit_bones[n].parent = arm.edit_bones[b['parent']]
    bpy.ops.object.mode_set(mode='OBJECT')
    # ---- parts: 10 segment copies + clamp + broken anchor -> one body mesh; the anchor stays its own mesh
    parts = []
    for i in range(1, n_seg + 1): parts.append((copy_obj(src['siphon_segment'], f'part_seg_{i:02d}', (0, 0, -(i - 1) * L)), f'seg_{i:02d}'))
    parts.append((copy_obj(src['siphon_end_clamp'], 'part_clamp', (0, 0, -n_seg * L)), 'clamp'))
    parts.append((copy_obj(src['siphon_anchor_broken'], 'part_anchor_broken', (0, 0, 0)), 'anchor_broken'))
    anchor = src['siphon_anchor']; anchor.location = (0, 0, 0)
    for o, bone in parts + [(anchor, 'anchor')]:
        g = o.vertex_groups.new(name=bone); g.add(list(range(len(o.data.vertices))), 1.0, 'REPLACE')
    for o in bpy.data.objects: o.select_set(False)
    objs = [o for o, _ in parts]
    with bpy.context.temp_override(active_object=objs[0], selected_editable_objects=objs, selected_objects=objs):
        bpy.ops.object.join()
    body = objs[0]; body.name = body.data.name = 'boss_siphon_cable'
    anchor.name = anchor.data.name = 'boss_siphon_cable_anchor'
    for o in (src['siphon_segment'], src['siphon_end_clamp'], src['siphon_anchor_broken']): bpy.data.objects.remove(o)
    # amber stays on the anchor mesh only
    assert not any(m.name == 'siphon_weakpoint' for m in body.data.materials), "amber on the body mesh"
    assert any(m.name == 'siphon_weakpoint' for m in anchor.data.materials), "anchor lost its amber lens"
    for o in (body, anchor):
        m = o.modifiers.new('Armature', 'ARMATURE'); m.object = rig; o.parent = rig
        o.matrix_parent_inverse.identity()
        # preview colours: material colour per face into 'Col' (render.py's toon look reads it; never exported)
        me = o.data; cols = [mat_rgb(mt) for mt in me.materials]
        ca = me.color_attributes.new('Col', 'FLOAT_COLOR', 'CORNER')
        flat = []
        for p in me.polygons:
            for _ in p.loop_indices: flat += cols[p.material_index]
        ca.data.foreach_set('color', flat)
    # ---- preview hall floor (never exported): the anchor is anchor_height_m above it
    z = -cfg.sub('hall.anchor_height_m', 16.5)
    bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, z)); g = bpy.context.object; g.name = 'ground'
    g.data.materials.append(flat_mat('ground_mat', (0.83, 0.55, 0.30, 1)))
    # ---- the parry tell (preview only): a cyan flash blob on the clamp, its size driven by the rig's custom property "tell"
    rig['tell'] = 0.0
    bpy.ops.object.empty_add(type='PLAIN_AXES', location=(0, 0, 0)); em = bpy.context.object; em.name = 'tell_pivot'
    em.parent = rig; em.parent_type = 'BONE'; em.parent_bone = 'clamp'
    em.location = (0, 0.55, 0)       # bone-local Y runs along the bone (down): the middle of the clamp
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1.0, segments=24, ring_count=12)
    ring = bpy.context.object; ring.name = 'tell_ring'; ring.data.materials.append(flat_mat('tell_mat', (0.21, 0.94, 1.0, 1)))
    ring.parent = em; ring.scale = (0.001, 0.001, 0.001)
    for i in range(3):
        d = ring.driver_add('scale', i).driver; d.type = 'AVERAGE'
        v = d.variables.new(); v.name = 'tell'; v.type = 'SINGLE_PROP'; v.targets[0].id = rig; v.targets[0].data_path = '["tell"]'
    bpy.context.view_layer.update()
    tris = sum(len(p.vertices) - 2 for o in (body, anchor) for p in o.data.polygons)
    print("PREP bones", [b.name for b in arm.bones], "tris", tris, "meshes", [body.name, anchor.name])
    bpy.ops.wm.save_as_mainfile(filepath=cfg.blend('controls'))
    print("[rig] saved", cfg.blend('controls'))


try:
    main()
except Exception:
    traceback.print_exc(file=sys.stdout); sys.stdout.flush(); raise
