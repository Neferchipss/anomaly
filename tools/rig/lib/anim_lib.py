"""Posing and keying helpers for coded animation (tools/rig/steps/actions.py loads a character's actions module,
which builds its poses with these). Blender world axes: X = character's right, Y = forward, Z = up.
Bone naming the helpers assume: foot_ik_L/R, knee_pole_L/R, toe_L/R, upperarm/forearm/hand_L/R (controls.py makes them),
and a chest bone (default spine_03) for the arm solver's heading frame."""
import bpy, math
from mathutils import Vector, Matrix, Quaternion
ARM = None
CHEST = 'spine_03'
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
def init(rig_name, chest='spine_03'):
    global ARM, CHEST
    ARM = bpy.data.objects[rig_name]; CHEST = chest
    for pb in ARM.pose.bones: pb.rotation_mode = 'QUATERNION'
    return ARM
def upd(): bpy.context.view_layer.update()
def pb(n): return ARM.pose.bones[n]
def wm(n): return ARM.matrix_world @ pb(n).matrix
def rot(n, axis, deg, pivot=None):
    """Rotate bone n about WORLD axis through its head (or pivot)."""
    upd()
    M = wm(n); h = M.translation if pivot is None else Vector(pivot)
    R = Matrix.Translation(h) @ Matrix.Rotation(math.radians(deg), 4, Vector(axis).normalized()) @ Matrix.Translation(-h)
    pb(n).matrix = ARM.matrix_world.inverted() @ R @ M
    upd()
def rotb(n, axis, deg):
    """Rotate about an axis given in the bone's CURRENT local frame (x = bone side axis, y = along bone)."""
    upd(); a = wm(n).to_3x3().normalized() @ Vector(axis); rot(n, a, deg)
def move(n, v):
    upd(); M = wm(n); M.translation += Vector(v); pb(n).matrix = ARM.matrix_world.inverted() @ M; upd()
def reset():
    for p in ARM.pose.bones:
        p.location = (0, 0, 0); p.rotation_quaternion = (1, 0, 0, 0); p.scale = (1, 1, 1)
    upd()
def rest_head(n): return ARM.data.bones[n].head_local.copy()
def rest_tail(n): return ARM.data.bones[n].tail_local.copy()
def place_foot(sd, ball, heel_up=0.0, yaw=0.0, toe_bend=0.0):
    """Put foot_ik so the ball of the foot sits at `ball` (world), heel raised by heel_up deg about the ball."""
    b = ARM.data.bones[f'foot_ik_{sd}']
    rb = b.tail_local
    R = Matrix.Rotation(math.radians(yaw), 4, Z) @ Matrix.Rotation(math.radians(-heel_up), 4, X)
    M = Matrix.Translation(Vector(ball)) @ R @ Matrix.Translation(-rb) @ b.matrix_local
    pb(f'foot_ik_{sd}').matrix = M
    upd()
    if toe_bend:
        rot(f'toe_{sd}', X, toe_bend)   # +: toes bend up relative to a raised heel
def place_pole(sd, pos):
    b = ARM.data.bones[f'knee_pole_{sd}']
    pb(f'knee_pole_{sd}').matrix = Matrix.Translation(Vector(pos) - b.head_local) @ b.matrix_local
    upd()
def foot_rest_ball(sd): return rest_tail(f'foot_ik_{sd}')
# ---------- keying
def key_all(frame, scale_bones=()):
    for p in ARM.pose.bones:
        p.keyframe_insert('rotation_quaternion', frame=frame)
        p.keyframe_insert('location', frame=frame)
        if p.name in scale_bones or p.name.startswith('claw'):
            p.keyframe_insert('scale', frame=frame)
def new_action(name):
    """A fresh action (an old one of the same name is replaced, so the step can be re-run)."""
    ARM.animation_data_create()
    old = bpy.data.actions.get(name)
    if old: bpy.data.actions.remove(old)
    act = bpy.data.actions.new(name); act.use_fake_user = True
    ARM.animation_data.action = act
    return act
def use(act):
    """Make `act` the rig's action (Blender 5 also needs a slot)."""
    if isinstance(act, str): act = bpy.data.actions[act]
    ARM.animation_data_create(); ARM.animation_data.action = act
    if getattr(ARM.animation_data, 'action_slot', 1) is None and len(getattr(act, 'slots', [])):
        ARM.animation_data.action_slot = act.slots[0]
    return act
def fcurves(act):
    """All fcurves of an action (Blender 5 layered actions or legacy)."""
    out = []
    if hasattr(act, 'layers') and len(act.layers):
        for L in act.layers:
            for s in L.strips:
                for cb in s.channelbags: out += list(cb.fcurves)
    else:
        out = list(act.fcurves)
    return out
def fix_quat_continuity(act):
    """Flip quaternion keys into the same hemisphere as the previous key (per bone)."""
    by = {}
    for fc in fcurves(act):
        if fc.data_path.endswith('rotation_quaternion'):
            by.setdefault(fc.data_path, {})[fc.array_index] = fc
    for path, d in by.items():
        if len(d) < 4: continue
        n = len(d[0].keyframe_points); prev = None
        for i in range(n):
            q = Quaternion([d[k].keyframe_points[i].co[1] for k in range(4)])
            if prev is not None and q.dot(prev) < 0:
                q.negate()
                for k in range(4): d[k].keyframe_points[i].co[1] = q[k]
            prev = q
        for k in range(4): d[k].update()
def set_interp(act, frames, interp='LINEAR', bones=None, easing=None):
    """Set interpolation for the segment starting at each key in `frames`."""
    for fc in fcurves(act):
        if bones and not any(f'"{b}"' in fc.data_path for b in bones): continue
        for kp in fc.keyframe_points:
            if int(round(kp.co[0])) in frames:
                kp.interpolation = interp
                if easing: kp.easing = easing
def handles(act, frame, htype='AUTO_CLAMPED', bones=None):
    for fc in fcurves(act):
        if bones and not any(f'"{b}"' in fc.data_path for b in bones): continue
        for kp in fc.keyframe_points:
            if int(round(kp.co[0])) == frame:
                kp.handle_left_type = htype; kp.handle_right_type = htype
        fc.update()
def make_cyclic(act):
    for fc in fcurves(act):
        if not any(m.type == 'CYCLES' for m in fc.modifiers): fc.modifiers.new('CYCLES')
def flatten_handles(act, frame, bones=None, ease_in=1.0, ease_out=1.0):
    """Hold-style key: flat (zero-slope) handles -> ease in and out of the pose."""
    for fc in fcurves(act):
        if bones and not any(f'"{b}"' in fc.data_path for b in bones): continue
        for kp in fc.keyframe_points:
            if int(round(kp.co[0])) == frame:
                kp.handle_left_type = 'FREE'; kp.handle_right_type = 'FREE'
                y = kp.co[1]
                kp.handle_left = (kp.handle_left[0], y); kp.handle_right = (kp.handle_right[0], y)
        fc.update()
# ---------- target-driven arm posing (authoring aid: result is still keyed as FK rotations)
def _point(n, direction):
    """Minimal-arc rotate bone n so it points along world `direction`."""
    upd(); M = wm(n); cur = (M.col[1].to_3d()).normalized(); d = Vector(direction).normalized()
    ax = cur.cross(d)
    if ax.length < 1e-6: return
    rot(n, ax, math.degrees(cur.angle(d)))
def chest_R():
    """Heading-only frame of the chest (yaw of the torso, gravity stays up) for authoring arm targets."""
    full = wm(CHEST).to_3x3().normalized() @ ARM.data.bones[CHEST].matrix_local.to_3x3().inverted()
    fwd = full @ Vector((0, 0, 1)) * 0.0 + full @ Vector((0, 1, 0))
    up_ref = full @ Vector((0, 0, 1))
    # chest is pitched forward a lot; use the chest's up vector projected on the ground as 'forward'
    h = Vector((up_ref.x, up_ref.y, 0)) if Vector((up_ref.x, up_ref.y)).length > 0.2 else Vector((fwd.x, fwd.y, 0))
    yaw = math.atan2(-h.x, h.y)
    return Matrix.Rotation(yaw, 3, 'Z')
def aim_arm(sd, wrist_off, elbow_hint, hand_dir=None, twist=0.0, k=0.55):
    """wrist_off / elbow_hint / hand_dir are in the chest's rest frame (x right, y fwd, z up); x is mirrored for L."""
    sg = -1 if sd == 'L' else 1
    mir = lambda v: Vector((v[0] * sg, v[1], v[2]))
    Rc = chest_R()
    S = wm(f'upperarm_{sd}').translation.copy()
    L1 = ARM.data.bones[f'upperarm_{sd}'].length; L2 = ARM.data.bones[f'forearm_{sd}'].length
    T = S + Rc @ mir(wrist_off)
    d = (T - S).length; dmax = 0.985 * (L1 + L2)
    if d > dmax: T = S + (T - S) * (dmax / d); d = dmax
    u = (T - S) / d
    H = Rc @ mir(elbow_hint)
    v = (H - u * H.dot(u)).normalized()
    a = (L1 * L1 - L2 * L2 + d * d) / (2 * d); h = math.sqrt(max(L1 * L1 - a * a, 0))
    E = S + u * a + v * h
    _point(f'upperarm_{sd}', E - S)
    if twist: rotb(f'upperarm_{sd}', (0, 1, 0), twist)
    _point(f'forearm_{sd}', T - wm(f'forearm_{sd}').translation)
    # held claw: by default the wrist stays straight so the gauntlet lies along the forearm;
    # an explicit claw direction is only blended in by k (limits wrist break against the rigid gauntlet)
    fdir = (T - wm(f'forearm_{sd}').translation).normalized()
    if hand_dir is not None:
        hd = (Rc @ mir(hand_dir)).normalized()
        _point(f'hand_{sd}', (fdir * (1 - k) + hd * k).normalized())
    else:
        _point(f'hand_{sd}', fdir)
