"""Scrap Kite rebuild driver (rigid hinge rig; rig.py's skin chain does not apply). Plain Python, needs Blender 5.1,
Pillow and ffmpeg (RIG_BLENDER / RIG_FFMPEG or RIG_MACHINE, see tools/rig/machine.example.json).

  python tools/rig/characters/scrap_kite_build.py [all | hinge | actions | render | sheets | export]

hinge   scrap_kite_hinge.py   armature from scrap_kite.json, each part parented to its bone       -> .swarm/rig/scrap_kite/scrap_kite_hinge.blend
actions steps/actions.py      scrap_kite_actions.py keyed from code                               -> ..._actions.blend
render  scrap_kite_render.py  player views + `below` (camera 12 m out, 5 m under the Kite), every action
sheets  steps/sheets.py       MP4 clips + one contact sheet per action
export  scrap_kite_export.py  game/art/enemies/scrap_kite/scrap_kite_rigged_runtime.glb, prints the VERIFY line
"""
import os, subprocess, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'lib'))
import rigcfg

CFG = os.path.join(HERE, 'scrap_kite.json')
cfg = rigcfg.load(CFG)
ACTIONS = [a['name'] for a in cfg.sub('actions.list')]
VIEWS = 'melee,mid,far,flank,above,below'
STEPS_DIR = os.path.join(rigcfg.RIG_DIR, 'steps')


def blender(blend, script, *args):
    cmd = [rigcfg.machine('blender'), '-b', blend, '--python-exit-code', '1', '--python', script, '--', CFG, *args]
    print('[kite]', ' '.join(cmd)); subprocess.run(cmd, check=True)


def main():
    what = sys.argv[1] if len(sys.argv) > 1 else 'all'
    want = ['hinge', 'actions', 'render', 'sheets', 'export'] if what == 'all' else [what]
    for s in want:
        if s == 'hinge':
            blender(cfg.repo_path(cfg.sub('source.blend')), os.path.join(HERE, 'scrap_kite_hinge.py'))
        elif s == 'actions':
            blender(cfg.blend('hinge'), os.path.join(STEPS_DIR, 'actions.py'))
        elif s == 'render':
            for a in ACTIONS:
                blender(cfg.blend('actions'), os.path.join(HERE, 'scrap_kite_render.py'), a, VIEWS, '', '', '2')   # every 2nd frame
        elif s == 'sheets':
            for a in ACTIONS:
                subprocess.run([sys.executable, os.path.join(STEPS_DIR, 'sheets.py'), CFG, a, '', '', VIEWS], check=True)
        elif s == 'export':
            blender(cfg.blend('actions'), os.path.join(HERE, 'scrap_kite_export.py'))


if __name__ == '__main__':
    main()
