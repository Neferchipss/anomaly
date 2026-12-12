"""Jackal Pouncer actions (loaded by tools/rig/steps/actions.py), 30 fps, keyed from code on the Claw's bone layout:
idle, run (circling), pounce (0.7 s crouch tell with the bottles exposed, leap, land), stagger (1.5 s), hit_react, death.
No held weapons (the claw machines are part of the mesh); the back bottles are rigid on spine_03 so they ride every pose.
Timings come from design/DESIGN.md and Tune: tell 0.7 s (21 f), leap flight 0.75 s (22 f), recovery 0.6 s, stagger 1.5 s.
Poses are parameter dicts laid over a hunched stance; feet go through the leg IK (foot_ik / knee_pole).
"""
import math
from mathutils import Vector

A = None
X = Y = Z = None
SIDES = (('L', -1), ('R', 1))
BODY = []
FEET = [f'{n}_{s}' for s in 'LR' for n in ('foot_ik', 'knee_pole', 'toe')]


def g(p, k, d=0.0): return p.get(k, d)


def body(p):
    """A parameter pose over the hunched stance. Rotations are world-axis degrees, parent first."""
    A.reset()
    lean = g(p, 'lean', 1.0)
    A.move('hips', (g(p, 'hx'), 0.03 * lean + g(p, 'hy'), -g(p, 'drop', 0.08) + g(p, 'hz')))
    A.rot('hips', Z, g(p, 'hyaw')); A.rot('hips', Y, g(p, 'hroll')); A.rot('hips', X, -(6 * lean + g(p, 'hpitch')))
    A.rot('spine_01', X, -(7 * lean + g(p, 'sp1'))); A.rot('spine_02', X, -(8 * lean + g(p, 'sp2'))); A.rot('spine_03', X, -(6 * lean + g(p, 'sp3')))
    A.rot('spine_02', Z, g(p, 'twist') * 0.5); A.rot('spine_03', Z, g(p, 'twist') * 0.5); A.rot('spine_03', Y, g(p, 'sroll'))
    A.rot('neck', X, 12 * lean + g(p, 'npitch')); A.rot('neck', Z, g(p, 'nyaw'))
    A.rot('head', X, 10 * lean + g(p, 'hdpitch')); A.rot('head', Z, g(p, 'hdyaw')); A.rotb('head', (0, 1, 0), g(p, 'hdroll'))
    for sd, sg in SIDES:
        A.rot(f'clavicle_{sd}', X, g(p, f'clav_{sd}'))
        A.rot(f'upperarm_{sd}', X, g(p, f'au_{sd}', 10)); A.rot(f'upperarm_{sd}', Y, sg * -g(p, f'abd_{sd}', 0))
        A.rotb(f'forearm_{sd}', (1, 0, 0), g(p, f'fb_{sd}', 22)); A.rot(f'hand_{sd}', X, g(p, f'hf_{sd}'))
    A.upd()


def stance_feet(dy=0.0, dz=0.0):
    out = {}
    for sd, sg in SIDES:
        out[sd] = (A.foot_rest_ball(sd) + Vector((sg * 0.03, dy, dz)), 0.0, -sg * 8, 0.0)
    return out


def feet(f):
    """f: side -> (ball_world, heel_up_deg, yaw_deg, toe_deg)."""
    for sd, sg in SIDES:
        if sd not in f: continue
        ball, hu, yaw, toe = f[sd]
        A.place_foot(sd, ball, heel_up=hu, yaw=yaw)
        A.place_pole(sd, Vector(ball) + Vector((sg * 0.10, 0.75, 0.5)))
        A.pb(f'toe_{sd}').rotation_quaternion = (1, 0, 0, 0); A.upd()
        if toe: A.rotb(f'toe_{sd}', (1, 0, 0), toe)


def key(frame, bones):
    for n in bones:
        p = A.pb(n)
        p.keyframe_insert('rotation_quaternion', frame=frame, group=n)
        p.keyframe_insert('location', frame=frame, group=n)


def finish(act, cyclic):
    A.fix_quat_continuity(act)
    if cyclic: A.make_cyclic(act)


def cosi(keys, f):
    for (f0, v0), (f1, v1) in zip(keys, keys[1:]):
        if f0 <= f <= f1:
            t = (f - f0) / (f1 - f0) if f1 > f0 else 0
            return v0 + (v1 - v0) * (0.5 - 0.5 * math.cos(math.pi * t))
    return keys[-1][1]


def interp_pose(keys, f):
    """keys: [(frame, pose dict)], same numeric fields: eased blend of every field between neighbouring keys."""
    for (f0, p0), (f1, p1) in zip(keys, keys[1:]):
        if f0 <= f <= f1:
            t = (f - f0) / (f1 - f0) if f1 > f0 else 0; t = 0.5 - 0.5 * math.cos(math.pi * t)
            ks = set(p0) | set(p1)
            return {k: g(p0, k, DEF.get(k, 0.0)) + (g(p1, k, DEF.get(k, 0.0)) - g(p0, k, DEF.get(k, 0.0))) * t for k in ks}
    return dict(keys[-1][1])


DEF = {'lean': 1.0, 'drop': 0.08, 'au_L': 10, 'au_R': 10, 'fb_L': 22, 'fb_R': 22}


def idle_pose(f, L=75):
    b = math.sin(2 * math.pi * 2 * f / L)                 # two breaths per loop
    s = math.sin(2 * math.pi * f / L)                      # weight shift
    hy = cosi([(0, 0), (15, 0), (18, 28), (30, 26), (34, -22), (52, -20), (58, 4), (62, 0), (75, 0)], f)   # head scan
    hr = cosi([(0, 0), (34, 0), (38, -10), (52, -9), (60, 0), (75, 0)], f)
    tw = math.sin(2 * math.pi * (f - 6) / L)
    return dict(hx=0.02 * s, hz=0.006 * b, hroll=-2 * s, sp2=-1.5 * b, sp3=-2 * b, sroll=1.2 * s, twist=0.2 * hy,
                npitch=-1.0 * b, nyaw=0.3 * hy, hdyaw=0.5 * hy, hdroll=hr, hdpitch=1.5 * b,
                clav_L=2 * b, clav_R=2 * b, au_L=10 + 2.5 * tw, au_R=10 - 2.5 * tw, abd_L=2 + 1.5 * b, abd_R=2 + 1.5 * b,
                fb_L=22 + 3 * math.sin(2 * math.pi * 3 * f / L), fb_R=22 + 3 * math.sin(2 * math.pi * 3 * (f - 9) / L))


# =====================================================================  IDLE (75 f = 2.5 s loop)
def idle():
    act = A.new_action('idle'); L = 75
    for f in range(0, L + 1, 3):
        body(idle_pose(f % L if f < L else 0)); key(f, BODY)
    body(idle_pose(0)); feet(stance_feet())
    for f in (0, L): key(f, FEET)
    finish(act, True)
    return act


# =====================================================================  RUN (circling, 16 f cycle)
def run():
    act = A.new_action('run')
    C = 16; ST = 6; SW = 0.8; SPEED = SW / ST                 # planted feet slide back SW m during a 6-frame stance
    rest = {sd: A.foot_rest_ball(sd) for sd, _ in SIDES}
    swing = [(0, -SW / 2, 0.065, 40), (2, -SW / 2 - 0.05, 0.25, 70), (4, -0.15, 0.42, 60), (7, 0.30, 0.32, 15), (9, SW / 2 + 0.02, 0.12, 0), (10, SW / 2, 0.065, 0)]

    def leg(f, sd, sg):
        ph = (f - (0 if sd == 'L' else C / 2)) % C
        x = sg * 0.04
        if ph <= ST:
            return (rest[sd] + Vector((x, SW / 2 - SPEED * ph, 0.0)), max(0, (ph - 3.5)) / (ST - 3.5) * 40, -sg * 4, 0)
        t = ph - ST
        for a, b in zip(swing, swing[1:]):
            if a[0] <= t <= b[0]:
                u = (t - a[0]) / (b[0] - a[0]); u = u * u * (3 - 2 * u)
                y = a[1] + (b[1] - a[1]) * u; z = a[2] + (b[2] - a[2]) * u; hu = a[3] + (b[3] - a[3]) * u
                return (Vector((rest[sd].x + x, rest[sd].y + y, z)), hu, -sg * 4, 0)
    for f in range(0, C + 1):
        w = 2 * math.pi * f / C
        hz = 0.05 * math.cos(4 * math.pi * (f - 7) / C)              # up in the flight phases, down at mid-stance
        p = dict(lean=1.3, drop=0.10, hz=hz, hy=0.03, hroll=5 + 3 * math.sin(w), hyaw=-8 * math.cos(w), twist=7 * math.cos(w),
                 hpitch=3, sp3=2, hdyaw=18, nyaw=6, hdpitch=-3, hdroll=-5, npitch=-3)
        for sd, sg in SIDES:
            s = math.sin(w) * (1 if sd == 'R' else -1)                  # arm swings against its leg
            p[f'au_{sd}'] = 18 + 30 * s; p[f'fb_{sd}'] = 40 - 14 * s; p[f'abd_{sd}'] = 8; p[f'clav_{sd}'] = 3 * s
        body(p); key(f, BODY)
        feet({sd: leg(f, sd, sg) for sd, sg in SIDES}); key(f, FEET)
    finish(act, True)
    for fc in A.fcurves(act):                                           # planted feet: linear, so there is no slide
        if 'foot_ik' in fc.data_path and fc.data_path.endswith('location'):
            st0 = 0 if '_L"' in fc.data_path else C // 2
            for kp in fc.keyframe_points:
                if (kp.co[0] - st0) % C < ST: kp.interpolation = 'LINEAR'
            fc.update()
    return act, SPEED


# =====================================================================  POUNCE (66 f = 2.2 s)
# 0-21 crouch tell (0.7 s, rising whistle), 21-24 launch, 24-46 leap (0.75 s), 46-50 land, 50-66 recover.
def pounce():
    act = A.new_action('pounce')
    idle0 = idle_pose(0)
    crouch1 = dict(idle0, lean=1.5, drop=0.20, hy=-0.05, hpitch=4, sp3=6, hdpitch=-10, npitch=-6, au_L=36, au_R=36, abd_L=14, abd_R=14, fb_L=50, fb_R=50)
    crouch2 = dict(crouch1, lean=1.9, drop=0.30, hy=-0.09, hpitch=8, sp1=4, sp2=6, sp3=8, hdpitch=-14, npitch=-8, au_L=48, au_R=48, abd_L=22, abd_R=22, fb_L=64, fb_R=64, sroll=1)
    coil = dict(crouch2, drop=0.34, hy=-0.12, hz=-0.01, au_L=55, au_R=55, fb_L=72, fb_R=72)
    launch = dict(lean=2.6, drop=0.0, hy=0.10, hz=0.16, hpitch=-4, sp1=6, sp2=6, sp3=6, hdpitch=-18, npitch=-10, au_L=105, au_R=105, abd_L=18, abd_R=18, fb_L=8, fb_R=8)
    air = dict(lean=2.8, drop=-0.10, hy=0.12, hz=0.34, hpitch=-6, sp1=6, sp2=6, sp3=6, hdpitch=-22, npitch=-10, au_L=115, au_R=115, abd_L=26, abd_R=26, fb_L=4, fb_R=4)
    air_end = dict(air, hz=0.18, lean=2.2, au_L=95, au_R=95, hpitch=-2)
    land = dict(lean=1.6, drop=0.26, hy=0.06, hpitch=4, sp3=4, hdpitch=-8, au_L=60, au_R=60, abd_L=14, abd_R=14, fb_L=40, fb_R=40)
    rec = dict(idle0, drop=0.14, hy=0.02, au_L=30, au_R=30, fb_L=34, fb_R=34)
    keys = [(0, idle0), (6, crouch1), (14, crouch2), (20, coil), (21, coil), (24, launch), (27, air), (38, air), (46, air_end), (49, land), (54, land), (60, rec), (66, idle0)]
    for f in sorted({k for k, _ in keys} | set(range(0, 67, 2))):
        body(interp_pose(keys, f)); key(f, BODY)
    # feet: planted and spreading in the crouch, push off, trail behind in the air, reach for the ground, absorb
    st = stance_feet()
    def ft(dy=0.0, dz=0.0, hu=0.0, dx=0.0, toe=0.0):
        return {sd: (st[sd][0] + Vector((sg * dx, dy, dz)), hu, st[sd][2], toe) for sd, sg in SIDES}
    fk = [(0, ft()), (8, ft(dy=-0.05, dx=0.04)), (20, ft(dy=-0.12, dx=0.08, hu=5)), (22, ft(dy=-0.12, dx=0.08, hu=24, toe=-10)),
          (25, ft(dy=-0.20, dz=0.20, hu=50, toe=-20)), (32, ft(dy=-0.40, dz=0.55, hu=42, toe=-10)), (40, ft(dy=-0.30, dz=0.45, hu=30)),
          (46, ft(dy=0.05, dz=0.14, hu=-5)), (48, ft(dy=0.10, dz=0.0, hu=0, dx=0.06)), (54, ft(dy=0.08, dx=0.06)), (60, ft(dy=0.02)), (66, ft())]
    body(idle0)
    for f, d in fk:
        feet(d); key(f, FEET)
    finish(act, False)
    # tell/hold: flat ease on the crouch keys; the launch and the landing are fast
    for fr in (20, 21): A.flatten_handles(act, fr)
    A.set_interp(act, {21, 22, 23}, 'LINEAR')
    return act


# =====================================================================  STAGGER (45 f = 1.5 s hold)
def stagger():
    act = A.new_action('stagger'); idle0 = idle_pose(0)
    jolt = dict(lean=0.2, drop=0.10, hy=-0.10, hz=0.03, hpitch=-8, sp1=-6, sp2=-8, sp3=-6, hdpitch=18, npitch=14, au_L=-20, au_R=-20, abd_L=40, abd_R=40, fb_L=10, fb_R=10)
    slump = dict(lean=1.9, drop=0.30, hy=-0.02, hpitch=6, sp1=8, sp2=8, sp3=8, hdpitch=-14, npitch=-10, hdyaw=10, hdroll=-8, au_L=24, au_R=24, abd_L=14, abd_R=14, fb_L=34, fb_R=34)
    def sway(f):
        s = math.sin(2 * math.pi * (f - 8) / 30)
        return dict(slump, hroll=3 * s, hx=0.02 * s, hdyaw=10 + 4 * s, sp3=8 + 1.5 * s, clav_L=3 * s, clav_R=-3 * s)
    keys = [(0, idle0), (3, jolt), (9, slump)] + [(f, sway(f)) for f in range(12, 37, 4)] + [(41, dict(slump, drop=0.18, lean=1.4, hdpitch=-4)), (45, idle0)]
    for f in sorted({k for k, _ in keys} | set(range(0, 46, 3))):
        body(interp_pose(keys, f)); key(f, BODY)
    st = stance_feet()
    def ft(dy=0.0, dx=0.0, hu=0.0): return {sd: (st[sd][0] + Vector((sg * dx, dy, 0)), hu, st[sd][2], 0) for sd, sg in SIDES}
    body(idle0)
    for f, d in ((0, ft()), (3, ft(dy=-0.14, hu=8)), (9, ft(dy=-0.08, dx=0.07)), (36, ft(dy=-0.08, dx=0.07)), (45, ft())):
        feet(d); key(f, FEET)
    finish(act, False)
    return act


# =====================================================================  HIT REACT (8 f = 0.27 s, idle -> flinch -> idle)
def hit_react():
    act = A.new_action('hit_react'); idle0 = idle_pose(0)
    flinch = dict(idle0, hy=-0.05, hpitch=-6, sp2=-5, sp3=-6, hdpitch=10, npitch=6, hdroll=-6, au_L=-8, au_R=-8, abd_L=14, abd_R=14, clav_L=-6, clav_R=-6)
    keys = [(0, idle0), (2, flinch), (4, dict(flinch, hy=-0.03, hpitch=-3)), (8, idle0)]
    for f in range(0, 9):
        body(interp_pose(keys, f)); key(f, BODY)
    body(idle0); feet(stance_feet())
    for f in (0, 8): key(f, FEET)
    finish(act, False)
    return act


# =====================================================================  DEATH (40 f: buckle, fall forward, rest on the ground)
def death():
    act = A.new_action('death'); idle0 = idle_pose(0)
    hit = dict(idle0, lean=0.4, hy=-0.08, hpitch=-8, sp3=-6, hdpitch=16, npitch=10, au_L=-10, au_R=-10, abd_L=30, abd_R=30)
    buckle = dict(lean=1.8, drop=0.40, hy=0.0, hpitch=10, sp1=6, sp2=8, sp3=8, hdpitch=-6, au_L=30, au_R=30, abd_L=20, abd_R=20, fb_L=40, fb_R=40)
    fall = dict(lean=3.4, drop=0.58, hy=0.20, hz=-0.12, hpitch=26, sp1=10, sp2=10, sp3=10, hdpitch=-6, npitch=-6, hdyaw=16, au_L=60, au_R=60, abd_L=42, abd_R=42, fb_L=18, fb_R=18)
    rest = dict(fall, hy=0.26, hz=-0.14, hdpitch=-2, au_L=70, au_R=70, abd_L=55, abd_R=55, fb_L=10, fb_R=10)
    keys = [(0, idle0), (3, hit), (12, buckle), (24, fall), (32, rest), (40, rest)]
    for f in range(0, 41, 2):
        body(interp_pose(keys, f)); key(f, BODY)
    st = stance_feet()
    def ft(dy=0.0, dx=0.0, hu=0.0): return {sd: (st[sd][0] + Vector((sg * dx, dy, 0)), hu, st[sd][2], 0) for sd, sg in SIDES}
    body(idle0)
    for f, d in ((0, ft()), (3, ft(dy=-0.12)), (12, ft(dy=-0.05, dx=0.05)), (24, ft(dy=0.0, dx=0.10)), (32, ft(dy=0.04, dx=0.12)), (40, ft(dy=0.04, dx=0.12))):
        feet(d); key(f, FEET)
    finish(act, False)
    return act


def build(anim_lib, cfg):
    """Called by steps/actions.py. Returns {name: action}."""
    global A, X, Y, Z, BODY
    A = anim_lib; X, Y, Z = A.X, A.Y, A.Z
    BODY = [b.name for b in A.ARM.data.bones if not b.name.startswith(('foot_ik', 'knee_pole', 'toe', 'root'))]
    a1 = idle(); a2, speed = run(); a3 = pounce(); a4 = stagger(); a5 = hit_react(); a6 = death()
    A.ARM['run_speed_mps'] = speed * 30
    return {'idle': a1, 'run': a2, 'pounce': a3, 'stagger': a4, 'hit_react': a5, 'death': a6}
