# Step 9, render previews (Blender, EEVEE): comic look (3-band toon ramp on the vertex colours, inverted-hull ink,
# warm ground and sky), one PNG sequence per action and view. sheets.py turns them into MP4 clips and contact sheets.
# Run: blender -b <work>/<name>_hair_baked.blend --python tools/rig/steps/render.py -- <character.json> <action> <preset> [outdir] [f0:f1] [step]
#   preset: player_views (default, the review set) | secondary (side, q34, back) | a comma list of view names
#
# player_views: what the player sees most. Camera at the player's eye height and vertical FOV (game/core/tuning.gd:
# player_eye_height_m 1.7, player_fov_deg 68, Camera3D keep-height = vertical FOV), the enemy facing the camera:
#   melee  2.75 m, facing (the attack target)       mid    9 m, facing        far   19 m, facing
#   flank  6 m, 30 deg off-axis                      above  8 m away, 4 m higher (on a ledge or mid-grapple)
# Blender axes: the character faces +Y, so "facing the player" = the camera on +Y.
import bpy, sys, math, os
from mathutils import Vector
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg, anim_lib as A

cfg = rigcfg.load()
argv = rigcfg.script_args()[1:]
ACTION = argv[0]
PRESET = argv[1] if len(argv) > 1 else 'player_views'
OUTDIR = argv[2] if len(argv) > 2 and argv[2] else cfg.work('frames')
FR = [int(x) for x in argv[3].split(':')] if len(argv) > 3 and argv[3] else None
STEP = int(argv[4]) if len(argv) > 4 else 1
EYE = cfg.sub('render.eye_height_m', 1.7); FOV = cfg.sub('render.fov_deg', 68.0)
AIM = cfg.sub('render.aim_height_m', 1.1)          # where the player's crosshair sits on the enemy (chest / mask)


def facing(d, yaw=0.0, up=0.0):
    a = math.radians(yaw)
    return ((d * math.sin(a), d * math.cos(a), EYE + up), (0, 0, AIM), FOV, 'fov')


VIEWS = {
    'melee': facing(2.75), 'mid': facing(9.0), 'far': facing(19.0), 'flank': facing(6.0, yaw=30), 'above': facing(8.0, up=4.0),
    # secondary checks (lens in mm): animator views, not what the player sees
    'side': ((5.8, 0.3, 1.1), (0, 0.3, 1.0), 40, 'lens'), 'q34': ((3.9, 4.6, 1.7), (0, 0.15, 1.0), 40, 'lens'),
    'back': ((2.0, -2.2, 1.6), (0.3, 0.0, 1.0), 40, 'lens'),
}
VIEWS.update({k: tuple(v) for k, v in (cfg.sub('render.views', {}) or {}).items()})
PRESETS = {'player_views': ['melee', 'mid', 'far', 'flank', 'above'], 'secondary': ['side', 'q34', 'back']}
VIEW_LIST = PRESETS.get(PRESET, PRESET.split(','))

sc = bpy.context.scene
arm = A.init(cfg.sub('objects.rig', cfg['name'] + '_rig'))
body_name = cfg.sub('objects.body', cfg['name'])
hair_name = cfg.sub('hair.object', 'hair'); hull_name = hair_name + '_hull' if hair_name != 'mane' else 'mane_hull'
MESHES = [o for o in bpy.data.objects if o.type == 'MESH' and o.parent == arm]
act = A.use(ACTION)
f0, f1 = int(act.frame_range[0]), int(act.frame_range[1])
loops = {a['name'] for a in cfg.sub('actions.list', []) if a.get('loop')}
if ACTION in loops: f1 -= 1                         # loops: the last key repeats the first frame
if FR: f0, f1 = FR
sc.frame_start, sc.frame_end, sc.frame_step = f0, f1, STEP
sc.render.fps = 30
# ---------------- look
try: sc.render.engine = 'BLENDER_EEVEE'
except TypeError: sc.render.engine = 'BLENDER_EEVEE_NEXT'
sc.view_settings.view_transform = 'Standard'
sc.render.resolution_x, sc.render.resolution_y = 1280, 720
sc.render.resolution_percentage = 50 if STEP > 1 else 100
sc.render.film_transparent = False
sc.eevee.taa_render_samples = 8
w = bpy.data.worlds.get('comic') or bpy.data.worlds.new('comic'); sc.world = w; w.use_nodes = True
bg = w.node_tree.nodes.get('Background'); bg.inputs[0].default_value = (0.98, 0.80, 0.55, 1); bg.inputs[1].default_value = 0.65


def toon_mat(name, use_vc=True, color=(1, 1, 1, 1), emission=None):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial')
    if emission:
        em = nt.nodes.new('ShaderNodeEmission'); em.inputs[0].default_value = emission; em.inputs[1].default_value = 3
        nt.links.new(em.outputs[0], out.inputs[0]); return m
    dif = nt.nodes.new('ShaderNodeBsdfDiffuse'); s2r = nt.nodes.new('ShaderNodeShaderToRGB')
    ramp = nt.nodes.new('ShaderNodeValToRGB'); cr = ramp.color_ramp; cr.interpolation = 'CONSTANT'   # 3 hard bands
    cr.elements[0].position = 0.0; cr.elements[0].color = (0.50, 0.42, 0.48, 1)
    cr.elements[1].position = 0.10; cr.elements[1].color = (0.74, 0.70, 0.70, 1)
    e = cr.elements.new(0.40); e.color = (1.0, 0.98, 0.94, 1)
    mul = nt.nodes.new('ShaderNodeMix'); mul.data_type = 'RGBA'; mul.blend_type = 'MULTIPLY'; mul.inputs['Factor'].default_value = 1
    if use_vc:
        vc = nt.nodes.new('ShaderNodeVertexColor'); vc.layer_name = 'Col'
        gm = nt.nodes.new('ShaderNodeGamma'); gm.inputs[1].default_value = 1.45
        nt.links.new(vc.outputs[0], gm.inputs[0]); nt.links.new(gm.outputs[0], mul.inputs['A'])
    else:
        mul.inputs['A'].default_value = color
    nt.links.new(dif.outputs[0], s2r.inputs[0]); nt.links.new(s2r.outputs[0], ramp.inputs[0]); nt.links.new(ramp.outputs[0], mul.inputs['B'])
    em = nt.nodes.new('ShaderNodeEmission'); nt.links.new(mul.outputs['Result'], em.inputs[0]); em.inputs[1].default_value = 1.0
    nt.links.new(em.outputs[0], out.inputs[0])
    return m


def hair_mat():
    hc = cfg.sub('hair.colours', {})
    lin = lambda h: tuple((int(h[k:k + 2], 16) / 255) ** 2.2 for k in (1, 3, 5)) + (1,)
    m = bpy.data.materials.get('hair_toon') or bpy.data.materials.new('hair_toon')
    m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); ramp = nt.nodes.new('ShaderNodeValToRGB'); cr = ramp.color_ramp
    cr.interpolation = 'CONSTANT'
    cr.elements[0].position = 0.0; cr.elements[0].color = lin(hc.get('shadow', '#8a2f12'))
    cr.elements[1].position = 0.05; cr.elements[1].color = lin(hc.get('base', '#c8581e'))
    e = cr.elements.new(0.80); e.color = lin(hc.get('highlight', '#e07a32'))
    rt = nt.nodes.new('ShaderNodeVertexColor'); rt.layer_name = 'Root'
    mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.inputs['B'].default_value = lin(hc.get('root', '#5a1e0e'))
    em = nt.nodes.new('ShaderNodeEmission')
    from mathutils import Euler
    Ldir = Euler((math.radians(50), 0, math.radians(140))).to_matrix() @ Vector((0, 0, 1))   # explicit cel N.L with the sun
    geo = nt.nodes.new('ShaderNodeNewGeometry'); dot = nt.nodes.new('ShaderNodeVectorMath'); dot.operation = 'DOT_PRODUCT'
    dot.inputs[1].default_value = Ldir
    nt.links.new(geo.outputs['Normal'], dot.inputs[0]); nt.links.new(dot.outputs['Value'], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], mix.inputs['A']); nt.links.new(rt.outputs[0], mix.inputs['Factor'])
    nt.links.new(mix.outputs['Result'], em.inputs[0]); nt.links.new(em.outputs[0], out.inputs[0])
    return m


body_mat = toon_mat('body_toon')
ink = bpy.data.materials.get('ink') or bpy.data.materials.new('ink')
ink.use_nodes = True; ink.use_backface_culling = True       # without culling the inverted hull renders as a solid black shell
nt = ink.node_tree; nt.nodes.clear(); o2 = nt.nodes.new('ShaderNodeOutputMaterial'); e2 = nt.nodes.new('ShaderNodeEmission')
e2.inputs[0].default_value = (0.03, 0.02, 0.025, 1); nt.links.new(e2.outputs[0], o2.inputs[0])   # ink #141012-ish, never pure black
HAS_HULL = any(m_.name == hull_name for m_ in MESHES)
for m_ in MESHES:
    if m_.name == hull_name:                       # per-clump outline hull: ink only
        m_.data.materials.clear(); m_.data.materials.append(ink); continue
    is_hair = m_.name == hair_name
    for pl in m_.data.polygons: pl.material_index = 0           # a part with 2 materials (the Kite core) must not hit the ink slot
    m_.data.materials.clear(); m_.data.materials.append(hair_mat() if is_hair else body_mat); m_.data.materials.append(ink)
    if 'ink' not in m_.modifiers:
        so = m_.modifiers.new('ink', 'SOLIDIFY')
        # thin tube strands get a thin rim: a body-thickness shell (9 mm) swallows 1-2 cm strands into a black mass
        so.thickness = (0.0025 if HAS_HULL else 0.008) if is_hair else 0.009
        so.offset = 1; so.use_flip_normals = True; so.material_offset = 1; so.use_rim = False
sun = bpy.data.objects.get('sun')
if sun is None:
    sd = bpy.data.lights.new('sun', 'SUN'); sd.energy = 3.0; sd.angle = 0.2
    sun = bpy.data.objects.new('sun', sd); sc.collection.objects.link(sun)
sun.rotation_euler = (math.radians(50), 0, math.radians(140))


def flat_mat(name, col):
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True; nt = m.node_tree; nt.nodes.clear()
    o = nt.nodes.new('ShaderNodeOutputMaterial'); e = nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value = col
    nt.links.new(e.outputs[0], o.inputs[0]); return m


if 'ground' not in bpy.data.objects:
    bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, cfg.sub('render.ground_z', 0.0))); g = bpy.context.object; g.name = 'ground'
    g.data.materials.append(flat_mat('ground_mat', (0.83, 0.55, 0.30, 1)))
# ---------------- ground stripes scroll at the run speed, so planted feet can be judged for sliding
run = next((a for a in cfg.sub('actions.list', []) if a['name'] == ACTION and a.get('travel_mps')), None)
if run and 'stripes' not in bpy.data.objects:
    speed = arm.get('run_speed_mps', run['travel_mps']) / 30.0; L = run.get('cycle_frames', 20)
    stripes = bpy.data.objects.new('stripes', None); sc.collection.objects.link(stripes)
    sm = flat_mat('stripe_mat', (0.62, 0.36, 0.18, 1)); spacing = speed * L / 2
    for i in range(-40, 41):
        bpy.ops.mesh.primitive_plane_add(size=1, location=(0, i * spacing, cfg.sub('render.ground_z', 0.0) + 0.002))
        s = bpy.context.object; s.scale = (6, 0.10, 1); s.data.materials.append(sm); s.parent = stripes
    stripes.animation_data_create()
    stripes.location = (0, 0, 0); stripes.keyframe_insert('location', index=1, frame=0)
    stripes.location = (0, -speed * L, 0); stripes.keyframe_insert('location', index=1, frame=L)
    for c in A.fcurves(stripes.animation_data.action):
        for kp in c.keyframe_points: kp.interpolation = 'LINEAR'
        c.modifiers.new('CYCLES')
# ---------------- cyan parry tell ring (preview stand-in for the game's ParryTell; never exported)
for t in cfg.sub('render.tells', []):
    if t['action'] != ACTION or t.get('name', 'tell') in bpy.data.objects: continue
    bpy.ops.mesh.primitive_torus_add(major_radius=0.34, minor_radius=0.025, major_segments=40, minor_segments=6)
    ring = bpy.context.object; ring.name = t.get('name', 'tell')
    ring.data.materials.append(toon_mat('tell_mat', emission=(0.21, 0.94, 1.0, 1)))     # #36f0ff, the reserved parry cyan
    ring.parent = arm; ring.parent_type = 'BONE'; ring.parent_bone = t['bone']
    ring.location = tuple(t.get('offset', (0, 0.8, 0))); ring.rotation_euler = (math.radians(90), 0, 0)
    a, b = t['frames']
    for f, vis, s in ((0, False, 0.6), (a - 1, False, 0.6), (a, True, 0.7), (b - 1, True, 1.25), (b, True, 1.3), (b + 1, False, 1.3)):
        ring.hide_render = not vis; ring.keyframe_insert('hide_render', frame=f)
        ring.scale = (s, s, s); ring.keyframe_insert('scale', frame=f)
# ---------------- cameras
for vn in VIEW_LIST:
    loc, tgt, val, kind = VIEWS[vn]
    cd = bpy.data.cameras.get('cam_' + vn) or bpy.data.cameras.new('cam_' + vn)
    co = bpy.data.objects.get('cam_' + vn) or bpy.data.objects.new('cam_' + vn, cd)
    if co.name not in sc.collection.objects: sc.collection.objects.link(co)
    if kind == 'fov':
        cd.sensor_fit = 'VERTICAL'; cd.angle_y = math.radians(val)      # Godot Camera3D keeps the vertical FOV
    else:
        cd.sensor_fit = 'AUTO'; cd.lens = val
    cd.clip_end = 500
    co.location = loc; co.rotation_euler = (Vector(tgt) - Vector(loc)).to_track_quat('-Z', 'Y').to_euler()
    sc.camera = co
    d = os.path.join(OUTDIR, f"{ACTION}_{vn}"); os.makedirs(d, exist_ok=True)
    sc.render.filepath = os.path.join(d, "f_"); sc.render.image_settings.file_format = 'PNG'
    bpy.ops.render.render(animation=True)
    print("RENDERED", ACTION, vn, f0, f1)
