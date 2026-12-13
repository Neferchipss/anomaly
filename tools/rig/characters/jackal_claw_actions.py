"""Jackal Claw actions (loaded by tools/rig/steps/actions.py): idle, run, claw_combo, hit_react, stagger, death,
death_weakpoint, 30 fps, keyed from code.
Held claws (the hand grips the gauntlet peg; the whole claw follows the hand bone). Timing notes in
art-src/enemies/jackal_claw/rig/CODED-ANIM-REPORT.md.
"""
import math
import bpy
import numpy as np
from mathutils import Matrix, Vector

A = None
X = Y = Z = None

# ---------- the Jackal's base stance: a hunched predator ready pose (hips dropped 7 cm, torso ~30 deg forward,
# head pulled up, elbows bent, feet wider and toes out). Every pose below is a parameter dict laid over it.
def stance(drop=0.07, lean=1.0, arms=1.0):
    A.reset()
    A.move('hips', (0, 0.04 * lean, -drop))
    A.rot('hips', X, -8 * lean); A.rot('spine_01', X, -7 * lean); A.rot('spine_02', X, -9 * lean); A.rot('spine_03', X, -8 * lean)
    A.rot('neck', X, 14 * lean); A.rot('head', X, 12 * lean)
    for sd, sg in (('L', -1), ('R', 1)):
        A.rot(f'clavicle_{sd}', X, 6 * arms)
        A.rot(f'upperarm_{sd}', X, 14 * arms); A.rot(f'upperarm_{sd}', Y, -sg * 6 * arms)
        A.rotb(f'forearm_{sd}', (1, 0, 0), 24 * arms); A.rot(f'hand_{sd}', X, 6 * arms)
        b = A.foot_rest_ball(sd)
        A.place_foot(sd, b + Vector((sg * 0.03, 0.0, 0)), yaw=-sg * 8)
        A.place_pole(sd, A.rest_head(f'shin_{sd}') + Vector((sg * 0.06, 0.7, 0)))

SIDES = (('L', -1), ('R', 1))
BODY = []
# held-claw stance targets (chest heading frame, right side; mirrored for L)
ST_WRIST = (0.22, 0.32, -0.30); ST_ELBOW = (1.0, -1.0, -0.3); ST_HDIR = None
FEET = [f'{n}_{s}' for s in 'LR' for n in ('foot_ik', 'knee_pole', 'toe')]
IDLE_POSE = None   # set by idle(): the pose at any idle frame; the reactions start on frame 0

def P(**kw):
    d = dict(drop=0.07, lean=1.0)
    d.update(kw); return d
def g(p, k, d=0.0): return p.get(k, d)

def build_body(p):
    """Apply a parameter pose on top of the hunched stance (body only; feet placed separately)."""
    stance(drop=g(p, 'drop', 0.07), lean=g(p, 'lean', 1.0), arms=0.0)
    A.move('hips', (g(p, 'hx'), g(p, 'hy'), g(p, 'hz')))
    A.rot('hips', Z, g(p, 'hyaw')); A.rot('hips', Y, g(p, 'hroll')); A.rot('hips', X, -g(p, 'hpitch'))
    A.rot('spine_01', X, -g(p, 'sp1')); A.rot('spine_02', X, -g(p, 'sp2')); A.rot('spine_03', X, -g(p, 'sp3'))
    A.rot('spine_02', Z, g(p, 'sp2yaw')); A.rot('spine_03', Z, g(p, 'sp3yaw')); A.rot('spine_03', Y, g(p, 'sp3roll'))
    A.rot('neck', Z, g(p, 'nyaw')); A.rot('neck', X, -g(p, 'npitch'))
    A.rotb('head', (0, 0, 1), 0)
    A.rot('head', Z, g(p, 'hdyaw')); A.rot('head', X, -g(p, 'hdpitch'))
    A.rotb('head', (0, 1, 0), g(p, 'hdroll'))
    # gotcha: anim_lib.chest_R reads the heading off the chest's up vector, so a torso leaning BACK past upright turns
    # the arm targets 180 deg. 'level' poses author the arms in the world frame instead.
    heading = A.chest_R
    if p.get('level'): A.chest_R = lambda: Matrix.Identity(3)
    for sd, sg in SIDES:
        A.rot(f'clavicle_{sd}', X, -g(p, f'clav_{sd}') * 0.3); A.rot(f'clavicle_{sd}', Y, -sg * g(p, f'clav_{sd}'))
        A.aim_arm(sd, p.get(f'wrist_{sd}', ST_WRIST), p.get(f'elbow_{sd}', ST_ELBOW), p.get(f'hdir_{sd}', ST_HDIR), g(p, f'uatw_{sd}'))
        A.rotb(f'hand_{sd}', (1, 0, 0), g(p, f'hand_{sd}'))     # wrist flex = the whole claw tilts
        A.rotb(f'hand_{sd}', (0, 1, 0), g(p, f'htw_{sd}'))
    A.chest_R = heading
    for (bn, ax, deg) in p.get('ops', []):
        A.rot(bn, ax, deg)
    for sd, sg in SIDES:
        s = g(p, f'stretch_{sd}', 1.0)
        A.pb(f'hand_{sd}').scale = (1 / math.sqrt(s), s, 1 / math.sqrt(s))
    A.upd()

def place_feet(f):
    """f: dict side -> (ball_world, heel_up, yaw, toe)."""
    for sd, sg in SIDES:
        if sd not in f: continue
        ball, hu, yaw, toe = f[sd]
        A.place_foot(sd, ball, heel_up=hu, yaw=yaw)
        A.place_pole(sd, Vector(ball) + Vector((sg * 0.10, 0.75, 0.5)))
        A.pb(f'toe_{sd}').rotation_quaternion = (1, 0, 0, 0); A.upd()
        if toe: A.rotb(f'toe_{sd}', (1, 0, 0), toe)

def stance_feet(dx=0.0):
    out = {}
    for sd, sg in SIDES:
        b = A.foot_rest_ball(sd) + Vector((sg * 0.03, 0, 0))
        out[sd] = (b, 0.0, -sg * 8, 0.0)
    return out

def key(frame, bones):
    for n in bones:
        p = A.pb(n)
        p.keyframe_insert('rotation_quaternion', frame=frame, group=n)
        p.keyframe_insert('location', frame=frame, group=n)
        if n.startswith('hand'): p.keyframe_insert('scale', frame=frame, group=n)

def finish(act, cyclic):
    A.fix_quat_continuity(act)
    if cyclic: A.make_cyclic(act)

# =====================================================================  IDLE (75 f = 2.5 s loop)
def idle():
    act = A.new_action('idle')
    L = 75
    # independent layers, each keyed at its own beats (overlapping, never in sync)
    def cos_interp(keys, f):
        for (f0, v0), (f1, v1) in zip(keys, keys[1:]):
            if f0 <= f <= f1:
                t = (f - f0) / (f1 - f0) if f1 > f0 else 0
                t = 0.5 - 0.5 * math.cos(math.pi * t); return v0 + (v1 - v0) * t
        return keys[-1][1]
    breath = [(0, 0), (20, 1), (38, 0), (57, 1), (75, 0)]                      # 2 breaths per loop
    shift = [(0, -1), (34, 1), (75, -1)]                                       # slow weight shift
    hyaw = [(0, 0), (15, 0), (18, 32), (20, 26), (34, 27), (37, -20), (39, -15), (55, -16), (61, 3), (64, 0), (75, 0)]   # scan: snaps + settle
    hroll = [(0, 0), (34, 0), (38, -11), (40, -9), (55, -9), (62, 0), (75, 0)]   # canine head tilt
    claw = [(0, 0), (8, 0), (11, 1), (13, 0.7), (26, 0.9), (30, -0.4), (44, 0), (47, 1), (49, 0.8), (60, 0.1), (75, 0)]
    claw2 = [(0, 0), (14, 0), (17, 1), (19, 0.6), (40, 0.6), (44, -0.3), (58, 0.2), (75, 0)]
    frames = sorted(set([f for k in (breath, shift, hyaw, hroll, claw, claw2) for f, _ in k]))
    def pose_at(f):
        b = cos_interp(breath, f); s = cos_interp(shift, f)
        hy = cos_interp(hyaw, f); hr = cos_interp(hroll, f)
        hy_lag = cos_interp(hyaw, f - 5)      # chest follows the head late (overlap)
        cl = cos_interp(claw, f); cr = cos_interp(claw2, f)
        p = P(hx=0.022 * s, hz=0.006 * b - 0.004 * abs(s), hroll=-2.2 * s, hyaw=1.5 * s,
              sp2=-1.8 * b, sp3=-2.4 * b, sp3roll=1.5 * s, sp3yaw=0.18 * hy_lag,
              npitch=-1.0 * b, nyaw=0.35 * hy, hdyaw=0.55 * hy, hdroll=hr, hdpitch=1.5 * b,
              clav_L=2.5 * b, clav_R=2.5 * b,
              wrist_L=(0.20, 0.24 + 0.015 * s, -0.38 + 0.012 * b), wrist_R=(0.20, 0.24 - 0.015 * s, -0.38 + 0.012 * b),
              hand_L=-7 * cl, hand_R=-7 * cr, htw_L=4 * cl, htw_R=-4 * cr)
        return p
    global IDLE_POSE
    IDLE_POSE = pose_at
    for f in frames:
        build_body(pose_at(f)); key(f, BODY)
    # feet planted the whole loop: only two keys
    build_body(pose_at(0)); place_feet(stance_feet())
    for f in (0, L): key(f, FEET)
    finish(act, True)
    return act

# =====================================================================  RUN (20 f = 0.667 s cycle)
def run():
    act = A.new_action('run')
    C = 20; STANCE = 8
    SPEED = 0.66 / STANCE                     # m per frame the planted ball travels backward
    print("run speed m/s", SPEED * 30, "stride per cycle", SPEED * C)
    def leg_phase_pose(f, sd, sg):
        """Foot ball world position + heel/toe for one leg; left contact at f=0."""
        ph = (f - (0 if sd == 'L' else C / 2)) % C
        x = sg * 0.24
        y0 = 0.31
        if ph <= STANCE:                       # planted: constant-speed slide backwards = zero slide vs ground
            y = y0 - SPEED * ph
            hu = 0.0 if ph < 3.5 else (ph - 3.5) / (STANCE - 3.5) * 52.0
            return Vector((x, y, 0.065)), hu, -sg * 4, hu * 0.9
        swing = [(STANCE, y0 - SPEED * STANCE, 0.065, 52, 45), (10, -0.47, 0.22, 78, 10), (12, -0.40, 0.43, 72, 0),
                 (15, -0.02, 0.36, 18, 0), (18, 0.27, 0.15, -6, 0), (C, y0, 0.065, 0, 0)]
        for a, b in zip(swing, swing[1:]):
            if a[0] <= ph <= b[0]:
                t = (ph - a[0]) / (b[0] - a[0])
                st = t * t * (3 - 2 * t)
                return (Vector((x, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * st)),
                        a[3] + (b[3] - a[3]) * st, -sg * 4, a[4] + (b[4] - a[4]) * st)
    # body keys at the step extremes: contact 0/10, down 2/12, passing 5/15, up 8/18
    bob = {0: -0.035, 2: -0.075, 5: -0.03, 8: 0.025, 10: -0.035, 12: -0.075, 15: -0.03, 18: 0.025, 20: -0.035}
    def body_at(f):
        w = 2 * math.pi * f / C
        sw = math.cos(2 * math.pi * (f - 1.5) / C)            # +1 = R arm forward / L leg forward (just after L contact)
        claw_lag = math.cos(2 * math.pi * (f - 4.5) / C)      # claws trail ~3 frames behind the arm
        head_lag = bob[f] if f in bob else 0
        down = {0: 0.4, 2: 1.0, 5: 0.3, 8: -0.5, 10: 0.4, 12: 1.0, 15: 0.3, 18: -0.5, 20: 0.4}[f]
        hipyaw = -9 * math.cos(w)                              # L hip forward at L contact
        p = P(drop=0.09, lean=1.35, hy=0.03, hz=bob[f], hyaw=hipyaw, hroll=5 * math.sin(w + 0.6),
              hpitch=4 + 2 * down,
              sp2yaw=-0.9 * hipyaw, sp3yaw=-1.1 * hipyaw, sp3roll=-2.5 * math.sin(w + 0.6), sp3=2 * down,
              nyaw=0.4 * 0.8 * hipyaw, hdyaw=0.0, npitch=-4 - 3 * down, hdpitch=-2 - 4 * down + 0,
              clav_L=4 * max(0, -sw), clav_R=4 * max(0, sw))
        for sd, sg in SIDES:
            s = sw * (1 if sd == 'R' else -1)                   # +1 this arm forward
            cl = claw_lag * (1 if sd == 'R' else -1)
            # wrist swings on an arc beside the body; forward arm rises and tucks in, back arm trails out
            k = 0.5 + 0.5 * s
            p[f'wrist_{sd}'] = (0.30 - 0.08 * k, -0.14 + 0.42 * k, -0.33 + 0.0 * k + 0.02 * down)
            p[f'elbow_{sd}'] = (0.8, -1.0, 0.1)
            p[f'hdir_{sd}'] = (0.25, -0.45 + 1.4 * k, 0.05 - 0.45 * k)   # claw trails back, then points ahead
            p[f'hand_{sd}'] = 14 * (cl - s) + 3 * down                     # follow-through lag on the held claw
        return p
    for f in sorted(bob):
        build_body(body_at(f)); key(f, BODY)
    # feet: dense keys during stance (constant speed => no sliding), extremes during swing
    build_body(body_at(0))
    fk = sorted(set(list(range(0, STANCE + 1)) + [10, 12, 15, 18, 20] + [f + 10 for f in range(0, STANCE + 1)] + [0, 2, 5, 8]))
    for f in fk:
        if f > C: continue
        place_feet({sd: leg_phase_pose(f, sd, sg) for sd, sg in SIDES})
        key(f, FEET)
    finish(act, True)
    # stance segments linear in location (planted feet slide at exactly the ground speed)
    for fc in A.fcurves(act):
        if 'foot_ik' in fc.data_path and fc.data_path.endswith('location'):
            sd = 'L' if '_L"' in fc.data_path else 'R'
            st0 = 0 if sd == 'L' else 10
            for kp in fc.keyframe_points:
                ph = (kp.co[0] - st0) % C
                if ph < STANCE: kp.interpolation = 'LINEAR'
            fc.update()
    return act, SPEED

# =====================================================================  CLAW COMBO (62 f = 2.07 s)
# Swipe 1 (right claw) tell 4-19, strike 19-21; swipe 2 (left claw) tell 31-46, strike 46-48. Each tell is 15 f = 0.5 s.
# Wind-ups are held OUT WIDE and HIGH beside the head (x 0.55, z +0.4), never behind it; the strike comes forward and
# in toward the camera (y +0.62, claw pointing along +Y), then a hard stop.
# Gotcha: aim_arm targets live in the chest HEADING frame, so 25-30 deg of torso twist rotates "forward" sideways and the
# strike swings across the body. Square the torso on the strike frame (yaw ~3 deg) and aim near the camera axis: with a
# 68 deg FOV an off-axis claw reaching toward the camera looks like it points outward.
def claw_combo():
    act = A.new_action('claw_combo')
    idle0 = P()
    guard = dict(wrist_L=(0.20, 0.24, -0.38), wrist_R=(0.20, 0.24, -0.38))
    pre = P(drop=0.10, hpitch=4, sp3=3, hdpitch=3, wrist_R=(0.28, 0.14, -0.30), hdir_R=(0.2, 0.3, -0.5),
            wrist_L=(0.20, 0.22, -0.38))
    # ---- swipe 1: right claw
    w1 = P(drop=0.12, hx=0.02, hy=-0.02, hyaw=-12, sp2yaw=-6, sp3yaw=-9, nyaw=6, hdyaw=11, hdpitch=2,
           clav_R=6, wrist_R=(0.52, 0.06, 0.40), elbow_R=(1, -0.3, 0.7), hdir_R=(0.35, -0.1, 1.0),
           wrist_L=(0.22, 0.26, -0.36))
    w1h = dict(w1); w1h.update(drop=0.135, hyaw=-15, sp3yaw=-11, clav_R=9, wrist_R=(0.56, 0.04, 0.45),
           hdir_R=(0.4, -0.15, 1.0), hdyaw=13)
    s1 = P(drop=0.15, hx=-0.02, hy=0.10, hyaw=3, hpitch=12, sp2yaw=1, sp3yaw=2, sp3=8, nyaw=-1, hdyaw=-2,
           clav_R=-2, wrist_R=(0.02, 0.62, -0.10), elbow_R=(1, 0.1, 0.5), hdir_R=(-0.1, 1.0, 0.05),
           wrist_L=(0.22, 0.20, -0.40), hand_L=-6)
    o1 = dict(s1); o1.update(hyaw=5, sp3yaw=3, hpitch=14, hy=0.11, wrist_R=(0.0, 0.66, -0.16), hdir_R=(-0.05, 1.0, -0.1), drop=0.16)
    h1 = dict(s1); h1.update(wrist_R=(0.02, 0.64, -0.12), hdir_R=(-0.08, 1.0, -0.05), hyaw=4, drop=0.155)
    # ---- swipe 2: left claw (mirrored wind-up, torso twists the other way)
    r1 = P(drop=0.12, hy=0.04, hyaw=2, hpitch=5, wrist_R=(0.24, 0.30, -0.34), hdir_R=(0.2, 0.7, -0.5),
           wrist_L=(0.24, 0.30, -0.30), hdir_L=(0.3, 0.2, -0.4))
    w2 = P(drop=0.12, hx=-0.02, hy=-0.02, hyaw=12, sp2yaw=6, sp3yaw=9, nyaw=-6, hdyaw=-11, hdpitch=2,
           clav_L=6, wrist_L=(0.52, 0.06, 0.40), elbow_L=(1, -0.3, 0.7), hdir_L=(0.35, -0.1, 1.0),
           wrist_R=(0.22, 0.28, -0.34))
    w2h = dict(w2); w2h.update(drop=0.135, hyaw=15, sp3yaw=11, clav_L=9, wrist_L=(0.56, 0.04, 0.45),
           hdir_L=(0.4, -0.15, 1.0), hdyaw=-13)
    s2 = P(drop=0.15, hx=0.02, hy=0.10, hyaw=-3, hpitch=12, sp2yaw=-1, sp3yaw=-2, sp3=8, nyaw=1, hdyaw=2,
           clav_L=-2, wrist_L=(0.02, 0.62, -0.10), elbow_L=(1, 0.1, 0.5), hdir_L=(-0.1, 1.0, 0.05),
           wrist_R=(0.22, 0.22, -0.40), hand_R=-6)
    o2 = dict(s2); o2.update(hyaw=-5, sp3yaw=-3, hpitch=14, hy=0.11, wrist_L=(0.0, 0.66, -0.16), hdir_L=(-0.05, 1.0, -0.1), drop=0.16)
    h2 = dict(s2); h2.update(wrist_L=(0.02, 0.64, -0.12), hdir_L=(-0.08, 1.0, -0.05), hyaw=-4, drop=0.155)
    rec = P(drop=0.09, hy=0.03, hyaw=-5, hpitch=6, sp3yaw=-4, sp3=3, wrist_L=(0.22, 0.20, -0.40), hdir_L=(0.3, 0.4, -0.7))
    keys = [(0, idle0), (4, pre), (10, w1), (19, w1h), (20, s1), (21, s1), (23, o1), (27, h1),
            (31, r1), (36, w2), (46, w2h), (47, s2), (48, s2), (50, o2), (54, h2), (59, rec), (66, idle0)]
    for f, p in keys:
        build_body(p); key(f, BODY)
    st = stance_feet()
    def foot(sd, dy=0.0, dz=0.0, dx=0.0, hu=0.0):
        b, h, yw, t = st[sd]; return (b + Vector((dx, dy, dz)), h + hu, yw, t)
    fkeys = [(0, {'L': foot('L'), 'R': foot('R')}),
             (10, {'L': foot('L', dy=0.04, hu=6), 'R': foot('R')}),
             (19, {'L': foot('L', dy=0.04, hu=6), 'R': foot('R')}),
             (21, {'L': foot('L', dy=0.10), 'R': foot('R', dy=0.0, hu=14)}),
             (31, {'L': foot('L', dy=0.10), 'R': foot('R', hu=8)}),
             (46, {'L': foot('L', dy=0.08), 'R': foot('R', dy=0.04, hu=8)}),
             (48, {'L': foot('L', dy=0.08, hu=12), 'R': foot('R', dy=0.12)}),
             (59, {'L': foot('L', dy=0.05), 'R': foot('R', dy=0.06)}),
             (66, {'L': foot('L'), 'R': foot('R')})]
    build_body(idle0)
    for f, fd in fkeys:
        place_feet(fd); key(f, FEET)
    finish(act, False)
    for f in (0, 10, 19, 31, 46, 66): A.flatten_handles(act, f)
    A.flatten_handles(act, 27); A.flatten_handles(act, 54)
    A.set_interp(act, {19, 20, 46, 47}, 'LINEAR')      # the 1-2 frame strikes (19->21, 46->48)
    A.handles(act, 21, 'VECTOR'); A.handles(act, 48, 'VECTOR')
    return act


# =====================================================================  REACTIONS (hit, parry stagger, two deaths)
# All four start on idle's frame 0; hit_react and stagger end on it too.
def over(base, **kw):
    d = dict(base); d.update(kw); return d

def foot_at(sd, dy=0.0, dx=0.0, dz=0.0, hu=0.0, toe=0.0):
    b, h, yw, t = stance_feet()[sd]; return (b + Vector((dx, dy, dz)), h + hu, yw, t + toe)

def planted():
    return {'L': foot_at('L'), 'R': foot_at('R')}

def reaction(name, keys, feet, flat=()):
    """keys: [(frame, pose)], feet: [(frame, {side: foot_at})]."""
    act = A.new_action(name)
    for f, p in keys:
        build_body(p); key(f, BODY)
    for f, fd in feet:
        build_body(keys[0][1]); place_feet(fd); key(f, FEET)
    finish(act, False)
    for f in flat: A.flatten_handles(act, f)
    return act

# ---------- HIT REACT (9 f = 0.3 s): head and chest snap back and aside, claws flare; feet never move (additive-friendly)
def hit_react():
    i = IDLE_POSE(0)
    jolt = over(i, hy=-0.035, hz=-0.028, hpitch=-5, sp3=-9, sp2=-5, sp3yaw=10, sp2yaw=5, npitch=-9, hdpitch=-7,
                hdyaw=13, hdroll=12, clav_L=8, clav_R=12, wrist_L=(0.29, 0.14, -0.31), wrist_R=(0.32, 0.10, -0.25),
                hand_L=-9, hand_R=-13)
    back = over(i, hy=0.012, sp3=3, sp3yaw=-3, hdpitch=4, hdroll=-3, hdyaw=-3)
    return reaction('hit_react', [(0, i), (2, jolt), (3, jolt), (6, back), (9, i)], [(0, planted()), (9, planted())])

# ---------- STAGGER (45 f = 1.5 s, the parry): claws thrown wide, a step back, a dazed sway, recover.
# The head stays level or bowed the whole time so the mask faces the player.
def stagger():
    i = IDLE_POSE(0)
    hit = over(i, drop=0.06, hy=-0.14, hpitch=-9, sp2=-7, sp3=-10, hyaw=14, sp3yaw=15, nyaw=-8, hdyaw=-12, hdpitch=6,
               hdroll=14, clav_R=16, clav_L=10, wrist_R=(0.60, -0.02, 0.22), elbow_R=(1, -0.5, 0.3), hdir_R=(0.8, -0.2, 0.7),
               wrist_L=(0.56, 0.04, -0.06), elbow_L=(1, -0.6, -0.1), hdir_L=(0.9, 0.0, 0.2), hand_R=-14, hand_L=-10)
    daze = over(i, drop=0.16, hy=-0.08, hx=0.05, hpitch=4, sp3=2, hyaw=7, sp3yaw=5, sp3roll=8, nyaw=-4, npitch=-8,
                hdpitch=-10, hdroll=17, hdyaw=-6, wrist_R=(0.42, 0.14, -0.40), wrist_L=(0.40, 0.18, -0.38),
                hdir_R=(0.6, 0.3, -0.6), hdir_L=(0.6, 0.3, -0.6), hand_R=-8, hand_L=-6)
    sway = over(daze, hx=-0.06, hy=-0.05, hyaw=-7, sp3yaw=-5, sp3roll=-8, hroll=-4, nyaw=5, hdroll=-15, hdyaw=8,
                drop=0.18, wrist_R=(0.38, 0.22, -0.40), wrist_L=(0.45, 0.10, -0.36))
    sway2 = over(daze, hx=0.04, hroll=3, hdroll=12, sp3roll=6, drop=0.15)
    gather = over(i, drop=0.11, hpitch=8, sp3=4, hdpitch=4, wrist_R=(0.26, 0.26, -0.36), wrist_L=(0.26, 0.24, -0.36))
    keys = [(0, i), (4, hit), (7, hit), (13, daze), (23, sway), (32, sway2), (38, gather), (45, i)]
    back = {'L': foot_at('L', dy=0.02, dx=-0.05), 'R': foot_at('R', dy=-0.30, dx=0.05)}
    lift = {'L': foot_at('L'), 'R': foot_at('R', dy=-0.16, dz=0.10, hu=22)}
    feet = [(0, planted()), (2, lift), (5, back), (34, back),
            (39, {'L': foot_at('L', dx=-0.02), 'R': foot_at('R', dy=-0.14, dz=0.08, hu=18)}), (45, planted())]
    return reaction('stagger', keys, feet, flat=(0, 45))

def mesh_min_z():
    ob = bpy.data.objects[BODY_MESH]
    ev = ob.evaluated_get(bpy.context.evaluated_depsgraph_get())
    me = ev.to_mesh()
    co = np.empty(len(me.vertices) * 3, dtype=np.float32); me.vertices.foreach_get('co', co)
    M = np.array(ev.matrix_world, dtype=np.float32)
    z = co.reshape(-1, 3) @ M[2, :3] + M[2, 3]
    ev.to_mesh_clear()
    return float(z.min())

def ground(act, blend=8):
    """Shift the root on every frame so the lowest point of the posed mesh is on the floor: no sinking, no float.
    Blended in over the first `blend` frames so frame 0 stays exactly idle's."""
    root = A.pb('root'); offs = []
    for f in range(int(act.frame_range[1]) + 1):
        bpy.context.scene.frame_set(f)
        root.location = (0, 0, 0); A.upd()
        offs.append(-mesh_min_z() * min(1.0, f / blend))
    for f, dz in enumerate(offs):
        bpy.context.scene.frame_set(f)
        root.location = (0, 0, 0); A.upd(); A.move('root', (0, 0, dz))
        root.keyframe_insert('location', frame=f, group='root')
    print(f"GROUND {act.name}: root shift max {max(offs):.3f} min {min(offs):.3f} final {offs[-1]:.3f}")

# ---------- DEATH (48 f = 1.6 s): knees give out, hits its knees, pitches forward onto the claws, face down.
def death():
    i = IDLE_POSE(0)
    jerk = over(i, hy=-0.04, sp3=-8, hdpitch=-10, npitch=-6, hdroll=8, clav_L=8, clav_R=8,
                wrist_R=(0.34, 0.14, -0.26), wrist_L=(0.34, 0.14, -0.26))
    buckle = over(i, drop=0.34, hy=0.02, hpitch=6, sp3=6, hdpitch=16, npitch=8, hdroll=10,
                  wrist_R=(0.30, 0.16, -0.40), wrist_L=(0.30, 0.16, -0.40), hdir_R=(0.4, 0.5, -0.7), hdir_L=(0.4, 0.5, -0.7))
    knees = over(buckle, drop=0.56, hy=-0.12, hpitch=12, sp3=12, hdpitch=24, hdroll=14, wrist_R=(0.40, 0.18, -0.28),
                 wrist_L=(0.40, 0.18, -0.28), hdir_R=(0.7, 0.6, -0.2), hdir_L=(0.7, 0.6, -0.2))
    tip = over(knees, drop=0.60, hy=-0.14, hpitch=30, sp3=8, hdpitch=0, npitch=-6,
               wrist_R=(0.42, 0.34, -0.08), wrist_L=(0.42, 0.34, -0.08), elbow_R=(1, -0.2, 0.6), elbow_L=(1, -0.2, 0.6),
               hdir_R=(0.3, 1.0, 0.0), hdir_L=(0.3, 1.0, 0.0))
    down = over(tip, drop=0.66, hy=-0.20, hpitch=54, sp2=0, sp3=0, npitch=-34, hdpitch=-30, hdroll=34, hdyaw=22,
                wrist_R=(0.44, 0.32, 0.02), wrist_L=(0.46, 0.26, -0.02))
    bounce = over(down, hpitch=48, hdpitch=-36)
    rest = over(down, hpitch=56, hdpitch=-28, hdroll=38)
    keys = [(0, i), (3, jerk), (11, buckle), (18, knees), (21, knees), (27, tip), (33, down), (36, bounce), (41, rest), (48, rest)]
    kn = {'L': foot_at('L', dy=-0.46, dx=-0.03, dz=0.02, hu=65), 'R': foot_at('R', dy=-0.52, dx=0.03, dz=0.02, hu=75)}
    out = {'L': foot_at('L', dy=-0.94, dx=-0.08, dz=0.02, hu=85), 'R': foot_at('R', dy=-1.00, dx=0.10, dz=0.02, hu=88)}
    half = {'L': foot_at('L', dy=-0.10, hu=30), 'R': foot_at('R', dy=-0.16, hu=40)}
    feet = [(0, planted()), (5, planted()), (11, half), (18, kn), (27, kn), (33, out), (48, out)]
    act = reaction('death', keys, feet, flat=(0, 41, 48))
    A.set_interp(act, {27}, 'LINEAR')          # the fall onto the face accelerates into the floor
    ground(act)
    return act

# ---------- WEAKPOINT DEATH (42 f = 1.4 s): the mask is hit (the pop is a game effect on f1-3): the head snaps back,
# the body hangs limp for a beat, then drops onto its seat and topples backwards.
def death_weakpoint():
    i = IDLE_POSE(0)
    snap = over(i, hy=-0.07, hpitch=-8, sp2=-8, sp3=-12, npitch=-30, hdpitch=-38, hdroll=10, clav_L=12, clav_R=12,
                wrist_R=(0.44, 0.02, -0.16), wrist_L=(0.44, 0.02, -0.16), hand_R=-10, hand_L=-10)
    limp = over(snap, drop=0.18, hy=-0.09, hpitch=-6, sp3=-9, npitch=-24, hdpitch=-34, hdroll=16,
                wrist_R=(0.34, 0.06, -0.42), wrist_L=(0.34, 0.06, -0.42), hand_R=0, hand_L=0)
    seat = over(limp, drop=0.58, hy=-0.20, hpitch=-14, sp3=-4, npitch=-6, hdpitch=-10,
                wrist_R=(0.48, 0.10, -0.14), wrist_L=(0.48, 0.10, -0.14), hdir_R=(0.8, 0.6, -0.1), hdir_L=(0.8, 0.6, -0.1))
    fall = over(seat, level=True, drop=0.62, hy=-0.26, hpitch=-52, hdpitch=8, npitch=6, hdroll=20,
                wrist_R=(0.50, 0.08, -0.01), wrist_L=(0.50, 0.04, -0.02), elbow_R=(1, -0.3, 0.2), elbow_L=(1, -0.3, 0.2),
                hdir_R=(0.8, 0.5, -0.1), hdir_L=(0.8, 0.4, -0.1))
    flat = over(fall, drop=0.66, hy=-0.28, hpitch=-78, sp2=0, sp3=0, npitch=4, hdpitch=10, hdroll=26, hdyaw=14,
                wrist_R=(0.52, 0.12, 0.0), wrist_L=(0.52, 0.04, 0.0))
    tipping = over(seat, level=True, drop=0.61, hy=-0.23, hpitch=-32, wrist_R=(0.52, 0.16, 0.06), wrist_L=(0.52, 0.14, 0.06),
                   hdir_R=(0.8, 0.6, 0.1), hdir_L=(0.8, 0.6, 0.1))     # claws swing out over the floor, not through it
    bounce = over(flat, hpitch=-72, hdpitch=4)
    rest = over(flat, hpitch=-80)
    keys = [(0, i), (2, snap), (6, snap), (12, limp), (19, seat), (22, tipping), (25, fall), (29, flat), (32, bounce), (36, rest), (42, rest)]
    step = {'L': foot_at('L'), 'R': foot_at('R', dy=-0.12, hu=10)}
    sit = {'L': foot_at('L', dy=0.22, dx=-0.04), 'R': foot_at('R', dy=0.10, dx=0.04)}
    out = {'L': foot_at('L', dy=0.40, dx=-0.08, dz=0.02, hu=-20), 'R': foot_at('R', dy=0.22, dx=0.10, dz=0.02, hu=-10)}
    feet = [(0, planted()), (6, step), (12, step), (19, sit), (29, out), (42, out)]
    act = reaction('death_weakpoint', keys, feet, flat=(0, 36, 42))
    A.set_interp(act, {19, 22, 25}, 'LINEAR')
    ground(act)
    return act


def build(anim_lib, cfg):
    """Called by steps/actions.py. Returns {name: action}."""
    global A, X, Y, Z, arm, BODY, BODY_MESH
    BODY_MESH = cfg.sub('objects.body', cfg['name'])
    A = anim_lib; X, Y, Z = A.X, A.Y, A.Z; arm = A.ARM
    BODY = [b.name for b in arm.data.bones if not b.name.startswith(('foot_ik', 'knee_pole', 'toe', 'root', 'piston', 'pack', 'hair'))]
    a1 = idle(); a2, speed = run(); a3 = claw_combo()
    more = {a.__name__: a() for a in (hit_react, stagger, death, death_weakpoint)}
    root = A.pb('root')
    for act in (a1, a2, a3, more['hit_react'], more['stagger']):   # root held at rest: a death's drop never leaks in
        A.use(act); root.location = (0, 0, 0); root.rotation_quaternion = (1, 0, 0, 0)
        root.keyframe_insert('location', frame=0, group='root'); root.keyframe_insert('rotation_quaternion', frame=0, group='root')
    arm['run_speed_mps'] = speed * 30          # render.py scrolls the ground stripes and hair_bake.py moves the air at this speed
    return {'idle': a1, 'run': a2, 'claw_combo': a3, **more}
