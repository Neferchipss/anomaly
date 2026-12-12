"""Brute actions (loaded by tools/rig/steps/actions.py): idle, walk. 30 fps, keyed from code, one key per frame.
Rigid parts on bones, skinned legs (brute_rig.py). The four legs are two-bone IK solved here (knees forward, like the
sculpt's legs) and keyed as FK; every foot is a world target, so planted feet stay planted whatever the body does.

Pose parameters (degrees / metres, 0 = the model's rest pose):
  rx rz       body offset (sway, drop)      rp rr   body pitch (+ nose up), roll        sp sr sy  spine pitch, roll, yaw (twist)
  hp hy       head pitch (+ up), yaw        gp gy   gatling arm pitch (+ up), yaw        bp br     barrel pitch, roll (own axis)
  tk dk       rear tank / feed drum pitch   feet: {leg id: (dy, lift, hoof_pitch)} relative to the rest ankle position
The Brute is heavy: the walk lowers the whole body 0.17 m (so a 1.1 m stance fits the leg length), every footfall dips the
body fast and lets it rise slowly, the nose and the gun drop a beat after the front feet land, the barrel lags the gun.
Walk = 4-beat lateral gait (RL, FL, RR, FR), 0.8 s cycle, duty 0.62; stance feet move back at exactly travel_mps
(Tuning.brute_walk_speed 2.2), linear keys during stance. 
Attacks (#1005): gatling_sweep (1.0 s spin-up, 2.0 s sweep: Tuning.brute_gatling_spinup_s / _sweep_s), backhand (0.6 s cyan tell),
stomp (0.8 s tell), charge_windup (0.6 s), charge (loop, 12 m/s), wall_stun (2.0 s), hit_react, stagger (1.0 s), death. They are
key poses blended with eased segments (`track`); strikes are 3-frame linear segments, a hard stop and a small overshoot.
"""
import math
from mathutils import Vector, Matrix

A = None
X = Y = Z = None
LEGS = ('FL', 'FR', 'RL', 'RR')
FRONT = ('FL', 'FR')
BODY_PIVOT = Vector((-0.10, 0.20, 1.60))
STATS = {'clamped': 0, 'worst': 0.0}
TRAVEL_MPS = 2.2
KEYS = ('rx', 'rz', 'rp', 'rr', 'sp', 'sr', 'sy', 'hp', 'hy', 'gp', 'gy', 'bp', 'br', 'tk', 'dk')


def P(**kw):
    d = {k: 0.0 for k in KEYS}
    d['feet'] = {}
    d.update(kw)
    return d


def solve_leg(i, target, pitch):
    """Two-bone IK: thigh_i / shin_i reach the world `target` for the ankle (knee toward +Y); hoof_i keeps its rest
    direction pitched by `pitch` degrees about world X (negative = heel up, toe down)."""
    thigh, shin, hoof = f'thigh_{i}', f'shin_{i}', f'hoof_{i}'
    A.upd()
    S = A.wm(thigh).translation.copy()
    L1 = A.ARM.data.bones[thigh].length; L2 = A.ARM.data.bones[shin].length
    T = Vector(target); d = (T - S).length
    dmax = 0.998 * (L1 + L2)
    if d > dmax:
        STATS['clamped'] += 1; STATS['worst'] = max(STATS['worst'], d - dmax)
        T = S + (T - S) * (dmax / d); d = dmax
    u = (T - S) / d
    H = Vector((0, 1, 0))
    v = (H - u * H.dot(u)).normalized()
    a = (L1 * L1 - L2 * L2 + d * d) / (2 * d); h = math.sqrt(max(L1 * L1 - a * a, 0))
    E = S + u * a + v * h
    A._point(thigh, E - S)
    A._point(shin, T - A.wm(shin).translation)
    rd = (A.rest_tail(hoof) - A.rest_head(hoof)).normalized()
    A._point(hoof, Matrix.Rotation(math.radians(pitch), 3, X) @ rd)


def rest_ankle(i):
    return A.rest_head(f'hoof_{i}')


def pose(p):
    A.reset()
    A.move('root', (p['rx'], 0, p['rz']))
    piv = BODY_PIVOT + Vector((p['rx'], 0, p['rz']))
    A.rot('body', Y, p['rr'], piv); A.rot('body', X, p['rp'], piv)
    A.rot('rear_tank', X, p['tk']); A.rot('rear_tank', Y, 0.5 * p['tk'])
    A.rot('spine', Z, p['sy']); A.rot('spine', Y, p['sr']); A.rot('spine', X, p['sp'])
    A.rot('feed_drum', X, p['dk']); A.rot('feed_drum', Y, -0.5 * p['dk'])
    A.rot('head', X, p['hp']); A.rot('head', Z, p['hy'])
    A.rot('gatling', X, p['gp']); A.rot('gatling', Z, p['gy'])
    A.rot('barrel', X, p['bp'])
    if p['br']: A.rotb('barrel', (0, 1, 0), p['br'])                 # barrel cluster roll about its own axis (spin-up)
    for i in LEGS:
        dy, lift, hp = p['feet'].get(i, (0.0, 0.0, 0.0))
        r = rest_ankle(i)
        solve_leg(i, (r.x, r.y + dy, r.z + lift), hp)
    A.upd()


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def build_clip(name, frames, fn):
    act = A.new_action(name)
    for f in range(frames + 1):
        pose(fn(f))
        A.key_all(f)
    A.fix_quat_continuity(act)
    act.frame_start, act.frame_end = 0, frames
    return act


def hit(c, k=0.05):
    """Footfall impulse: 0 at the landing, peak after k of a cycle, then a slow decay (fast down, slow up)."""
    c = c % 1.0
    return (c / k) * math.exp(1 - c / k)


def sn(c, ph=0.0, n=1):
    return math.sin(2 * math.pi * (n * c + ph))


# ---------------------------------------------------------------- idle: 90 frames = 3 s, loop
def idle_p(f, n=90):
    c = f / n
    breath = sn(c, -0.25, 2)                                    # 1.5 s breath, two per loop
    shift = sn(c, -0.35)                                        # 3 s weight shift: right-heavy while the left fore paws
    paw = smooth((c - 0.55) / 0.08) * (1 - smooth((c - 0.70) / 0.08))
    lift = 0.13 * paw
    feet = {'FL': (0.06 * paw, lift, -22 * paw)}
    return P(rx=0.035 * shift, rz=-0.04 + 0.012 * breath - 0.012 * paw, rr=-1.0 * shift, rp=0.5 * sn(c, 0.1),
             sp=1.2 * breath - 1.0 * paw, sr=1.4 * shift, sy=2.5 * sn(c, 0.15) * 0.5,
             hp=2.0 * sn(c, 0.3, 3) - 1.5 * breath + 3.0 * paw, hy=8 * sn(c, 0.0) + 3 * sn(c, 0.2, 3),
             gp=0.8 * breath + 0.8 * sn(c, 0.05, 3), gy=1.2 * sn(c, 0.3), bp=1.0 * sn(c, 0.25, 3),
             tk=1.2 * sn(c, 0.2, 2) + 0.5 * paw, dk=1.0 * sn(c, 0.1, 2) - 0.6 * paw, feet=feet)


def idle():
    return build_clip('idle', 90, idle_p)


# ---------------------------------------------------------------- walk: 24 frames = 0.8 s, loop
OFF = {'RL': 0.0, 'FL': 0.25, 'RR': 0.5, 'FR': 0.75}            # touchdown phase of each foot (4-beat lateral gait)
DUTY = 0.62
LIFT = {'FL': 0.20, 'FR': 0.20, 'RL': 0.22, 'RR': 0.22}


def foot(i, c, n=24):
    stride = TRAVEL_MPS * DUTY * (n / 30.0)                      # metres the planted foot travels: exactly the travel speed
    p = (c - OFF[i]) % 1.0
    if p < DUTY:                                                 # stance: linear, foot slides back at travel_mps relative to the body
        return (stride / 2 - stride * p / DUTY, 0.0, 0.0)
    u = (p - DUTY) / (1 - DUTY)                                  # swing
    return (-stride / 2 + stride * smooth(u), LIFT[i] * math.sin(math.pi * u) ** 1.2, -30 * math.sin(math.pi * u) * (1 - u))


def walk_p(f, n=24):
    c = f / n
    fd = sum(hit(c - OFF[i]) * (0.034 if i in FRONT else 0.024) for i in LEGS)
    fp = sum(hit(c - OFF[i] - 0.05) * (1.0 if i in FRONT else -0.7) for i in LEGS)      # nose drops a beat after the front feet land
    gun = sum(hit(c - OFF[i] - 0.08, 0.07) for i in FRONT)
    sway = sn(c, 0.0)                                                                  # + = weight on the left feet (c ~ 0.25)
    return P(rx=-0.04 * sway, rz=-0.17 - fd + 0.0165, rp=-1.6 * fp, rr=-1.2 * sway,
             sp=0.8 * fp, sr=1.8 * sway, sy=3.0 * sn(c, -0.12),
             hp=-1.2 * fp + 2.0 * sn(c, 0.1, 2), hy=-2.5 * sn(c, 0.05),
             gp=-1.6 * gun + 0.8, gy=-2.0 * sn(c, 0.0), bp=-2.0 * sum(hit(c - OFF[i] - 0.16, 0.08) for i in FRONT),
             tk=-1.5 * sum(hit(c - OFF[i] - 0.12, 0.08) for i in ('RL', 'RR')), dk=1.2 * sum(hit(c - OFF[i] - 0.12, 0.08) for i in FRONT) - 0.5,
             feet={i: foot(i, c, n) for i in LEGS})


def walk():
    return build_clip('walk', 24, walk_p)


# ================================================================ attacks (#1005)
CHARGE_MPS = 12.0
EASE = {'s': smooth, 'l': lambda t: max(0.0, min(1.0, t)), 'o': lambda t: 1 - (1 - max(0.0, min(1.0, t))) ** 2.5,
        'i': lambda t: max(0.0, min(1.0, t)) ** 2.5}


def K(frame, ease='s', feet=None, **kw):
    """Key pose: the pose parameters (0 = rest) at `frame`; `ease` shapes the segment ARRIVING at this key:
    s smooth, l linear (strikes), o fast start / slow end, i slow start / fast end (falls)."""
    return (frame, ease, P(feet=feet or {}, **kw))


def track(keys, f):
    for j in range(len(keys) - 1):
        (fa, _, pa), (fb, eb, pb) = keys[j], keys[j + 1]
        if f <= fb or j == len(keys) - 2:
            u = EASE[eb]((f - fa) / max(fb - fa, 1))
            d = {k: pa[k] + (pb[k] - pa[k]) * u for k in KEYS}
            d['feet'] = {}
            for i in set(pa['feet']) | set(pb['feet']):
                a = pa['feet'].get(i, (0.0, 0.0, 0.0)); b = pb['feet'].get(i, (0.0, 0.0, 0.0))
                d['feet'][i] = tuple(a[n] + (b[n] - a[n]) * u for n in range(3))
            return d


def ramp(f, a, b):
    return smooth((f - a) / float(b - a))


def add(d, **kw):
    for k, v in kw.items(): d[k] += v
    return d


def shape(name, frames, keys, over=None):
    return build_clip(name, frames, lambda f: (over(f, track(keys, f)) if over else track(keys, f)))


# ---------------------------------------------------------------- gatling_sweep: 30 f spin-up, 60 f sweep, 12 f recovery
GS_SPIN, GS_END, GS_N = 30, 90, 102


def _gs_roll(f):
    """Barrel roll in degrees: 0 -> 45 deg/frame over the spin-up, held through the sweep, coasting down after."""
    tot = 0.0
    for k in range(f):
        w = 45.0 * (min(k, GS_SPIN) / GS_SPIN) ** 2 if k < GS_SPIN else (45.0 if k < GS_END else 45.0 * max(0.0, 1 - (k - GS_END) / 10.0))
        tot += w
    return tot % 360.0


def gatling_sweep():
    keys = [K(0),
            K(8, rz=-0.09, rp=-2.5, sp=-2, hp=-3, gp=5, gy=14, sy=3, tk=2, dk=-1.5),
            K(GS_SPIN, rz=-0.12, rp=-3.0, sp=-3, hp=-4, gp=7, gy=28, sy=9, tk=3, dk=-2.5),
            K(GS_END, 'l', rz=-0.12, rp=-3.0, sp=-3, hp=-4, gp=5, gy=-28, sy=-9, tk=3, dk=-2.5),
            K(GS_N)]

    def over(f, d):
        a = ramp(f, 8, GS_SPIN) * 0.6 if f < GS_SPIN else (1.0 if f < GS_END else 1 - ramp(f, GS_END, GS_N))
        add(d, bp=1.3 * a * math.sin(f * 3.3 + 1), gp=0.9 * a * math.sin(f * 2.7), rx=0.012 * a * math.sin(f * 2.9),
            rz=0.008 * a * math.sin(f * 3.7), dk=0.8 * a * math.sin(f * 2.3), tk=0.6 * a * math.sin(f * 2.1 + 2))
        d['br'] = _gs_roll(f)
        return d
    return shape('gatling_sweep', GS_N, keys, over)


# ---------------------------------------------------------------- backhand: 18 f tell (cyan), 3 f strike, hard stop, recovery
def backhand():
    back = dict(rz=-0.05, rp=2.5, sp=-5, sy=18, hp=5, hy=14, gp=10, gy=48, bp=-3, tk=-1.5, dk=1.5, rr=-2)
    keys = [K(0),
            K(15, **back),
            K(18, 'l', **back),                                                    # hold: the tell peaks
            K(21, 'l', rz=-0.09, rp=-3, sp=6, sy=-22, hp=-2, hy=-12, gp=2, gy=-52, bp=2, tk=2, dk=-2, rr=4),
            K(24, 'o', rz=-0.08, rp=-2, sp=5, sy=-25, hp=-2, hy=-14, gp=1, gy=-60, bp=3, tk=2.5, dk=-2.5, rr=4.5),   # overshoot
            K(29, rz=-0.08, rp=-2, sp=5, sy=-22, hp=-2, hy=-12, gp=1, gy=-54, bp=2, tk=2, dk=-2, rr=4),
            K(52)]
    return shape('backhand', 52, keys)


# ---------------------------------------------------------------- stomp: 24 f rear up (0.8 s), 3 f slam, rebound
def stomp():
    up = {'FL': (0.04, 0.40, -26), 'FR': (0.04, 0.38, -26)}
    down = {'FL': (0.10, 0.0, 0), 'FR': (0.10, 0.0, 0)}
    keys = [K(0),
            K(10, rz=-0.05, rp=5, sp=-2, gp=4, feet={'FL': (0.02, 0.18, -14)}),
            K(24, rz=-0.02, rp=15, sp=-6, hp=8, gp=15, bp=3, tk=-3, dk=-2, feet=up),
            K(27, 'l', rz=0.0, rp=16, sp=-6, hp=8, gp=15, bp=3, tk=-3, dk=-2, feet=up),                  # hold
            K(30, 'l', rz=-0.20, rp=-7, sp=5, hp=-6, gp=-5, bp=-4, tk=3, dk=2.5, feet=down),             # slam
            K(36, 'o', rz=-0.06, rp=2, sp=-1, hp=1, gp=2, bp=1, tk=-1, dk=0.8, feet=down),
            K(58)]

    def over(f, d):
        k = 1 - ramp(f, 30, 40) if f >= 30 else 0.0
        return add(d, rz=0.012 * k * math.sin(f * 2.6), bp=1.5 * k * math.sin(f * 2.2))
    return shape('stomp', 58, keys, over)


# ---------------------------------------------------------------- charge: wind-up 18 f (0.6 s), then a gallop loop at 12 m/s
def charge_windup():
    keys = [K(0),
            K(10, rz=-0.20, rp=-6, sp=3, hp=-14, gp=-5, bp=-2, tk=2, dk=-1),
            K(18, 'i', rz=-0.34, rp=-9, sp=5, hp=-18, gp=-8, bp=-3, tk=3, dk=-1.5)]

    def over(f, d):
        s = max(0.0, math.sin(f / 18.0 * math.pi * 4)) if f < 14 else 0.0       # the left fore paws the ground twice
        d['feet'] = {'FL': (0.0, 0.14 * s, -20 * s)} if s else {}
        return d
    return shape('charge_windup', 18, keys, over)


G_OFF = {'FL': 0.0, 'FR': 0.08, 'RL': 0.50, 'RR': 0.58}
G_DUTY = 0.30
G_N = 14


def gallop_foot(i, c):
    stride = CHARGE_MPS * G_DUTY * (G_N / 30.0)
    p = (c - G_OFF[i]) % 1.0
    if p < G_DUTY:
        return (stride / 2 - stride * p / G_DUTY, 0.0, 0.0)
    u = (p - G_DUTY) / (1 - G_DUTY)
    return (-stride / 2 + stride * smooth(u), 0.34 * math.sin(math.pi * u) ** 1.2, -35 * math.sin(math.pi * u) * (1 - u))


def charge_p(f):
    c = f / G_N
    return P(rz=-0.40 + 0.05 * sn(c, 0.1, 2), rp=-9 + 4.0 * sn(c, 0.0), rr=1.0 * sn(c, 0.0, 2), sp=5 - 2 * sn(c, 0.0),
             hp=-18 + 3 * sn(c, 0.1, 2), gp=-8 + 2 * sn(c, 0.3, 2), bp=-3 * sn(c, 0.15, 2), tk=2 + 2.0 * sn(c, 0.2, 2),
             dk=-1.5 + 1.5 * sn(c, 0.0, 2), feet={i: gallop_foot(i, c) for i in LEGS})


def charge():
    return build_clip('charge', G_N, charge_p)


# ---------------------------------------------------------------- wall_stun: 2.0 s (60 f): impact, rebound, dazed with the rear end up, recovery
def wall_stun():
    ch = charge_p(0)
    ch['feet'] = {}
    keys = [(0, 's', ch),
            K(3, 'l', rz=-0.52, rp=-14, sp=8, hp=-26, gp=-10, bp=-4, tk=5, dk=-3),                 # crunch into the wall
            K(10, 'o', rz=-0.18, rp=8, sp=-5, hp=20, gp=16, bp=3, tk=-6, dk=4),                    # rebound
            K(20, rz=-0.30, rp=-5, sp=3, hp=-30, gp=-12, bp=-2, tk=8, dk=-2, rr=1),                # sag: rear end up, tank tilted out
            K(46, rz=-0.30, rp=-5, sp=3, hp=-30, gp=-12, bp=-2, tk=8, dk=-2, rr=1),
            K(60)]

    def over(f, d):
        z = ramp(f, 14, 24) * (1 - ramp(f, 40, 50))
        return add(d, rr=3.0 * z * sn(f / 30.0), hy=10 * z * sn(f / 30.0, 0.2), rx=0.05 * z * sn(f / 30.0),
                   hp=3 * z * sn(f / 15.0), tk=1.5 * z * sn(f / 20.0, 0.3))
    return shape('wall_stun', 60, keys, over)


# ---------------------------------------------------------------- hit_react: 0.3 s flinch from rest and back
def hit_react():
    keys = [K(0),
            K(3, 'o', rz=-0.05, rp=2.0, sp=-2.5, hp=6, gp=4, bp=1, tk=-1.5, dk=1.0, rr=1.0),
            K(9)]
    return shape('hit_react', 9, keys)


# ---------------------------------------------------------------- stagger: 1.0 s (parry), drum and tank stay in view
def stagger():
    hold = dict(rz=-0.14, rp=10, sp=-6, hp=14, gp=18, bp=3, tk=-4, dk=3, rr=4)
    keys = [K(0),
            K(5, 'o', **hold),
            K(22, **hold),
            K(30)]

    def over(f, d):
        z = ramp(f, 5, 10) * (1 - ramp(f, 20, 26))
        return add(d, rr=1.5 * z * sn(f / 17.0), hy=5 * z * sn(f / 21.0, 0.2), gp=1.5 * z * sn(f / 13.0), rz=0.012 * z * sn(f / 11.0))
    return shape('stagger', 30, keys, over)


# ---------------------------------------------------------------- death: buckle, collapse, settle on the ground and hold (no pop)
def death():
    splay = {'FL': (0.18, 0.0, 0), 'FR': (0.22, 0.0, 0), 'RL': (-0.12, 0.0, 0), 'RR': (-0.14, 0.0, 0)}
    half = {i: tuple(0.5 * x for x in v) for i, v in splay.items()}
    low = dict(rz=-0.70, rp=-9, rr=7, sp=7, sr=3, hp=-30, hy=8, gp=-24, gy=6, bp=-5, tk=5, dk=-5)
    keys = [K(0),
            K(8, 'o', rz=-0.10, rp=8, sp=-6, hp=14, gp=16, tk=-4, dk=3, rr=3),
            K(30, 'i', rz=-0.45, rp=-4, sp=3, hp=-8, gp=-6, tk=2, dk=-2, rr=5, feet=half),
            K(40, 'i', feet=splay, **low),
            K(46, 'o', feet=splay, **dict(low, rz=-0.64, rp=-7, hp=-26)),                    # one small bounce on the ground
            K(58, feet=splay, **low),
            K(72, 's', feet=splay, **low)]
    return shape('death', 72, keys)


def attack_actions():
    return {'gatling_sweep': gatling_sweep(), 'backhand': backhand(), 'stomp': stomp(), 'charge_windup': charge_windup(),
            'charge': charge(), 'wall_stun': wall_stun(), 'hit_react': hit_react(), 'stagger': stagger(), 'death': death()}


def build(anim_lib, cfg):
    """Called by steps/actions.py. Returns {name: action}."""
    global A, X, Y, Z, TRAVEL_MPS
    A = anim_lib; X, Y, Z = A.X, A.Y, A.Z
    TRAVEL_MPS = next(a['travel_mps'] for a in cfg.sub('actions.list') if a['name'] == 'walk')
    global CHARGE_MPS
    CHARGE_MPS = next(a['travel_mps'] for a in cfg.sub('actions.list') if a['name'] == 'charge')
    pose(P())                                                    # rest pose check: the IK must reproduce the rest pose
    worst = max((A.wm(f'shin_{i}').translation - (A.rest_tail(f'thigh_{i}'))).length for i in LEGS)
    print("REST-IK knee error (m)", round(worst, 5))
    out = {'idle': idle(), 'walk': walk()}
    out.update(attack_actions())
    print("IK clamped feet", STATS['clamped'], "worst overshoot (m)", round(STATS['worst'], 4))
    return out
