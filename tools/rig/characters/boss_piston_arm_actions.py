# Boss Piston Arm actions, keyed from code (loaded by tools/rig/steps/actions.py; 30 fps).
# Bones (boss_piston_arm.json): mount (static wall plate) > upper (pivot in the housing) > forearm (elbow) > fist (wrist: palm +
# four fingers) > joint (the amber weakpoint drum, its own bone). piston follows forearm's bracket by a STRETCH_TO constraint.
# Bone local axes = world axes (bones point +Y): +X rotation pitches the arm UP, -X down, +Z yaws the tip toward -X.
# Pose tuple: (rx, ry, rz, lx, ly, lz) degrees / metres on the bone. Wind-ups equal the design's tell times
# (design/DESIGN.md, Final boss, Attacks): slam 1.2 s (36 f), sweep 1.0 s (30 f), jab 0.6 s (18 f, cyan).
import math
from mathutils import Euler

BONES = ('upper', 'forearm', 'fist', 'joint')


def build(A, cfg):
    out = {}

    def pose_frame(pose):
        A.reset()
        for b, v in pose.items():
            v = tuple(v) + (0,) * (6 - len(v))
            pb = A.pb(b)
            pb.rotation_quaternion = Euler([math.radians(a) for a in v[:3]], 'XYZ').to_quaternion()
            pb.location = v[3:6]
        A.upd()

    def make(name, keys, loop=False, linear=(), tell=None):
        act = A.new_action(name)
        rig = A.ARM
        rig['tell'] = 0.0
        for f in sorted(keys):
            pose_frame(keys[f])
            A.key_all(f)
            if tell is not None:
                rig['tell'] = tell(f)
                rig.keyframe_insert('["tell"]', frame=f)
        A.fix_quat_continuity(act)
        if linear: A.set_interp(act, linear, 'LINEAR')
        if loop: A.make_cyclic(act)
        act.frame_range = (min(keys), max(keys))
        rig['tell'] = 0.0
        A.reset()
        out[name] = act

    # ------------------------------------------------------------------ idle: hydraulics breathing, loops at 90 f
    def idle(t):
        s = math.sin
        return {'upper': (1.3 * s(t), 0, 1.0 * s(t + 1.2)), 'forearm': (-2.2 * s(t + 0.7), 0, 0.8 * s(t + 2.0)),
                'fist': (1.5 * s(t + 1.6), 0, 0), 'joint': (-2.5 * s(t + 2.3), 0, 0)}
    k = {}
    for f in range(0, 91, 15):
        k[f] = idle(f / 90 * 2 * math.pi)
    k[90] = k[0]
    make('idle', k, loop=True)

    # ------------------------------------------------------------------ slam: 1.2 s rise, 4 f strike, hard stop, rebound
    RISE = {'upper': (30, 0, 0), 'forearm': (26, 0, 0), 'fist': (14, 0, 0), 'joint': (6, 0, 0)}
    HIT = {'upper': (-3, 0, 0, 0, 0.4, 0), 'forearm': (-14, 0, 0), 'fist': (-30, 0, 0), 'joint': (-6, 0, 0)}
    make('slam', {
        0: {},
        10: {'upper': (6, 0, 0.8), 'forearm': (4, 0, -0.8), 'fist': (2, 0, 0), 'joint': (-2, 0, 0)},      # slow start, small shudder
        22: {'upper': (20, 0, -0.5), 'forearm': (17, 0, 0.5), 'fist': (9, 0, 0), 'joint': (3, 0, 0)},
        36: RISE,                                                                                          # apex = end of the 1.2 s tell
        40: HIT,                                                                                           # 4 frame linear strike, hard stop
        44: {'upper': (2, 0, 0, 0, -0.3, 0), 'forearm': (-7, 0, 0), 'fist': (-22, 0, 0), 'joint': (-3, 0, 0)},   # rebound
        52: {'upper': (-1, 0, 0), 'forearm': (-11, 0, 0), 'fist': (-27, 0, 0), 'joint': (-5, 0, 0)},
        60: {'upper': (-1, 0, 0), 'forearm': (-11, 0, 0), 'fist': (-27, 0, 0), 'joint': (-5, 0, 0)},
        84: {},
    }, linear=(36,))

    # ------------------------------------------------------------------ sweep: 1.0 s wind-up (low, yawed), 14 f swing, stop, overshoot
    LOW = lambda yaw: {'upper': (-8, 0, yaw), 'forearm': (-8, 0, yaw * 0.18), 'fist': (-4, 0, yaw * 0.1), 'joint': (0, 0, 0)}
    make('sweep', {
        0: {},
        8: {'upper': (3, 0, 6), 'forearm': (2, 0, 1), 'fist': (1, 0, 0)},                                   # anticipation lift
        30: LOW(52),                                                                                         # wind-up held at the end of the 1.0 s tell
        44: LOW(-52),                                                                                        # 14 f swing along the floor ring
        48: LOW(-56),                                                                                        # overshoot
        56: LOW(-52),
        84: {},
    }, linear=(30,))

    # ------------------------------------------------------------------ jab: 0.6 s cyan tell (cock back), 3 f punch, hard stop
    COCK = {'upper': (-2, 0, 0, 0, -1.4, 0), 'forearm': (32, 0, 0), 'fist': (-8, 0, 0), 'joint': (-4, 0, 0)}
    HIT = {'upper': (-5, 0, 0, 0, 1.6, 0), 'forearm': (-6, 0, 0), 'fist': (-6, 0, 0), 'joint': (-2, 0, 0)}
    make('jab', {
        0: {},
        18: COCK,                                                                                            # end of the 0.6 s tell
        21: HIT,                                                                                             # 3 f linear strike
        24: {'upper': (-5, 0, 0, 0, 1.2, 0), 'forearm': (-4, 0, 0), 'fist': (-4, 0, 0), 'joint': (-1, 0, 0)},   # overshoot back
        33: {'upper': (-5, 0, 0, 0, 1.2, 0), 'forearm': (-4, 0, 0), 'fist': (-4, 0, 0), 'joint': (-1, 0, 0)},   # hold (the parry window is the game's)
        54: {},
    }, linear=(18,))
    # the preview's cyan ring (rig["tell"], see boss_piston_arm_prep.py) appears at frame 4 and swells until the punch:
    act = out['jab']; A.use(act)
    rig = A.ARM
    for f, v in ((0, 0.0), (3, 0.0), (4, 0.55), (11, 0.8), (18, 1.0), (20, 1.15), (21, 0.0)):
        rig['tell'] = v; rig.keyframe_insert('["tell"]', frame=f)
    rig['tell'] = 0.0
    for fc in A.fcurves(act):
        if fc.data_path == '["tell"]':
            for kp in fc.keyframe_points: kp.interpolation = 'CONSTANT' if kp.co[0] in (3, 20) else 'LINEAR'

    # ------------------------------------------------------------------ retract: phase 1 ends, the arms pull back screaming
    make('retract', {
        0: {},
        4: {'upper': (0.8, 0, 2.2), 'forearm': (0, 0, -1.5), 'fist': (1, 0, 0)},
        8: {'upper': (-0.6, 0, -2.4), 'forearm': (0, 0, 1.5), 'fist': (-1, 0, 0)},
        12: {'upper': (1.0, 0, 2.0), 'forearm': (3, 0, -1.2), 'fist': (1.5, 0, 0)},
        18: {'upper': (4, 0, 0, 0, -0.6, 0), 'forearm': (24, 0, 0), 'fist': (12, 0, 0), 'joint': (6, 0, 0)},
        50: {'upper': (6, 0, 0, 0, -6.0, 0), 'forearm': (46, 0, 0), 'fist': (20, 0, 0), 'joint': (10, 0, 0)},
        66: {'upper': (6, 0, 0, 0, -6.2, 0), 'forearm': (47, 0, 0), 'fist': (21, 0, 0), 'joint': (10, 0, 0)},
    })

    # ------------------------------------------------------------------ die: joint destroyed, spasms, tears loose and hangs off the wall
    make('die', {
        0: {},
        8: {'upper': (3, 0, 4), 'forearm': (-4, 0, -3), 'fist': (3, 0, 0), 'joint': (6, 0, 0)},
        14: {'upper': (-2, 0, -5), 'forearm': (6, 0, 3), 'fist': (-4, 0, 0), 'joint': (-8, 0, 0)},
        20: {'upper': (11, 0, 4, 0, 0.5, 0), 'forearm': (12, 0, -4), 'fist': (7, 0, 0), 'joint': (6, 0, 0)},
        30: {'upper': (14, 0, 5, 0, 0.9, 0.5), 'forearm': (16, 0, -4), 'fist': (9, 0, 0), 'joint': (7, 0, 0)},
        56: {'upper': (-20, 0, 4, 0, 1.6, -0.5), 'forearm': (-8, 0, 3), 'fist': (-6, 0, 0), 'joint': (-6, 0, 0)},
        66: {'upper': (-16, 0, 3, 0, 1.5, -0.5), 'forearm': (-6, 0, 2), 'fist': (-5, 0, 0), 'joint': (-4, 0, 0)},
        84: {'upper': (-18, 0, 3.5, 0, 1.55, -0.5), 'forearm': (-7, 0, 2.5), 'fist': (-5.5, 0, 0), 'joint': (-5, 0, 0)},
    }, linear=(30,))
    return out
