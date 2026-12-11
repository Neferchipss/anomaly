"""Brute actions (loaded by tools/rig/steps/actions.py): idle, walk. 30 fps, keyed from code, one key per frame.
Rigid parts on bones, skinned legs (brute_rig.py). The four legs are two-bone IK solved here (knees forward, like the
sculpt's legs) and keyed as FK; every foot is a world target, so planted feet stay planted whatever the body does.

Pose parameters (degrees / metres, 0 = the model's rest pose):
  rx rz       body offset (sway, drop)      rp rr   body pitch (+ nose up), roll        sp sr sy  spine pitch, roll, yaw (twist)
  hp hy       head pitch (+ up), yaw        gp gy   gatling arm pitch (+ up), yaw        bp        barrel pitch
  tk dk       rear tank / feed drum pitch   feet: {leg id: (dy, lift, hoof_pitch)} relative to the rest ankle position
The Brute is heavy: the walk lowers the whole body 0.17 m (so a 1.1 m stance fits the leg length), every footfall dips the
body fast and lets it rise slowly, the nose and the gun drop a beat after the front feet land, the barrel lags the gun.
Walk = 4-beat lateral gait (RL, FL, RR, FR), 0.8 s cycle, duty 0.62; stance feet move back at exactly travel_mps
(Tuning.brute_walk_speed 2.2), linear keys during stance. Attacks come in a follow-up task.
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
KEYS = ('rx', 'rz', 'rp', 'rr', 'sp', 'sr', 'sy', 'hp', 'hy', 'gp', 'gy', 'bp', 'tk', 'dk')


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


def build(anim_lib, cfg):
    """Called by steps/actions.py. Returns {name: action}."""
    global A, X, Y, Z, TRAVEL_MPS
    A = anim_lib; X, Y, Z = A.X, A.Y, A.Z
    TRAVEL_MPS = next(a['travel_mps'] for a in cfg.sub('actions.list') if a['name'] == 'walk')
    pose(P())                                                    # rest pose check: the IK must reproduce the rest pose
    worst = max((A.wm(f'shin_{i}').translation - (A.rest_tail(f'thigh_{i}'))).length for i in LEGS)
    print("REST-IK knee error (m)", round(worst, 5))
    out = {'idle': idle(), 'walk': walk()}
    print("IK clamped feet", STATS['clamped'], "worst overshoot (m)", round(STATS['worst'], 4))
    A.ARM['run_speed_mps'] = TRAVEL_MPS
    return out
