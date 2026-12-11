"""Scrap Kite actions (loaded by tools/rig/steps/actions.py): fly, glide, harpoon_throw, hit_react, death. 30 fps, keyed
from code, one key per frame. A RIGID HINGE rig: every pose is a handful of angles on the hinge bones (root, neck, head,
wing_{L,R}_shoulder, wing_{L,R}_elbow, tail_01, harpoon_winch, harpoon, lift_core); nothing bends, nothing skins.

Pose parameters (all degrees / metres, 0 = the model's rest pose, the raised V):
  rx ry rz  root offset      rp rr ry_  root pitch (+ nose up), roll (+ right side down), yaw
  sh  shoulder raise (+ up; rest elevation is ~50 deg, so -50 = wings flat)       el  elbow raise (+ wing tip up)
  sw  wing sweep forward (+)                                                     hp hy hr  head pitch (+ up), yaw, roll
  tail tail_yaw  tail up (+) / yaw        draw  harpoon drawn back (m)           wn  winch kick (deg)
  cp cr  lift core pendulum pitch / roll
The throw timing follows design/DESIGN.md and the tuning: kite_stop_s 0.2 + kite_windup_s 0.7 = the 0.9 s wings-wide tell
(frames 0-27), then the throw, then recovery. The game's timing drives the animation, never the reverse.
"""
import math
from mathutils import Vector

A = None
X = Y = Z = None
SIDES = (('L', -1), ('R', 1))
KEYS = ('rx', 'ry', 'rz', 'rp', 'rr', 'rw', 'sh', 'el', 'sw', 'hp', 'hy', 'hr', 'tail', 'tyaw', 'draw', 'wn', 'cp', 'cr',
        'sh_r', 'el_r')


def P(**kw):
    d = {k: 0.0 for k in KEYS}
    d.update(kw)
    return d


def pose(p):
    """One pose from a parameter dict, applied parent before child (A.rot turns about world axes through the bone head)."""
    A.reset()
    A.move('root', (p['rx'], p['ry'], p['rz']))
    A.rot('root', Z, p['rw']); A.rot('root', Y, p['rr']); A.rot('root', X, p['rp'])
    A.rot('neck', X, 0.4 * p['hp']); A.rot('neck', Z, 0.4 * p['hy'])
    A.rot('head', X, 0.6 * p['hp']); A.rot('head', Z, 0.6 * p['hy']); A.rot('head', Y, p['hr'])
    for sd, sg in SIDES:
        up = p['sh'] + (p['sh_r'] if sd == 'R' else 0.0)           # sh_r: right wing differs from the left (banking, dying)
        eu = p['el'] + (p['el_r'] if sd == 'R' else 0.0)
        A.rot(f'wing_{sd}_shoulder', Z, sg * p['sw'])
        A.rot(f'wing_{sd}_shoulder', Y, -sg * up)
        A.rot(f'wing_{sd}_elbow', Y, -sg * eu)
    A.rot('tail_01', X, -p['tail']); A.rot('tail_01', Z, p['tyaw'])
    A.rot('harpoon_winch', X, p['wn'])
    A.pb('harpoon').location = (0, -p['draw'], 0)
    A.rot('lift_core', X, p['cp']); A.rot('lift_core', Y, p['cr'])
    A.upd()


def key(f):
    A.key_all(f)


def smooth(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def track(tab, f):
    """tab = [(frame, value), ...]: smoothstep between keys (flat at each key = holds read as holds)."""
    if f <= tab[0][0]:
        return tab[0][1]
    for (f0, v0), (f1, v1) in zip(tab, tab[1:]):
        if f <= f1:
            return v0 + (v1 - v0) * smooth((f - f0) / (f1 - f0))
    return tab[-1][1]


def build_clip(name, frames, fn):
    act = A.new_action(name)
    for f in range(frames + 1):
        pose(fn(f))
        key(f)
    A.fix_quat_continuity(act)
    act.frame_start, act.frame_end = 0, frames
    return act


# ---------------------------------------------------------------- loops
def fly_p(f, n=36):
    ph = 2 * math.pi * f / n
    pitch = 2.0 + 3.0 * math.sin(ph - 0.3)
    return P(rz=0.05 * math.sin(ph), ry=0.02 * math.cos(ph), rp=pitch, rr=1.5 * math.sin(ph),
             sh=-18 + 28 * math.cos(ph), el=-4 + 0.55 * (18 - 28 * math.cos(ph)) + 16 * math.sin(ph), sw=-4 * math.sin(ph + 1.0),
             hp=-0.8 * pitch + 3 * math.sin(ph + 1), hy=8 * math.sin(ph),
             tail=4 + 10 * math.sin(ph - 0.9), tyaw=6 * math.sin(2 * ph - 0.5),
             cp=-pitch + 4 * math.sin(ph - 1.2), cr=2.5 * math.sin(2 * ph))


def glide_p(f, n=60):
    ps = 2 * math.pi * f / n
    pitch = -3.0 + 1.5 * math.sin(2 * ps)
    return P(rz=0.02 * math.sin(ps), rp=pitch, rr=5 * math.sin(ps),
             sh=-14 + 3 * math.sin(ps) + 1.5 * math.sin(2 * ps + 0.6), sh_r=-3 * math.sin(ps) * 2 * 0.5,
             el=8 + 4 * math.sin(ps + 1.0), sw=2 * math.sin(ps + 2.0),
             hp=-0.6 * pitch, hy=14 * math.sin(ps), hr=-0.3 * 5 * math.sin(ps),
             tail=6 + 6 * math.sin(ps - 1.0), tyaw=8 * math.sin(ps),
             cp=-pitch + 2 * math.sin(ps - 0.8), cr=3 * math.sin(ps - 0.5))


def fly():
    return build_clip('fly', 36, fly_p)


def glide():
    return build_clip('glide', 60, glide_p)


# ---------------------------------------------------------------- harpoon_throw
def throw_p(f):
    G = glide_p(0)
    T = lambda tab: track(tab, f)
    clicks = [6 + 3.5 * i for i in range(6)]                # six ratchet clicks across the 0.7 s wind-up (frames 6-27)
    n = sum(1 for c in clicks if f >= int(round(c)))
    draw_tell = 0.3 * n / 6.0
    if f < 27:
        draw = draw_tell
    else:
        draw = T([(27, 0.3), (29, -0.08), (36, -0.08), (60, 0.0), (66, 0.0)])
    wn = 0.0
    for c in clicks:
        d = f - int(round(c))
        if 0 <= d <= 2:
            wn = (3.0, -1.5, 0.5)[d]                         # each click kicks the winch
    tremble = 1.0 if 8 <= f < 27 else 0.0                    # wings and body quiver on the hold (the straining tell)
    q = math.sin(f * 2.3) * tremble
    return P(
        rx=0, ry=T([(0, 0), (6, 0.04), (27, 0.04), (29, -0.15), (36, -0.03), (50, 0), (66, 0)]),
        rz=T([(0, G['rz']), (6, -0.05), (27, -0.06), (29, 0.0), (31, 0.02), (38, 0.10), (52, -0.02), (66, G['rz'])]) + 0.008 * q,
        rp=T([(0, G['rp']), (6, 6), (27, 3), (29, 12), (36, 6), (50, -4), (66, G['rp'])]),
        rr=T([(0, G['rr']), (6, 0), (27, 0), (38, 0), (66, G['rr'])]),
        sh=T([(0, G['sh']), (6, -52), (27, -52), (31, -8), (38, -55), (52, 10), (66, G['sh'])]) + 1.5 * q,
        el=T([(0, G['el']), (6, 46), (27, 46), (30, 20), (38, 44), (52, -10), (66, G['el'])]) + 3.0 * q,
        sw=T([(0, G['sw']), (6, 0), (27, 0), (31, -3), (38, 5), (66, 0)]),
        hp=T([(0, G['hp']), (6, -10), (27, -10), (29, 6), (36, -4), (50, 0), (66, 0)]),
        hy=T([(0, G['hy']), (6, 0), (27, 0), (36, 0), (66, G['hy'])]),
        tail=T([(0, G['tail']), (6, 14), (27, 10), (30, 22), (40, 2), (66, G['tail'])]),
        tyaw=T([(0, G['tyaw']), (6, 0), (27, 0), (66, G['tyaw'])]),
        cp=T([(0, G['cp']), (6, -10), (12, 5), (20, -4), (27, -3), (30, 10), (36, -8), (46, 4), (56, -2), (66, G['cp'])]),
        cr=T([(0, G['cr']), (27, 0), (66, G['cr'])]),
        draw=draw, wn=wn)


def harpoon_throw():
    return build_clip('harpoon_throw', 66, throw_p)


# ---------------------------------------------------------------- hit_react (additive-friendly: rest pose -> flinch -> rest pose)
def hit_p(f):
    T = lambda tab: track(tab, f)
    z = [(0, 0), (2, 1), (5, -0.3), (9, 0)]
    k = T(z)
    return P(ry=-0.10 * k, rz=0.03 * T([(0, 0), (2, 1), (5, -1), (9, 0)]), rp=14 * k,
             sh=16 * k, el=-10 * k, hp=16 * k, tail=18 * k, cp=-14 * k * (1 if f < 4 else -0.6), cr=5 * T([(0, 0), (3, 1), (6, -1), (9, 0)]))


def hit_react():
    return build_clip('hit_react', 9, hit_p)


# ---------------------------------------------------------------- death (the game drives the fall; this is the body language)
def death_p(f):
    G = glide_p(0)
    T = lambda tab: track(tab, f)
    return P(
        rz=T([(0, G['rz']), (24, -0.05), (48, -0.10), (50, -0.20), (53, -0.12), (60, -0.14)]),
        ry=T([(0, 0), (6, -0.08), (24, 0.0), (60, 0.0)]),
        rp=T([(0, G['rp']), (6, 15), (24, -40), (50, -42), (53, -36), (60, -38)]),
        rr=T([(0, G['rr']), (24, 25), (50, 32), (60, 30)]),
        sh=T([(0, G['sh']), (4, 8), (14, -70), (24, -110), (50, -112), (52, -96), (56, -110), (60, -110)]),
        el=T([(0, G['el']), (4, -8), (14, 30), (24, 55), (40, 50), (60, 50)]),
        sh_r=T([(0, 0), (24, 12), (60, 12)]), el_r=T([(0, 0), (24, -12), (60, -12)]),
        sw=T([(0, G['sw']), (24, 10), (60, 10)]),
        hp=T([(0, G['hp']), (10, 22), (24, -35), (50, -40), (60, -38)]),
        hy=T([(0, G['hy']), (24, 12), (60, 12)]),
        tail=T([(0, G['tail']), (10, 30), (24, -30), (50, -35), (60, -30)]),
        tyaw=T([(0, G['tyaw']), (30, 14), (60, 14)]),
        cp=T([(0, G['cp']), (10, 25), (24, -35), (36, 20), (50, -10), (54, 10), (60, 4)]),
        cr=T([(0, G['cr']), (24, 18), (50, -12), (60, -6)]),
        draw=T([(0, 0), (8, -0.1), (60, -0.1)]))


def death():
    return build_clip('death', 60, death_p)


def build(anim_lib, cfg):
    """Called by steps/actions.py. Returns {name: action}."""
    global A, X, Y, Z
    A = anim_lib; X, Y, Z = A.X, A.Y, A.Z
    out = {'fly': fly(), 'glide': glide(), 'harpoon_throw': harpoon_throw(), 'hit_react': hit_react(), 'death': death()}
    A.ARM['run_speed_mps'] = 4.0
    return out
