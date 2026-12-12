"""Jackal Pouncer skeleton, placed by hand (replaces step 2, `skeleton`, for this character).

UniRig (best of seeds 12345/777/4242, bottles left out of its input) predicted 30-46 bones on this mesh against the
Claw's 22 (it grows chains into the claw machines and the digitigrade legs), so the 22 joints of the Claw layout are
placed from slice measurements of the working mesh (1.99 m, faces +Y, feet on z 0; `_L` = character's left = -X).
Writes <work>/skeleton_best.json in the same format as unirig_skeleton.py, with the final bone names, so
`bones` (bone_cleanup.py) and `skin` (SkinTokens --use_skeleton) run unchanged.
Run: python tools/rig/characters/jackal_pouncer_skeleton.py tools/rig/characters/jackal_pouncer.json
"""
import json, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg

cfg = rigcfg.load()
# (name, parent, head, tail); the left side is mirrored below
TRUNK = [
    ('hips',     None,       (0.0, 0.22, 0.80), (0.0, 0.22, 0.95)),
    ('spine_01', 'hips',     (0.0, 0.22, 0.95), (0.0, 0.18, 1.08)),
    ('spine_02', 'spine_01', (0.0, 0.18, 1.08), (0.0, 0.17, 1.20)),
    ('spine_03', 'spine_02', (0.0, 0.17, 1.20), (0.0, 0.19, 1.36)),
    ('neck',     'spine_03', (0.0, 0.19, 1.36), (0.0, 0.29, 1.46)),
    ('head',     'neck',     (0.0, 0.29, 1.46), (0.0, 0.36, 1.66)),
]
SIDE_R = [     # right side (+X); the flesh arm hangs in an A-pose, the claw machine rides outside it
    ('clavicle', 'spine_03', (0.06, 0.15, 1.30), (0.22, 0.12, 1.28)),
    ('upperarm', 'clavicle', (0.22, 0.12, 1.28), (0.43, 0.22, 0.95)),
    ('forearm',  'upperarm', (0.43, 0.22, 0.95), (0.50, 0.30, 0.72)),
    ('hand',     'forearm',  (0.50, 0.30, 0.72), (0.55, 0.37, 0.55)),
    ('thigh',    'hips',     (0.09, 0.20, 0.84), (0.20, 0.42, 0.52)),
    ('shin',     'thigh',    (0.20, 0.42, 0.52), (0.24, 0.22, 0.16)),
    ('foot',     'shin',     (0.24, 0.22, 0.16), (0.26, 0.37, 0.065)),
    ('toe',      'foot',     (0.26, 0.37, 0.065), (0.26, 0.46, 0.05)),
]
bones = [dict(name=n, parent=p, head=list(h), tail=list(t)) for n, p, h, t in TRUNK]
for sd, sg in (('L', -1), ('R', 1)):
    for n, p, h, t in SIDE_R:
        par = p if p in dict((b['name'], 1) for b in bones) else f'{p}_{sd}'
        bones.append(dict(name=f'{n}_{sd}', parent=par, head=[h[0] * sg, h[1], h[2]], tail=[t[0] * sg, t[1], t[2]]))
json.dump(dict(fbx='hand-placed', n_bones=len(bones), outside=[], under_floor=[], asym_m=0.0, score=0.0, bones=bones, seed='hand'),
          open(cfg.work('skeleton_best.json'), 'w'), indent=1)
print("BEST hand-placed skeleton:", len(bones), "bones")
