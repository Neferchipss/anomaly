"""Jackal Claw actions (loaded by tools/rig/steps/actions.py): idle, run, claw_attack, 30 fps, keyed from code.
Held claws (the hand grips the gauntlet peg; the whole claw follows the hand bone). Timing notes in
art-src/enemies/jackal_claw/rig/CODED-ANIM-REPORT.md. Still missing for the game: hit_react, stagger, death, and the
2-swipe combo with a ~0.5 s cyan tell per swipe (design/DESIGN.md) - follow-up tasks.
"""
import math
from mathutils import Vector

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
    for sd, sg in SIDES:
        A.rot(f'clavicle_{sd}', X, -g(p, f'clav_{sd}') * 0.3); A.rot(f'clavicle_{sd}', Y, -sg * g(p, f'clav_{sd}'))
        A.aim_arm(sd, p.get(f'wrist_{sd}', ST_WRIST), p.get(f'elbow_{sd}', ST_ELBOW), p.get(f'hdir_{sd}', ST_HDIR), g(p, f'uatw_{sd}'))
        A.rotb(f'hand_{sd}', (1, 0, 0), g(p, f'hand_{sd}'))     # wrist flex = the whole claw tilts
        A.rotb(f'hand_{sd}', (0, 1, 0), g(p, f'htw_{sd}'))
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

# =====================================================================  CLAW ATTACK (40 f = 1.33 s)
def claw_attack():
    act = A.new_action('claw_attack')
    idle0 = P()
    pre = P(drop=0.05, hpitch=5, sp3=3, hdpitch=4, wrist_R=(0.22, 0.18, -0.40), hdir_R=(0.25, 0.6, -0.75),
            wrist_L=(0.18, 0.12, -0.42), hdir_L=(0.2, 0.7, -0.6))          # tiny counter-move first
    brk = P(drop=0.11, hx=0.03, hy=-0.03, hyaw=-12, hroll=2, sp2yaw=-8, sp3yaw=-10, nyaw=8, hdyaw=12,
            clav_R=14, wrist_R=(0.40, 0.05, 0.05), elbow_R=(1, -0.3, -0.6), hdir_R=(0.5, -0.1, 1.0),
            wrist_L=(0.32, 0.22, -0.32), elbow_L=(1, -0.4, -0.3), hdir_L=(0.45, 0.85, -0.25), hand_L=-6)
    coil = P(drop=0.13, hx=0.05, hy=-0.05, hyaw=-20, hroll=4, hpitch=-4, sp2yaw=-14, sp3yaw=-18, sp3=-4, sp3roll=6,
             nyaw=14, hdyaw=20, hdpitch=4, npitch=-4,
             clav_R=22, wrist_R=(0.22, -0.15, 0.40), elbow_R=(1, 0.2, -0.6), hdir_R=(0.1, -0.45, 1.0),
             wrist_L=(0.40, 0.07, -0.28), elbow_L=(1, -0.3, -0.3), hdir_L=(0.72, 0.65, -0.22), hand_L=4, clav_L=4)
    coil_x = dict(coil); coil_x.update(drop=0.14, hyaw=-24, sp3yaw=-22, wrist_R=(0.20, -0.20, 0.42),
             hdir_R=(0.05, -0.6, 1.0), hdpitch=6, wrist_L=(0.40, 0.11, -0.26), hdir_L=(0.78, 0.6, -0.2), hand_L=8)
    smear = P(drop=0.12, hx=0.02, hy=0.02, hyaw=4, hpitch=10, sp2yaw=4, sp3yaw=6, sp3=8, nyaw=-2, hdyaw=-2,
              clav_R=10, wrist_R=(0.45, 0.30, 0.0), elbow_R=(0.3, -0.4, -1), hdir_R=(0.5, 1.0, 0.05), stretch_R=1.5,
              wrist_L=(0.30, -0.05, -0.42), hdir_L=(0.3, 0.3, -0.9), hand_L=-10)
    impact = P(drop=0.15, hx=-0.04, hy=0.09, hyaw=14, hroll=-4, hpitch=16, sp2yaw=8, sp3yaw=10, sp3=10, sp3roll=-6,
               nyaw=-10, hdyaw=-12, hdpitch=-4, npitch=-8,
               clav_R=-4, wrist_R=(-0.05, 0.50, -0.25), elbow_R=(1, 0, 0.4), hdir_R=(-0.5, 0.8, -0.45), stretch_R=0.9,
               wrist_L=(0.32, -0.25, -0.38), elbow_L=(1, -0.3, 0.3), hdir_L=(0.3, -0.6, -0.6), hand_L=-14)
    over = dict(impact); over.update(hyaw=19, sp3yaw=15, hpitch=19, wrist_R=(-0.15, 0.46, -0.32), hdir_R=(-0.6, 0.55, -0.6),
               stretch_R=1.0, drop=0.16, wrist_L=(0.34, -0.30, -0.34), hdir_L=(0.35, -0.75, -0.45), hand_L=-20)
    settle = dict(impact); settle.update(stretch_R=1.0, hyaw=13, wrist_R=(-0.04, 0.50, -0.27), drop=0.145,
               wrist_L=(0.30, -0.22, -0.40), hdir_L=(0.3, -0.5, -0.7), hand_L=-8)
    rec = P(drop=0.09, hx=-0.02, hy=0.04, hyaw=8, hpitch=6, sp3yaw=6, sp3=4, nyaw=-4, hdyaw=-5,
            wrist_R=(0.20, 0.30, -0.38), elbow_R=(1, -0.6, 0), hdir_R=(0.2, 0.85, -0.5),
            wrist_L=(0.22, 0.10, -0.42), hdir_L=(0.3, 0.5, -0.8))
    keys = [(0, idle0), (4, pre), (8, brk), (12, coil), (15, coil_x), (16, coil_x), (17, smear), (18, impact), (20, over),
            (25, settle), (31, rec), (40, idle0)]
    for f, p in keys:
        build_body(p); key(f, BODY)
    # footwork: the front (left) foot steps in during the wind-up, back out on recovery
    st = stance_feet()
    def foot(sd, dy=0.0, dz=0.0, dx=0.0, hu=0.0):
        b, h, yw, t = st[sd]; return (b + Vector((dx, dy, dz)), h + hu, yw, t)
    fkeys = [(0, {'L': foot('L'), 'R': foot('R')}),
             (5, {'L': foot('L', dy=0.03, dz=0.0, hu=10), 'R': foot('R')}),
             (8, {'L': foot('L', dy=0.12, dz=0.09, hu=5), 'R': foot('R', hu=6)}),
             (11, {'L': foot('L', dy=0.2, dx=-0.03), 'R': foot('R', dy=-0.02, hu=8)}),
             (16, {'L': foot('L', dy=0.2, dx=-0.03), 'R': foot('R', dy=-0.02, hu=12)}),
             (18, {'L': foot('L', dy=0.2, dx=-0.03), 'R': foot('R', dy=-0.02, hu=30)}),
             (25, {'L': foot('L', dy=0.2, dx=-0.03), 'R': foot('R', dy=-0.02, hu=22)}),
             (29, {'L': foot('L', dy=0.2, dx=-0.03), 'R': foot('R', dy=0.0, hu=4)}),
             (33, {'L': foot('L', dy=0.09, dz=0.07, hu=8), 'R': foot('R')}),
             (37, {'L': foot('L'), 'R': foot('R')}),
             (40, {'L': foot('L'), 'R': foot('R')})]
    build_body(idle0)
    for f, fd in fkeys:
        place_feet(fd); key(f, FEET)
    finish(act, False)
    # timing polish: holds ease in/out, strike is linear and lands on a hard stop
    A.flatten_handles(act, 12); A.flatten_handles(act, 25); A.flatten_handles(act, 40); A.flatten_handles(act, 0)
    A.set_interp(act, {15, 16, 17}, 'LINEAR')
    A.handles(act, 18, 'VECTOR')
    return act


def build(anim_lib, cfg):
    """Called by steps/actions.py. Returns {name: action}."""
    global A, X, Y, Z, arm, BODY
    A = anim_lib; X, Y, Z = A.X, A.Y, A.Z; arm = A.ARM
    BODY = [b.name for b in arm.data.bones if not b.name.startswith(('foot_ik', 'knee_pole', 'toe', 'root', 'piston', 'pack', 'hair'))]
    a1 = idle(); a2, speed = run(); a3 = claw_attack()
    arm['run_speed_mps'] = speed * 30          # render.py scrolls the ground stripes and hair_bake.py moves the air at this speed
    return {'idle': a1, 'run': a2, 'claw_attack': a3}
