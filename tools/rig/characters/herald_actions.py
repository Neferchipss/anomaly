# Herald actions (#958), keyed from code with tools/rig/lib/anim_lib.py. idle and walk, both loops (key N == key 0).
# The Herald is a stiff preacher on piston stilts: slow, heavy, nothing floppy. Parameters sit at the top of each action.
import math
from mathutils import Vector

X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
TAU = math.tau


def build(A, cfg):
    acts = {}
    by = {a['name']: a for a in cfg.sub('actions.list', [])}

    def smooth(u):
        u = min(max(u, 0.0), 1.0)
        return u * u * (3 - 2 * u)

    def feet(off):
        """off = {'L': (dy, dz), 'R': (dy, dz), 'pitch': {...}}: put each foot plate by offsets from its rest position."""
        for sd in 'LR':
            dy, dz = off[sd]
            ball = A.foot_rest_ball(sd) + Vector((0, dy, dz))
            A.place_foot(sd, ball, heel_up=off.get('pitch', {}).get(sd, 0.0))

    def upper(p):
        """Hips, spine, head, crown, arms and tarpaulin from a parameter dict; angles in degrees about WORLD axes
        (X: pitch, forward = +, Y: roll, Z: yaw), applied parent first."""
        A.move('hips', (p.get('hx', 0.0), p.get('hy', 0.0), p.get('hz', 0.0)))
        A.rot('hips', Z, p.get('hips_yaw', 0.0)); A.rot('hips', X, p.get('hips_pitch', 0.0)); A.rot('hips', Y, p.get('hips_roll', 0.0))
        A.rot('spine_01', X, p.get('s1_pitch', 0.0)); A.rot('spine_01', Z, p.get('s1_yaw', 0.0))
        A.rot('spine_02', X, p.get('s2_pitch', 0.0)); A.rot('spine_02', Z, p.get('s2_yaw', 0.0))
        A.rot('spine_03', X, p.get('s3_pitch', 0.0)); A.rot('spine_03', Z, p.get('s3_yaw', 0.0)); A.rot('spine_03', Y, p.get('s3_roll', 0.0))
        A.rot('neck', X, p.get('neck_pitch', 0.0)); A.rot('neck', Z, p.get('neck_yaw', 0.0))
        A.rot('head', Z, p.get('head_yaw', 0.0)); A.rot('head', X, p.get('head_pitch', 0.0)); A.rot('head', Y, p.get('head_roll', 0.0))
        A.rot('crown', Y, p.get('crown_roll', 0.0)); A.rot('crown', X, p.get('crown_pitch', 0.0)); A.rot('crown', Z, p.get('crown_yaw', 0.0))
        for sd in 'LR':
            A.rot(f'upperarm_{sd}', X, p.get(f'arm_{sd}', 0.0)); A.rot(f'upperarm_{sd}', Y, p.get(f'arm_roll_{sd}', 0.0))
            A.rot(f'forearm_{sd}', X, p.get(f'fore_{sd}', 0.0))
            A.rot(f'hand_{sd}', X, p.get(f'hand_{sd}', 0.0))
            A.rot(f'tarp_{sd}', X, p.get(f'tarp_{sd}', 0.0)); A.rot(f'tarp_{sd}', Y, p.get(f'tarp_roll_{sd}', 0.0))
            A.rot(f'cape_{sd}', Y, p.get(f'cape_{sd}', 0.0)); A.rot(f'cape_{sd}', X, p.get(f'cape_pitch_{sd}', 0.0))
        A.rot('tarp_front', X, p.get('tarp_front', 0.0)); A.rot('tarp_back', X, p.get('tarp_back', 0.0))

    def finish(act, frames):
        A.fix_quat_continuity(act)
        A.use(act)
        return act

    # ------------------------------------------------------------------------------------------ idle
    N = by['idle']['frames']
    act = A.new_action('idle')
    for f in range(0, N + 1, 3):
        t = f / N
        A.reset()
        sway = math.sin(TAU * t)
        slow = math.sin(TAU * t + 1.1)
        feet({'L': (0, 0), 'R': (0, 0)})                                                  # both plates planted
        upper({
            'hz': -0.06 + 0.012 * math.sin(TAU * t * 2 + 0.4),                            # the stilts settle and breathe
            'hx': 0.025 * sway,                                                           # slow weight shift
            'hips_roll': -1.2 * sway, 'hips_yaw': 1.5 * math.sin(TAU * t + 2.0),
            's1_pitch': 1.0 * math.sin(TAU * t * 2 + 0.2), 's2_pitch': 1.2 * math.sin(TAU * t * 2 + 0.5),
            's3_roll': 0.8 * math.sin(TAU * t + 0.5),
            'head_yaw': 9.0 * math.sin(TAU * t + 0.8), 'head_pitch': 1.5 * math.sin(TAU * t * 2 + 1.0),   # the preacher scans the room
            'crown_roll': 3.2 * math.sin(TAU * t + 1.7), 'crown_pitch': 2.0 * math.sin(TAU * t * 2 + 2.4),  # horns sway, lagging the head
            'crown_yaw': 2.0 * math.sin(TAU * t + 2.6),
            'arm_L': 2.5 * math.sin(TAU * t + 0.3), 'arm_R': -2.5 * math.sin(TAU * t + 0.9),
            'fore_L': 2.0 * math.sin(TAU * t * 2 + 0.9), 'fore_R': 2.0 * math.sin(TAU * t * 2 + 1.6),
            'tarp_front': 2.0 * math.sin(TAU * t * 2 + 0.7), 'tarp_back': -1.6 * math.sin(TAU * t * 2 + 0.1),
            'tarp_L': 1.5 * slow, 'tarp_R': -1.5 * slow,
            'cape_L': 1.5 * math.sin(TAU * t * 2 + 0.3), 'cape_R': -1.5 * math.sin(TAU * t * 2 + 0.3),
        })
        A.key_all(f)
    acts['idle'] = finish(act, N)

    # ------------------------------------------------------------------------------------------ walk
    N = by['walk']['frames']; E = 0.45; LIFT = 0.26
    stance = 0.5 * N / 30.0                                                          # seconds a plate is planted
    v = 2 * E / stance
    by['walk']['_solved_travel_mps'] = v
    print("WALK travel_mps (planted feet slide back at this speed):", round(v, 4))
    act = A.new_action('walk')

    def foot_track(ph):
        """Foot offset (dy, dz) for cycle phase ph in [0,1): stance first (linear, planted), then a lifted swing."""
        ph %= 1.0
        if ph < 0.5:
            return (E - 2 * E * (ph / 0.5), 0.0, 0.0)
        u = (ph - 0.5) / 0.5
        return (-E + 2 * E * smooth(u), LIFT * math.sin(math.pi * u) ** 1.2, 12.0 * math.sin(math.pi * u) - 0.0)   # toe-down at strike, lifted heel in swing

    for f in range(0, N + 1):
        t = f / N
        A.reset()
        l = foot_track(t); r = foot_track(t + 0.5)
        feet({'L': (l[0], l[1]), 'R': (r[0], r[1]), 'pitch': {'L': -4.0 * (l[2] / 12.0), 'R': -4.0 * (r[2] / 12.0)}})
        c2 = math.cos(2 * TAU * t)                                                    # two steps per cycle
        s1 = math.sin(TAU * t)
        c1 = math.cos(TAU * t)                                                        # +1: left leg furthest forward
        upper({
            'hz': -0.14 - 0.045 * c2, 'hx': -0.035 * s1,
            'hips_yaw': -5.0 * c1, 'hips_roll': 2.0 * s1, 'hips_pitch': -3.0,         # negative pitch = lean forward (the stalking hunch)
            's1_pitch': -4.0, 's2_pitch': -5.0, 's1_yaw': 4.0 * c1, 's2_yaw': 3.0 * c1, 's3_yaw': 2.0 * c1,   # the torso counter-twists
            's3_roll': -2.0 * s1,
            'neck_pitch': 6.0, 'head_pitch': 5.0 + 1.0 * c2, 'head_yaw': -3.0 * c1,
            'crown_roll': 4.5 * math.sin(TAU * t - 0.9), 'crown_pitch': 3.0 * math.sin(TAU * 2 * t - 0.6), 'crown_yaw': 3.0 * math.sin(TAU * t - 1.4),
            'arm_L': -7.0 * c1, 'arm_R': 7.0 * c1, 'fore_L': 4.0 + 3.0 * c1, 'fore_R': 4.0 - 3.0 * c1,
            'arm_roll_L': -2.0, 'arm_roll_R': 2.0,
            'tarp_front': 4.0 - 3.5 * c2 + 2.0 * math.sin(TAU * 2 * t - 0.8), 'tarp_back': -4.0 + 3.0 * c2,
            'tarp_L': 9.0 * math.cos(TAU * t - 0.4), 'tarp_R': -9.0 * math.cos(TAU * t - 0.4),
            'cape_L': 2.5 * math.sin(TAU * 2 * t - 0.4), 'cape_R': -2.5 * math.sin(TAU * 2 * t - 0.4),
        })
        A.key_all(f)
    for fcn in ('foot_ik_L', 'foot_ik_R'):
        A.set_interp(act, set(range(0, N + 1)), 'LINEAR', bones=[fcn])               # linear keys: planted feet move at exactly the travel speed
    acts['walk'] = finish(act, N)
    return acts
