# Kite preview render: sets up what a flyer needs, then runs the shared tools/rig/steps/render.py unchanged.
#   - the ground plane sits render.ground_z (-9 m) below the Kite, not through its body
#   - no scrolling ground stripes (they are for planted feet; a flyer has none)
#   - the core's second material (the glass) must not hit render.py's ink slot: every face uses material 0
# Run: blender -b <work>/scrap_kite_actions.blend --python tools/rig/characters/scrap_kite_render.py -- <character.json> <action> <views> [outdir] [f0:f1] [step]
import bpy, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg

cfg = rigcfg.load()
if 'ground' not in bpy.data.objects:
    bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, cfg.sub('render.ground_z', 0.0)))
    g = bpy.context.object; g.name = 'ground'
    m = bpy.data.materials.new('ground_mat'); m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    o = nt.nodes.new('ShaderNodeOutputMaterial'); e = nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value = (0.83, 0.55, 0.30, 1)
    nt.links.new(e.outputs[0], o.inputs[0]); g.data.materials.append(m)
if 'stripes' not in bpy.data.objects:
    bpy.context.scene.collection.objects.link(bpy.data.objects.new('stripes', None))
for ob in bpy.data.objects:
    if ob.type == 'MESH':
        for p in ob.data.polygons: p.material_index = 0
step = os.path.join(rigcfg.RIG_DIR, 'steps', 'render.py')
exec(compile(open(step).read(), step, 'exec'), {'__name__': '__main__', '__file__': step})
