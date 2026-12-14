"""The Jackal Pouncer's entrance clip (#2021): `hero`, 2.0 s at 30 fps, keyed on the game rig with the same pose
and foot-IK helpers as its other actions (tools/rig/characters/jackal_pouncer_actions.py). In place: the flight
from the ledge to the floor is the Godot scene's job. 0-9 perched, 9-28 coil with a haunch wiggle, 28-31 launch,
31-42 flight, 42 landing, 48 head thrust with the claws flared (the plate), 48-60 settle and hold.

Run: .swarm/blender.json { "file": "art-src/enemies/jackal_pouncer/rig/jackal_pouncer_rigged.blend",
                           "script": "art-src/enemies/jackal_pouncer/hero_actions.py" }
     then `godot --headless --path game -s res://enemies/jackal_pouncer/hero_bake.gd`.
Out: .swarm/hero/hero.glb (only an input of the bake; the game loads hero.res).
"""
import bpy, importlib.util, os, sys
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
sys.path.insert(0, os.path.join(ROOT, 'tools', 'rig', 'lib'))
import anim_lib as A

spec = importlib.util.spec_from_file_location('pouncer_actions', os.path.join(ROOT, 'tools', 'rig', 'characters', 'jackal_pouncer_actions.py'))
P = importlib.util.module_from_spec(spec)
spec.loader.exec_module(P)

FRAMES = 60


def pose(**kw):
    """One key pose: body parameters (see jackal_pouncer_actions.body), arm targets `w` (wrist from the shoulder),
    `e` (elbow hint), `hd` (claw direction) in the chest's frame, and feet `ft` as side -> (dx, dy, dz, heel_up)."""
    base = dict(lean=1.0, drop=0.08, hx=0, hy=0, hz=0, hpitch=0, hroll=0, sp1=0, sp2=0, sp3=0, twist=0,
                npitch=0, hdpitch=0, hdyaw=0, hdroll=0, clav_L=0, clav_R=0,
                w=(0.12, 0.18, -0.55), e=(1.0, -0.4, 0.0), hd=(0.0, 0.6, -0.8), rl=0.0, rr=0.0,
                ft={'L': (0, 0, 0, 0), 'R': (0, 0, 0, 0)})
    base.update(kw)
    # Arms: `w`/`e`/`hd` are both (mirrored); `wl`, `er`, ... override one side, for the asymmetric poses.
    for k in ('w', 'e', 'hd'):
        both_arms = base.pop(k)
        for sd in ('l', 'r'):
            base.setdefault(k + sd, both_arms)
    return base


def both(dx=0.0, dy=0.0, dz=0.0, hu=0.0):
    return {'L': (dx, dy, dz, hu), 'R': (dx, dy, dz, hu)}


PERCH = pose(lean=1.9, drop=0.40, hy=-0.05, hpitch=4, hdpitch=-16, npitch=-10, hdroll=6,
             w=(0.14, 0.32, -0.46), e=(1.0, -0.2, 0.3), hd=(0.0, 0.5, -0.85), ft=both(dx=0.07))
COIL = pose(lean=2.1, drop=0.47, hy=-0.14, hpitch=8, sp2=4, sp3=4, hdpitch=-8, npitch=-6,
            w=(0.30, -0.06, -0.42), e=(0.8, -0.8, 0.3), hd=(0.0, 0.4, -0.9), ft=both(dx=0.10, dy=-0.06, hu=12))
FLIGHT = pose(lean=2.8, drop=0.02, hz=0.12, hy=0.14, hpitch=34, sp1=10, sp2=12, sp3=12, twist=-20, hdpitch=38, npitch=-24, hdroll=-8, clav_L=10, clav_R=-10,
              wr=(0.34, 0.58, -0.82), er=(1.0, -0.2, 0.0), hdr=(0.0, 0.75, -0.65),
              wl=(0.45, -0.40, 0.25), el=(0.8, -0.6, 0.3), hdl=(-0.3, 0.3, -0.9),
              ft={'L': (0.02, -0.55, 0.85, 75), 'R': (0.04, 0.20, 0.62, 40)})
# The held pose: claws hooked forward beside the face (right one high, left one low, each clear of the body), head cocked.
HELD = pose(lean=1.45, drop=0.27, hy=0.17, hpitch=2, sp2=-3, sp3=-6, twist=8, hdpitch=10, npitch=2, hdroll=-13, clav_L=-6, clav_R=6,
            wr=(0.42, 0.38, -0.04), er=(1.0, -0.5, 0.2), hdr=(-0.35, 0.40, -0.85),
            wl=(0.36, 0.34, -0.20), el=(1.0, -0.6, 0.1), hdl=(-0.3, 0.8, -0.35),
            ft={'L': (0.16, 0.18, 0, 0), 'R': (0.16, -0.14, 0, 22)})
KEYS = [
    (0, PERCH),
    (9, dict(PERCH, drop=0.38, sp3=-3, hdroll=8)),
    (14, dict(COIL, drop=0.42, hroll=7, hx=0.035, hdpitch=-14)),
    (18, dict(COIL, drop=0.43, hroll=-7, hx=-0.035, hdroll=-4)),
    (22, dict(COIL, hroll=5, hx=0.025)),
    (27, dict(COIL, drop=0.50, hy=-0.17)),
    (31, pose(lean=2.2, drop=0.0, hz=0.10, hy=0.14, hpitch=4, hdpitch=-20, npitch=-10,
              wl=(0.30, -0.10, 0.10), el=(0.8, -0.8, 0.0), hdl=(0.0, 0.7, 0.4), wr=(0.14, 0.45, -0.05), er=(1.0, -0.4, -0.3),
              ft={'L': (0, -0.30, 0.10, 55), 'R': (0, -0.10, 0.14, 30)})),
    # The spear: head low and first, right claw reaching past the lens, left drawn back, one knee tucked, one leg trailing.
    (35, FLIGHT),
    (40, dict(FLIGHT, hpitch=24, wr=(0.32, 0.55, -0.80), wl=(0.45, -0.38, 0.25))),
    (43, pose(lean=2.0, drop=0.50, hy=0.02, hpitch=8, sp3=4, hdpitch=-18, npitch=-10,
              w=(0.42, 0.28, -0.36), e=(1.0, -0.4, 0.4), hd=(0.1, 0.7, -0.7), ft={'L': (0.15, 0.16, 0, 0), 'R': (0.15, -0.12, 0, 16)})),
    (48, HELD),
    (53, dict(HELD, drop=0.33, hy=0.11, hdpitch=7, hdroll=-10)),
    (60, dict(HELD, drop=0.31, hy=0.13)),
]


def mix(a, b, t):
    if isinstance(a, dict):
        return {k: mix(a[k], b[k], t) for k in a}
    if isinstance(a, tuple):
        return tuple(mix(x, y, t) for x, y in zip(a, b))
    return a + (b - a) * t


def at(f):
    for (f0, p0), (f1, p1) in zip(KEYS, KEYS[1:]):
        if f0 <= f <= f1:
            t = (f - f0) / (f1 - f0)
            # Launch and landing are hits: accelerate into them instead of easing out.
            if f1 in (31, 43):
                t = t * t
            elif f0 in (31, 43):
                t = 1.0 - (1.0 - t) ** 2
            else:
                t = t * t * (3.0 - 2.0 * t)
            return mix(p0, p1, t)
    return KEYS[-1][1]


def build():
    rig = [o for o in bpy.data.objects if o.type == 'ARMATURE'][0]
    bpy.context.scene.render.fps = 30
    A.init(rig.name, chest='spine_03')
    P.A = A
    P.X, P.Y, P.Z = A.X, A.Y, A.Z
    body_bones = [b.name for b in rig.data.bones if not b.name.startswith(('foot_ik', 'knee_pole', 'toe', 'root'))]
    for old in list(bpy.data.actions):
        bpy.data.actions.remove(old)
    act = A.new_action('hero')
    rest = None
    for f in range(FRAMES + 1):
        p = at(f)
        P.body({k: v for k, v in p.items() if k not in ('wl', 'wr', 'el', 'er', 'hdl', 'hdr', 'rl', 'rr', 'ft')})
        for sd in ('L', 'R'):
            s_ = sd.lower()
            A.aim_arm(sd, p['w' + s_], p['e' + s_], hand_dir=p['hd' + s_], k=0.8)
            if p['r' + s_]:
                A.rotb('hand_' + sd, (0, 1, 0), p['r' + s_] * (-1 if sd == 'L' else 1))
        if rest is None:
            rest = P.stance_feet()
        P.feet({sd: (rest[sd][0] + Vector((sg * p['ft'][sd][0], p['ft'][sd][1], p['ft'][sd][2])), p['ft'][sd][3], rest[sd][2], 0.0)
                for sd, sg in P.SIDES})
        P.key(f, body_bones + P.FEET)
    A.fix_quat_continuity(act)
    scene = bpy.context.scene
    scene.frame_start, scene.frame_end = 0, FRAMES
    out = os.path.join(ROOT, '.swarm', 'hero')
    os.makedirs(out, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, 'hero.glb'), export_format='GLB', export_animations=True,
                              export_force_sampling=True, export_def_bones=True, export_materials='NONE',
                              export_animation_mode='ACTIVE_ACTIONS', export_frame_range=True)
    print('HERO exported', act.name, tuple(act.frame_range))


build()
