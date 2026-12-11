"""Brute rebuild driver (rigid parts + skinned legs; rig.py's UniRig/SkinTokens chain does not apply). Plain Python, needs
Blender 5.1, Pillow and ffmpeg (RIG_BLENDER / RIG_FFMPEG or RIG_MACHINE, see tools/rig/machine.example.json).

  python tools/rig/characters/brute_build.py [all | rig | actions | render | sheets | export] [action,...]

rig      brute_rig.py       armature from brute.json, rigid parts on bones, legs skinned      -> .swarm/rig/brute/brute_hinge.blend
actions  steps/actions.py   brute_actions.py keyed from code (idle, walk)                     -> ..._actions.blend
render   steps/render.py    player views (melee, mid, far, flank, above) + side, q34, back, every action
sheets   steps/sheets.py    MP4 clips + one contact sheet per action
export   brute_export.py    game/art/enemies/brute/brute_rigged_runtime.glb, prints the VERIFY line
"""
import os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'lib'))
import rigcfg

CFG = os.path.join(HERE, 'brute.json')
cfg = rigcfg.load(CFG)
ACTIONS = [a['name'] for a in cfg.sub('actions.list')]
PLAYER = 'melee,mid,far,flank,above'
SECOND = 'side,q34,back'
STEPS_DIR = os.path.join(rigcfg.RIG_DIR, 'steps')


def blender(blend, script, *args):
    cmd = [rigcfg.machine('blender'), '-b', blend, '--python-exit-code', '1', '--python', script, '--', CFG, *args]
    print('[brute]', ' '.join(cmd)); subprocess.run(cmd, check=True)


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else 'all'
    acts = sys.argv[2].split(',') if len(sys.argv) > 2 else ACTIONS
    want = ['rig', 'actions', 'render', 'sheets', 'export'] if what == 'all' else [what]
    for s in want:
        if s == 'rig':
            blender(cfg.repo_path(cfg.sub('source.blend')), os.path.join(HERE, 'brute_rig.py'))
        elif s == 'actions':
            blender(cfg.blend('hinge'), os.path.join(STEPS_DIR, 'actions.py'))
        elif s == 'render':
            for a in acts:
                for preset in (PLAYER, SECOND):
                    blender(cfg.blend('actions'), os.path.join(STEPS_DIR, 'render.py'), a, preset, '', '', '1')
        elif s == 'sheets':
            for a in acts:
                for views in (PLAYER, SECOND):
                    subprocess.run([sys.executable, os.path.join(STEPS_DIR, 'sheets.py'), CFG, a, '', '', views], check=True)
        elif s == 'export':
            blender(cfg.blend('actions'), os.path.join(HERE, 'brute_export.py'))


if __name__ == '__main__':
    main()
