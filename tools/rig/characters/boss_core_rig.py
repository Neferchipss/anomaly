"""The boss Core's rig, animation clips, clearance check, review renders and GLB export (#988).

The Core is eleven rigid parts, not a skinned body, so the generic skeleton/skin steps of tools/rig do not apply: this
script replaces steps 1-7 and 10 for it and keeps the same rules (kb/character-animation-pipeline.md): every pose is
code, the review renders come from the views the player sees most, and nothing is keyed on AI, hitboxes or timing.
Petal amber glow is a game effect (shader), not part of any clip.

Run with Blender 5.1 on art-src/enemies/boss/core.blend (node scripts/agent-tools.mjs blender, .swarm/blender.json
{ "file": "art-src/enemies/boss/core.blend", "script": "tools/rig/characters/boss_core_rig.py" }) and a job file
.swarm/core_run.json:
  { "steps": ["build", "check", "export"] }                                  build rig + actions, clearance check, export GLB
  { "steps": ["render"], "actions": ["petals_fall"], "views": ["floor_9m"] }  review frames into .swarm/rig/boss_core/frames
(`render` opens the saved .blend itself, so it can be run with any file.) boss_core_sheet.py makes the contact sheets.

Bones (Z up, the Core faces +Y; Godot -Z): root > petal_0..3 (hinge at the petal's base, bone points up the petal),
valve_0..2 > valve_N_cap (the vent nozzle, cut off the valve), iris > iris_lid_up, iris_lid_down.
Meshes are `<part>_mesh`, 100 % on one bone each (never name a mesh like a bone: Godot renames the bone, #560).
"""
import bpy, bmesh, json, math, os, sys
from mathutils import Vector, Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(os.path.dirname(HERE)))
sys.path.insert(0, os.path.join(REPO, 'tools', 'rig', 'lib'))
import anim_lib as A

CFG = json.load(open(os.path.join(HERE, 'boss_core.json'), encoding='utf-8'))
RUN = json.load(open(os.path.join(REPO, '.swarm', 'core_run.json'), encoding='utf-8'))
TUNE = CFG['tune']
WORK = os.path.join(REPO, CFG['work_dir']); os.makedirs(WORK, exist_ok=True)
WORK_BLEND = os.path.join(WORK, 'boss_core_rigged.blend')
RIG = CFG['objects']['rig']
PETALS, VALVES, CAPS = CFG['bones']['petals'], CFG['bones']['valves'], CFG['bones']['caps']
LIDS = CFG['bones']['lids']
C = Vector((0, 0, 4.6))                      # heart centre (build_core.py)
HEART_R = 1.86                               # heart sphere + its belt ring: nothing may enter it
OUT = [Vector((math.cos(math.radians(a)), math.sin(math.radians(a)), 0)) for a in (45, 135, 225, 315)]
TAN = [Vector((-v.y, v.x, 0)) for v in OUT]  # +angle about TAN tips the petal's top OUTWARD
VOUT = [Vector((math.cos(math.radians(a)), math.sin(math.radians(a)), 0)) for a in (90, 210, 330)]
Z = Vector((0, 0, 1)); X = Vector((1, 0, 0))
# plinth silhouette (build_core.py steps): (z from, z to, radius)
PLINTH = [(0, 0.45, 3.30), (0.45, 0.58, 3.34), (0.58, 1.05, 3.00), (1.05, 1.24, 3.04), (1.24, 1.70, 2.55), (1.70, 2.30, 2.05)]


def ease(x): x = max(0.0, min(1.0, x)); return x * x * (3 - 2 * x)
def clamp01(x): return max(0.0, min(1.0, x))


# ============================================================================================ build
def world_matrix(o):
    m = o.matrix_basis.copy()
    return world_matrix(o.parent) @ m if o.parent else m


def islands(bm):
    par = {v.index: v.index for v in bm.verts}
    def f(x):
        while par[x] != x: par[x] = par[par[x]]; x = par[x]
        return x
    for e in bm.edges:
        a, b = f(e.verts[0].index), f(e.verts[1].index)
        if a != b: par[a] = b
    out = {}
    for fc in bm.faces: out.setdefault(f(fc.verts[0].index), []).append(fc.index)
    return list(out.values())


def close_holes(me):
    """Fill every open boundary loop of a mesh with a flat face that borrows the neighbour's UV and material."""
    bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
    edges = [e for e in bm.edges if e.is_boundary]
    old = set(f.index for f in bm.faces)
    res = bmesh.ops.holes_fill(bm, edges=edges, sides=64)
    uv = bm.loops.layers.uv.active
    for nf in res['faces']:
        for lp in nf.loops:
            for lp2 in lp.vert.link_loops:
                if lp2.face.index in old and lp2.face != nf:
                    if uv: lp[uv].uv = lp2[uv].uv.copy()
                    nf.material_index = lp2.face.material_index
                    break
    n = len(res['faces'])
    bm.normal_update(); bm.to_mesh(me); bm.free()
    return n


def split_cap(o, base_z):
    """Cut the vent nozzle (the amber island above the valve barrel) off valve mesh `o`; returns the new cap object."""
    me = o.data
    amber = [i for i, m in enumerate(me.materials) if m and m.name == 'core_glow']
    bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table()
    isl = islands(bm)
    pick = None
    for fi in isl:
        zs = [sum(v.co.z for v in bm.faces[i].verts) / len(bm.faces[i].verts) for i in fi]
        am = sum(1 for i in fi if bm.faces[i].material_index in amber)
        print('  island faces=%d amber=%d zmean=%.2f zmin=%.2f' % (len(fi), am, sum(zs) / len(zs), min(zs)))
        if am and min(zs) > base_z - 0.02 and (pick is None or len(fi) > len(pick)): pick = fi
    assert pick, 'no nozzle island on ' + o.name
    keep_cap = set(pick)
    cap = o.copy(); cap.data = me.copy(); bpy.context.collection.objects.link(cap)
    for ob, drop_cap in ((o, True), (cap, False)):
        b = bmesh.new(); b.from_mesh(ob.data); b.faces.ensure_lookup_table()
        kill = [b.faces[i] for i in range(len(b.faces)) if ((i in keep_cap) == drop_cap)]
        bmesh.ops.delete(b, geom=kill, context='FACES')
        b.to_mesh(ob.data); b.free()
    bm.free()
    return cap


def build():
    bpy.context.scene.render.fps = 30
    for o in bpy.data.objects: o.hide_viewport = False; o.hide_set(False)       # the broken valves ship too (hidden_by_default)
    bpy.context.view_layer.update()
    objs = {o.name: o for o in bpy.data.objects if o.type == 'MESH'}
    pivots = {n: world_matrix(o).translation.copy() for n, o in objs.items()}
    # bake the hierarchy into the mesh data: every part at the world origin, in world space
    worlds = {n: world_matrix(o) for n, o in objs.items()}          # all first: unparenting one part changes its children's world
    for n, o in objs.items():
        o.parent = None; o.matrix_basis = Matrix.Identity(4); o.data.transform(worlds[n])
    # the vent nozzles become their own parts
    for k in range(3):
        v = objs['valve_%d' % k]
        cap = split_cap(v, pivots['valve_%d' % k].z + 0.94)
        cap.name = 'valve_%d_cap' % k; cap.data.name = cap.name
        objs[cap.name] = cap; pivots[cap.name] = pivots['valve_%d' % k] + Vector((0, 0, 0.95))
        print('closed holes: valve', close_holes(v.data), 'cap', close_holes(cap.data))
    # armature
    ad = bpy.data.armatures.new(RIG); arm = bpy.data.objects.new(RIG, ad); bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm; arm.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    def bone(name, head, tail, parent=None):
        eb = ad.edit_bones.new(name); eb.head = head; eb.tail = tail
        if parent: eb.parent = ad.edit_bones[parent]
        return eb
    bone('root', (0, 0, 0), (0, 0, 0.6))
    for k, pn in enumerate(PETALS):
        bm = bmesh.new(); bm.from_mesh(objs[pn].data)
        top = max(bm.verts, key=lambda v: v.co.z).co.copy(); bm.free()
        d = (top - pivots[pn]).normalized()
        bone(pn, pivots[pn], pivots[pn] + d * 0.9, 'root')
    for k, vn in enumerate(VALVES):
        bone(vn, pivots[vn], pivots[vn] + Vector((0, 0, 0.5)), 'root')
        bone(CAPS[k], pivots[CAPS[k]], pivots[CAPS[k]] + Vector((0, 0, 0.4)), vn)
    bone('iris', pivots['iris'], pivots['iris'] + Vector((0, 0.4, 0)), 'root')
    for ln in LIDS:
        sgn = 1 if ln.endswith('up') else -1
        bone(ln, pivots[ln], pivots[ln] + Vector((0, 0, -0.4 * sgn)), 'iris')
    bpy.ops.object.mode_set(mode='OBJECT')
    owner = {'body': 'root', 'iris': 'iris', 'iris_lid_up': 'iris_lid_up', 'iris_lid_down': 'iris_lid_down'}
    for pn in PETALS: owner[pn] = pn
    for k in range(3):
        owner['valve_%d' % k] = 'valve_%d' % k; owner['valve_%d_broken' % k] = 'valve_%d' % k; owner['valve_%d_cap' % k] = CAPS[k]
    for n, o in objs.items():
        o.name = n + '_mesh'
        vg = o.vertex_groups.new(name=owner[n]); vg.add(list(range(len(o.data.vertices))), 1.0, 'REPLACE')
        o.parent = arm; md = o.modifiers.new('Armature', 'ARMATURE'); md.object = arm
        if n.endswith('_broken'): o['hidden_by_default'] = True      # exported as a glTF extra, like the Brute's stump
    for pb in arm.pose.bones: pb.rotation_mode = 'QUATERNION'
    A.init(RIG, chest='root')
    return arm


# ============================================================================================ posing
def put(name, axis=None, deg=0.0, trans=(0, 0, 0), scale=1.0, pivot=None):
    """Pose bone `name`: rotate about a WORLD axis through the bone's rest head, scale about it, then translate (world
    vector), all measured from the rest pose and carried along by the parent's pose (parents must be put first)."""
    arm = A.ARM; b = arm.data.bones[name]; pb = arm.pose.bones[name]
    h = Vector(pivot) if pivot is not None else b.head_local
    R = Matrix.Rotation(math.radians(deg), 4, Vector(axis).normalized()) if axis is not None and deg else Matrix.Identity(4)
    S = Matrix.Scale(scale, 4) if scale != 1.0 else Matrix.Identity(4)
    local = Matrix.Translation(Vector(trans)) @ Matrix.Translation(h) @ R @ S @ Matrix.Translation(-h)
    M = local @ b.matrix_local
    if pb.parent:
        pdelta = pb.parent.matrix @ pb.parent.bone.matrix_local.inverted()
        M = pdelta @ M
    pb.matrix = M
    bpy.context.view_layer.update()


def reset_pose():
    for pb in A.ARM.pose.bones:
        pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
    bpy.context.view_layer.update()


def key(names, frame):
    for n in names:
        pb = A.ARM.pose.bones[n]
        pb.keyframe_insert('rotation_quaternion', frame=frame)
        pb.keyframe_insert('location', frame=frame)
        pb.keyframe_insert('scale', frame=frame)


def petal_deg(k, deg): put(PETALS[k], TAN[k], deg)


def make_action(name, frames, bones, pose_fn):
    """pose_fn(f) puts bones for frame f (0..frames); `bones` are keyed on every frame."""
    act = A.new_action(name)
    for f in range(frames + 1):
        reset_pose(); pose_fn(f); key(bones, f)
    act.frame_start, act.frame_end = 0, frames
    return act


# ---- idle: petals breathe slowly (a quarter-turn apart), valves tremble with the pressure, the iris pulses
def idle_pose(f):
    t = TUNE['idle']; ph = 2 * math.pi * f / t['frames']
    for k in range(4): petal_deg(k, t['petal_mean_deg'] + t['petal_amp_deg'] * math.sin(ph - k * math.pi / 2))
    for k in range(3):
        put(VALVES[k], trans=(0, 0, t['valve_amp_m'] * math.sin(2 * ph + k * 2.1)))
    put('iris', scale=1 + t['iris_amp'] * math.sin(ph + 0.8))


def brace_pose(f):
    t = TUNE['petals_brace']; n = t['frames']; base = TUNE['idle']['petal_mean_deg']
    # hit: snap shut in 3 frames, hold, ease back with one overshoot, home on the idle mean
    if f <= 3: e = ease(f / 3)
    elif f <= 8: e = 1.0
    else:
        u = (f - 8) / (n - 8); e = (1 - ease(u)) * (1 + 0.12 * math.sin(math.pi * u * 2) * (1 - u))
    for k in range(4): petal_deg(k, base + (t['deg'] - base) * e * (1 + 0.04 * (k % 2)))
    put('iris', scale=1 - (1 - t['iris_squint']) * e)


# ---- petals_fall: stagger, each petal cracks, hinges open, drops outward and lands convex side down
def fall_final(k):
    """Final lying pose of petal k: (hinge-edge world translation) so it rests on the floor outside the plinth."""
    t = TUNE['petals_fall']
    me = bpy.data.objects[PETALS[k] + '_mesh'].data
    pv = A.ARM.data.bones[PETALS[k]].head_local
    R = Matrix.Rotation(math.radians(t['land_deg']), 3, TAN[k])
    pts = [pv + R @ (v.co - pv) for v in me.vertices]
    dz = t['floor_clear_m'] - min(p.z for p in pts)
    d = 0.0
    while min(math.hypot(p.x + OUT[k].x * d, p.y + OUT[k].y * d) for p in pts) < t['min_radius_m']: d += 0.02
    return d, dz


FALL = {}


def fall_pose(f):
    t = TUNE['petals_fall']
    for k in range(4):
        if k not in FALL: FALL[k] = fall_final(k)
        d_out, dz = FALL[k]
        v = (f - k * t['stagger_frames']) / t['per_petal_frames']
        base = TUNE['idle']['petal_mean_deg']
        if v <= 0: petal_deg(k, base); continue
        v = min(v, 1.0)
        main = min(v / 0.85, 1.0)
        crack = 0.12
        if main < crack:       # the bolts let go: the petal shudders shut a hair, then heaves
            deg = base - (base + 2.5) * math.sin(math.pi * main / crack) * 0.5
            put(PETALS[k], TAN[k], deg); continue
        u = (main - crack) / (1 - crack)
        deg = base * (1 - ease(u * 3)) + t['land_deg'] * u ** 1.9
        out = d_out * (u ** 0.8)
        w = (v - 0.85) / 0.15
        bounce = 0.10 * math.sin(math.pi * w) if v > 0.85 else 0.0
        put(PETALS[k], TAN[k], deg, trans=(OUT[k].x * out, OUT[k].y * out, dz * (u ** 2.3) + bounce))


# ---- iris_glare: lids fold out, the lens swells and pushes forward, then locks on with two hard pulses
def glare_pose(f):
    t = TUNE['iris_glare']
    if f < 8:                                              # lids close a hair first (anticipation)
        lid = -6.0 * ease(f / 8)
    else:
        u = clamp01((f - 8) / 16)
        lid = -6.0 + (t['lid_open_deg'] + 6.0) * ease(u)
        lid += 3.0 * math.sin(math.pi * clamp01((f - 24) / 10)) * (1 if f > 24 else 0)       # overshoot, then lock
    widen = 1.0 + (t['widen'] - 1.0) * ease(clamp01((f - 6) / 14))
    pulse = 0.05 * (math.exp(-((f - 26) / 1.8) ** 2) + math.exp(-((f - 31) / 1.8) ** 2))      # lock-on pulses
    push = t['push_m'] * ease(clamp01((f - 6) / 14))
    put('iris', scale=widen + pulse, trans=(0, push, 0))
    put('iris_lid_up', X, lid); put('iris_lid_down', X, -lid)


# ---- valve_vent: swell and shake, the cap blows off along its valve's outward direction, the barrel kicks down
def vent_pose_for(k):
    def pose(f):
        t = TUNE['valve_vent']; pop = 10
        o = VOUT[k]
        if f < pop:
            u = f / pop
            shake = 0.02 * math.sin(f * 2.6) * u
            put(VALVES[k], trans=(o.x * shake, o.y * shake, 0), scale=1 + 0.07 * ease(u))
            put(CAPS[k], trans=(0, 0, 0.03 * ease(u)))
            return
        s = (f - pop) / 30.0
        put(VALVES[k], trans=(0, 0, -0.07 * math.exp(-s * 7)), scale=1 + 0.07 * math.exp(-s * 8))
        up = t['up_mps'] * s - 0.5 * 9.8 * s * s
        out = t['out_mps'] * s
        gone = clamp01((f - (TUNE['valve_vent']['frames'] - 4)) / 4)
        # spin about the valve's tangent axis (the cap tumbles away from the valve)
        tang = Vector((-o.y, o.x, 0))
        put(CAPS[k], tang, -360.0 * t['spin_turns'] * s / 1.3, trans=(o.x * out, o.y * out, up + 0.03), scale=max(1 - gone, 0.001))
    return pose


def build_actions():
    acts = {}
    acts['idle'] = make_action('idle', TUNE['idle']['frames'], PETALS + VALVES + ['iris'], idle_pose)
    acts['petals_brace'] = make_action('petals_brace', TUNE['petals_brace']['frames'], PETALS + ['iris'], brace_pose)
    acts['petals_fall'] = make_action('petals_fall', TUNE['petals_fall']['frames'], PETALS, fall_pose)
    acts['iris_glare'] = make_action('iris_glare', TUNE['iris_glare']['frames'], ['iris'] + LIDS, glare_pose)
    for k, n in enumerate(('valve_vent', 'valve_vent_1', 'valve_vent_2')):
        acts[n] = make_action(n, TUNE['valve_vent']['frames'], [VALVES[k], CAPS[k]], vent_pose_for(k))
    for n, a in acts.items(): print('ACTION', n, tuple(a.frame_range), len(A.fcurves(a)), 'fcurves')
    reset_pose()
    return acts


# ============================================================================================ clearance check
def plinth_depth(p):
    hr = math.hypot(p.x, p.y)
    for z0, z1, r in PLINTH:
        if z0 <= p.z < z1: return max(0.0, r - hr)
    return 0.0


def check(acts):
    """Evaluate the real armature on every frame: petals vs floor, plinth and heart; valves vs nothing (they hang free)."""
    dg = bpy.context.evaluated_depsgraph_get()
    worst = {}
    for name in ('idle', 'petals_brace', 'petals_fall'):
        A.use(acts[name]); a = acts[name]
        w = {'floor': 0.0, 'plinth': 0.0, 'heart': 0.0}; zmin = 99.0; rmin = 99.0; zmax_pet = -99.0
        for f in range(int(a.frame_range[0]), int(a.frame_range[1]) + 1):
            bpy.context.scene.frame_set(f); dg = bpy.context.evaluated_depsgraph_get()
            for pn in PETALS:
                ob = bpy.data.objects[pn + '_mesh'].evaluated_get(dg); me = ob.to_mesh()
                for v in me.vertices:
                    p = v.co; zmin = min(zmin, p.z); zmax_pet = max(zmax_pet, p.z)
                    if p.z < 0.6: rmin = min(rmin, math.hypot(p.x, p.y))
                    w['floor'] = max(w['floor'], -p.z)
                    w['plinth'] = max(w['plinth'], plinth_depth(p))
                    w['heart'] = max(w['heart'], HEART_R - (p - C).length)
                ob.to_mesh_clear()
        worst[name] = w
        print('  petals lowest z %.3f highest z %.3f, nearest approach to the axis below z=0.6: %.3f m' % (zmin, zmax_pet, rmin))
        print('CLEARANCE %-13s floor %.3f plinth %.3f heart %.3f (penetration depth m, worst frame)' % (name, w['floor'], w['plinth'], w['heart']))
    return worst


# ============================================================================================ export
def export(arm):
    import numpy  # noqa
    out = os.path.join(REPO, CFG['export']['runtime']); os.makedirs(os.path.dirname(out), exist_ok=True)
    for o in bpy.data.objects: o.select_set(o.type == 'MESH' or o is arm)
    bpy.context.view_layer.objects.active = arm
    kw = dict(filepath=out, use_selection=True, export_animations=True, export_animation_mode='ACTIONS', export_force_sampling=True,
              export_frame_step=1, export_def_bones=False, export_skins=True, export_extras=True)
    bpy.ops.export_scene.gltf(**kw)
    print('[export]', out, os.path.getsize(out), 'bytes')
    bl = os.path.join(REPO, 'art-src', 'enemies', 'boss', 'rig'); os.makedirs(bl, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(bl, 'boss_core_rigged.blend'))
    bpy.ops.wm.save_as_mainfile(filepath=WORK_BLEND)
    return out


def verify(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    fps = bpy.context.scene.render.fps
    a = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes)
    print('VERIFY', os.path.basename(path), 'actions (s)', sorted((x.name, round(x.frame_range[1] / fps, 3)) for x in bpy.data.actions),
          'bones', len(a.data.bones), 'tris(all, incl hidden broken valves)', tris, 'meshes', len(meshes))
    names = {b.name for b in a.data.bones}
    for need in PETALS + VALVES + CAPS + ['iris'] + LIDS + ['root']: assert need in names, 'missing bone ' + need
    bad = [o.name for o in meshes if o.name in names]
    assert not bad, 'mesh named like a bone: %s' % bad
    for want in CFG['actions']['list']:
        assert any(x.name == want['name'] for x in bpy.data.actions), 'missing action ' + want['name']
    print('VERIFY OK')


# ============================================================================================ render (review)
def toon_setup():
    sc = bpy.context.scene
    try: sc.render.engine = 'BLENDER_EEVEE'
    except TypeError: sc.render.engine = 'BLENDER_EEVEE_NEXT'
    sc.view_settings.view_transform = 'Standard'
    sc.render.resolution_x, sc.render.resolution_y = 1280, 720
    sc.eevee.taa_render_samples = 8
    w = bpy.data.worlds.get('comic') or bpy.data.worlds.new('comic'); sc.world = w; w.use_nodes = True
    bg = w.node_tree.nodes.get('Background'); bg.inputs[0].default_value = (0.98, 0.80, 0.55, 1); bg.inputs[1].default_value = 0.65
    core = bpy.data.materials['core']
    img = next((n.image for n in core.node_tree.nodes if n.type == 'TEX_IMAGE' and n.image and 'albedo' in n.image.name.lower()), None)
    img = img or next(n.image for n in core.node_tree.nodes if n.type == 'TEX_IMAGE')
    toon = bpy.data.materials.new('core_toon'); toon.use_nodes = True; nt = toon.node_tree; nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial'); dif = nt.nodes.new('ShaderNodeBsdfDiffuse'); s2r = nt.nodes.new('ShaderNodeShaderToRGB')
    ramp = nt.nodes.new('ShaderNodeValToRGB'); cr = ramp.color_ramp; cr.interpolation = 'CONSTANT'
    cr.elements[0].position = 0.0; cr.elements[0].color = (0.50, 0.42, 0.48, 1)
    cr.elements[1].position = 0.10; cr.elements[1].color = (0.74, 0.70, 0.70, 1)
    e = cr.elements.new(0.40); e.color = (1.0, 0.98, 0.94, 1)
    tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = img
    mul = nt.nodes.new('ShaderNodeMix'); mul.data_type = 'RGBA'; mul.blend_type = 'MULTIPLY'; mul.inputs['Factor'].default_value = 1
    em = nt.nodes.new('ShaderNodeEmission')
    nt.links.new(tex.outputs[0], mul.inputs['A']); nt.links.new(dif.outputs[0], s2r.inputs[0]); nt.links.new(s2r.outputs[0], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], mul.inputs['B']); nt.links.new(mul.outputs['Result'], em.inputs[0]); nt.links.new(em.outputs[0], out.inputs[0])
    glow = bpy.data.materials.new('core_glow_prev'); glow.use_nodes = True; g = glow.node_tree; g.nodes.clear()
    go = g.nodes.new('ShaderNodeOutputMaterial'); ge = g.nodes.new('ShaderNodeEmission')
    ge.inputs[0].default_value = (1.0, 0.70, 0.12, 1); ge.inputs[1].default_value = 2.0; g.links.new(ge.outputs[0], go.inputs[0])
    ink = bpy.data.materials.new('ink'); ink.use_nodes = True; ink.use_backface_culling = True
    n2 = ink.node_tree; n2.nodes.clear(); o2 = n2.nodes.new('ShaderNodeOutputMaterial'); e2 = n2.nodes.new('ShaderNodeEmission')
    e2.inputs[0].default_value = (0.03, 0.02, 0.025, 1); n2.links.new(e2.outputs[0], o2.inputs[0])
    for o in bpy.data.objects:
        if o.type != 'MESH' or o.get('hidden_by_default'): continue
        for i, m in enumerate(o.data.materials):
            o.data.materials[i] = glow if m and m.name.startswith('core_glow') else toon
        o.data.materials.append(ink)
        so = o.modifiers.new('ink', 'SOLIDIFY'); so.thickness = 0.035; so.offset = 1; so.use_flip_normals = True
        so.material_offset = len(o.data.materials) - 1; so.use_rim = False
    for o in bpy.data.objects:
        if o.get('hidden_by_default'): o.hide_render = True
    sd = bpy.data.lights.new('sun', 'SUN'); sd.energy = 3.0; sd.angle = 0.2
    sun = bpy.data.objects.new('sun', sd); sc.collection.objects.link(sun); sun.rotation_euler = (math.radians(50), 0, math.radians(140))
    bpy.ops.mesh.primitive_plane_add(size=400, location=(0, 0, 0)); g_ = bpy.context.object; g_.name = 'ground'
    gm = bpy.data.materials.new('ground_mat'); gm.use_nodes = True; gt = gm.node_tree; gt.nodes.clear()
    go2 = gt.nodes.new('ShaderNodeOutputMaterial'); ge2 = gt.nodes.new('ShaderNodeEmission'); ge2.inputs[0].default_value = (0.83, 0.55, 0.30, 1)
    gt.links.new(ge2.outputs[0], go2.inputs[0]); g_.data.materials.append(gm)


def render(actions, views):
    sc = bpy.context.scene; sc.render.fps = 30
    toon_setup(); A.init(RIG, chest='root')
    R = CFG['render']
    outdir = os.path.join(WORK, 'frames')
    for an in actions:
        A.ARM.animation_data.action = None; reset_pose(); act = A.use(an)
        frames = R['sheet_frames'][an]
        for pn in PETALS: bpy.data.objects[pn + '_mesh'].hide_render = (an == 'iris_glare')   # the glare comes after the petals fell: review it with them off
        for vn in views:
            v = R['views'][vn]
            cd = bpy.data.cameras.new('cam_' + vn); co = bpy.data.objects.new('cam_' + vn, cd); sc.collection.objects.link(co)
            cd.sensor_fit = 'VERTICAL'; cd.angle_y = math.radians(R['fov_deg']); cd.clip_end = 500
            co.location = v['pos']; co.rotation_euler = (Vector(v['aim']) - Vector(v['pos'])).to_track_quat('-Z', 'Y').to_euler()
            sc.camera = co
            d = os.path.join(outdir, '%s_%s' % (an, vn)); os.makedirs(d, exist_ok=True)
            for f in frames:
                sc.frame_set(f); sc.render.filepath = os.path.join(d, 'f_%04d.png' % f)
                bpy.ops.render.render(write_still=True)
            print('RENDERED', an, vn, len(frames), 'frames')


# ============================================================================================ main
steps = RUN.get('steps', ['build', 'check', 'export'])
if 'build' in steps:
    arm = build(); acts = build_actions()
    if 'check' in steps: check(acts)
    if 'export' in steps:
        p = export(arm); verify(p)
    else:
        bpy.ops.wm.save_as_mainfile(filepath=WORK_BLEND)
if 'render' in steps:
    bpy.ops.wm.open_mainfile(filepath=WORK_BLEND)
    render(RUN.get('actions') or [a['name'] for a in CFG['actions']['list']], RUN.get('views') or CFG['render']['player_views'])
