# Boss Siphon Cable actions, keyed from code (loaded by tools/rig/steps/actions.py; 30 fps).
# Bones (boss_siphon_cable.json): seg_01 .. seg_10 (rigid 1.5 m segments, seg_01 is the chain root) > clamp, hanging down -Z;
# anchor (the amber weakpoint mesh) and anchor_broken (the torn fixing) are separate root bones: the snap swaps them by scale.
# Each joint bends in two world-ish axes: pitch about X (+ = the segment swings toward +Y, the player) and roll about Y (sway in X).
# Rigid segments only: no cloth, no soft body; the whip is a delayed wave of per-joint bends. Bends are INTRINSIC (each joint
# rotates in the frame of its parent), so a joint's bend is its angle to the neighbour; it is capped at MAX_BEND.
# Wind-up equals the design's tell (design/DESIGN.md, Final boss, Attacks): lash 0.5 s = 15 f, cyan on the tip.
import math
from mathutils import Euler, Vector

N = 10                       # segments; joint index 0..9 = seg_01..seg_10, 10 = clamp
MAX_BEND = 14.0              # degrees between two neighbours: more and the rigid boxes shear into each other
HIDDEN = 0.001
FLOOR_Z = -17.0              # hall.anchor_height_m


def sm(t):
    t = max(0.0, min(1.0, t)); return t * t * (3 - 2 * t)


def build(A, cfg):
    out = {}
    names = [f'seg_{i:02d}' for i in range(1, N + 1)] + ['clamp']
    R = A.pb('seg_01').bone.matrix_local.to_3x3().to_quaternion()           # every segment bone has the same rest orientation
    Ri = R.inverted()
    report = {}

    def pose_frame(bends, drop=0.0, broken=False):
        A.reset()
        for i, n in enumerate(names):
            p, r = bends[i] if i < len(bends) else (0.0, 0.0)
            p = max(-MAX_BEND, min(MAX_BEND, p)); r = max(-MAX_BEND, min(MAX_BEND, r))
            pb = A.pb(n); pb.rotation_mode = 'QUATERNION'
            pb.rotation_quaternion = Ri @ Euler((math.radians(p), math.radians(r), 0), 'XYZ').to_quaternion() @ R
        if drop:
            A.pb('seg_01').location = Ri @ Vector((0, 0, -drop))
        a, b = (HIDDEN, 1.0) if broken else (1.0, HIDDEN)
        A.pb('anchor').scale = (a, a, a); A.pb('anchor_broken').scale = (b, b, b)
        A.upd()
        # clearance: no bone tail may reach the floor (the rigid chain cannot stretch, so this is just a guard)
        low = min((A.ARM.matrix_world @ pbn.tail).z for pbn in A.ARM.pose.bones if pbn.name in names)
        return low

    def make(name, fn, frames, loop=False, step=1, tell=None, const_at=()):
        act = A.new_action(name)
        rig = A.ARM
        rig['tell'] = 0.0
        lows = []; worst = 0.0
        fl = list(range(0, frames + 1, step))
        for f in fl:
            bends, drop, broken = fn(f)
            lows.append(pose_frame(bends, drop, broken))
            worst = max(worst, max(max(abs(p), abs(r)) for p, r in bends))
            A.key_all(f, scale_bones=('anchor', 'anchor_broken'))
            if tell is not None:
                rig['tell'] = tell(f); rig.keyframe_insert('["tell"]', frame=f)
        A.fix_quat_continuity(act)
        if const_at: A.set_interp(act, const_at, 'CONSTANT', bones=['anchor', 'anchor_broken'])
        if loop: A.make_cyclic(act)
        act.frame_range = (0, frames)
        rig['tell'] = 0.0
        A.reset()
        report[name] = (round(min(lows) - FLOOR_Z, 2), round(worst, 1))
        print("CHECK", name, "lowest bone tail above the floor (m):", report[name][0], "| largest raw bend (deg, capped at", MAX_BEND, "):", report[name][1])
        out[name] = act

    # ------------------------------------------------------------------ idle: slow heavy sway from the ceiling, loops at 120 f (4 s)
    def idle(f):
        w = 2 * math.pi * f / 120.0
        b = []
        for i in range(N + 1):
            p = 1.15 * math.sin(w - 0.40 * i) + 0.40 * math.sin(2 * w - 0.9 * i + 1.0)     # a slow wave travelling down
            r = 0.85 * math.sin(w - 0.33 * i + 1.7)                                         # sway across, a quarter beat later
            b.append((p, r))
        return b, 0.0, False
    make('idle', idle, 120, loop=True, step=3)

    # ------------------------------------------------------------------ lash: 0.5 s cyan tell (draw back), whip down, crack, recoil
    WIND = [-8.0, -6.5, -6.0, -5.5, -5.0, -5.0, -5.0, -5.0, -5.0, -5.0, -6.0]     # drawn back toward -Y (C-curve), cum ~ -62 deg
    STRIKE = [8.0, 5.0, 3.5, 2.5, 1.8, 1.3, 1.0, 1.0, 1.0, 1.0, 1.0]             # leans toward the player, cum ~ +26 deg
    T0, WHIP = 15.0, 3.5                                                           # wind-up ends at f15; each joint's whip takes 3.5 f (linear)

    def lash(f):
        b = []
        for i in range(N + 1):
            s = T0 + 0.5 * i; e = s + WHIP                        # the whip runs down the chain: joint 0 first, the tip last
            if f <= T0:
                t = f / T0                                         # slow heavy draw back (ease in, a touch of anticipation dip)
                v = WIND[i] * sm(t) + 0.8 * math.sin(math.pi * min(1.0, t * 3)) * (1 if t < 0.34 else 0)
                r = 1.0 * sm(t)                                    # a little twist as it winds
            elif f < s:
                v, r = WIND[i], 1.0
            elif f < e:
                u = (f - s) / WHIP                                 # linear strike: no easing
                v = WIND[i] + (STRIKE[i] - WIND[i]) * u; r = 1.0 * (1 - u)
            else:
                d = f - e
                fade = 1 - sm((f - 50) / 28.0)                     # settles to the rest pose by f78
                g = math.exp(-d / 9.0) * math.cos(2 * math.pi * d / 34.0)
                v = STRIKE[i] * g * fade
                if i >= 8:                                         # crack: the tip flicks past the lean, then back
                    v += (16.0 if i == N else 5.0) * math.sin(math.pi * min(1.0, d / 7.0)) * math.exp(-d / 12.0) * fade
                r = 0.0
            b.append((v, r))
        return b, 0.0, False
    cyan = lambda f: 0.0 if f < 2 else (0.35 + 0.4 * sm((f - 2) / 13.0) if f <= 15 else (0.95 if f <= 19 else 0.0))
    make('lash', lash, 78, tell=cyan)

    # ------------------------------------------------------------------ snap: anchor destroyed, the cable whips free and hangs dead
    LIMP = [3.0, -2.0, 2.5, -1.5, 2.0, -2.0, 1.5, -1.0, 1.0, -0.5, 2.0]            # the dead hang: a slack, slightly crooked line
    LIMP_ROLL = [-1.5, 1.0, -1.0, 1.5, -1.0, 1.0, -1.5, 1.0, -0.5, 1.0, 0.5]

    def snap(f):
        b = []
        broken = f >= 5
        d0 = f - 5.0
        drop = 0.0
        if d0 > 0: drop = 0.6 * (1 - math.exp(-d0 / 4.0) * math.cos(2 * math.pi * d0 / 18.0))
        for i in range(N + 1):
            if f < 5:                                              # the hit: the taut cable shivers
                a = f / 5.0
                p = 1.6 * a * math.sin(f * 1.7 - 0.5 * i); r = 0.0
            else:
                d = d0 - 0.8 * i                                   # the whip-free wave runs down the chain from the top
                amp = min(10.0, 3.0 + 0.9 * i)
                wave = math.exp(-d / 12.0) * math.sin(2 * math.pi * d / 22.0) if d > 0 else 0.0
                settle = sm((f - 5) / 40.0)                        # limp offsets come in as the swing dies
                p = amp * wave + LIMP[i] * settle
                r = 0.6 * amp * (math.exp(-d / 12.0) * math.sin(2 * math.pi * (d + 4.0) / 22.0) if d > 0 else 0.0) + LIMP_ROLL[i] * settle
            b.append((p, r))
        return b, drop, broken
    make('snap', snap, 96, const_at=(4,))
    return out
