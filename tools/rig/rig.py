"""Character rig + animation pipeline driver (kb/character-animation-pipeline.md).

  python tools/rig/rig.py <character.json> <step> [step args]
  python tools/rig/rig.py <character.json> all [--from <step>] [--to <step>]

Steps, in order (each reads the .blend the step before it saved in the work dir and saves its own):
  decimate        Blender   sculpt -> one mesh with parts, oriented, scaled, decimated, coloured; prep hook (grips)
  skeleton        GPU       UniRig, best of N seeds (scored in Blender)                       [NEFER's PC: tool:rigging]
  bones           Blender   rename, symmetrise, feet/head/hand fixes, extra bones; X-ray check renders
  skin            GPU       SkinTokens on our skeleton                                          [NEFER's PC: tool:rigging]
  skin_apply      Blender   transfer, rigid islands, fist, smooth organic, limit 4
  controls        Blender   leg IK with solved poles, character constraints (pistons)
  hair            Blender   tube clumps on guides + bone chains (skipped when the config has no "hair")
  actions         Blender   the character's actions module, keyed from code
  hair_bake       Blender   hair.rs chain physics baked into every action (preview; skipped without hair)
  render          Blender   player_views (default) and secondary views, every action
  sheets          Python    MP4 clips + one contact sheet per action
  export          Blender   baked + runtime GLB, re-import check

Machine paths: RIG_BLENDER, RIG_UNIRIG, RIG_SKINTOKENS, RIG_FFMPEG, or a JSON file named by RIG_MACHINE
(see tools/rig/machine.example.json). Nothing machine-specific goes in a character config.
"""
import os, subprocess, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), 'lib'))
import rigcfg

STEPS = ['decimate', 'skeleton', 'bones', 'skin', 'skin_apply', 'controls', 'hair', 'actions', 'hair_bake', 'render', 'sheets', 'export']
# step -> (kind, script, input blend stage or None)
PLAN = {
    'decimate': ('blender', 'decimate.py', None), 'skeleton': ('python', 'unirig_skeleton.py', None),
    'bones': ('blender', 'bone_cleanup.py', 'decimated'), 'skin': ('python', 'skin.py', None),
    'skin_apply': ('blender', 'skin_apply.py', 'skeleton'), 'controls': ('blender', 'controls.py', 'skinned'),
    'hair': ('blender', 'hair.py', 'controls'), 'actions': ('blender', 'actions.py', 'hair'),
    'hair_bake': ('blender', 'hair_bake.py', 'actions'), 'render': ('blender', 'render.py', 'hair_baked'),
    'sheets': ('python', 'sheets.py', None), 'export': ('blender', 'export.py', 'hair_baked'),
}


# rig_type "hinge" (rigid parts parented to bones, no skin): hinge -> actions -> render -> sheets -> export
HINGE_STEPS = ['hinge', 'actions', 'render', 'sheets', 'export']
HINGE_PLAN = {
    'hinge': ('blender', 'hinge.py', None), 'actions': ('blender', 'actions.py', 'hinge'),
    'render': ('blender', 'render.py', 'actions'), 'sheets': ('python', 'sheets.py', None),
    'export': ('blender', 'hinge_export.py', 'actions'),
}


def run(cfg, step, extra):
    hinge = cfg.get('rig_type') == 'hinge'
    kind, script, stage = (HINGE_PLAN if hinge else PLAN)[step]
    has_hair = bool(cfg.get('hair')) and not hinge
    if not has_hair and step in ('hair', 'hair_bake') and not hinge:
        print(f"[rig] {step}: no hair in the config, skipped"); return
    if not has_hair and not hinge:                    # without hair the chain skips those two stages
        stage = {'hair': 'controls', 'hair_baked': 'actions'}.get(stage, stage)
    path = os.path.join(rigcfg.RIG_DIR, 'steps', script)
    if kind == 'python':
        cmd = [sys.executable, path, cfg.path] + extra
    else:
        blend = cfg.repo_path(cfg.sub('source.blend')) if stage is None else cfg.blend(stage)
        cmd = [rigcfg.machine('blender'), '-b', blend, '--python-exit-code', '1', '--python', path, '--', cfg.path] + extra
    print('[rig]', step, '->', ' '.join(f'"{c}"' if ' ' in c else c for c in cmd))
    subprocess.run(cmd, check=True)


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    cfg = rigcfg.load(sys.argv[1]); step = sys.argv[2]; extra = sys.argv[3:]
    if step != 'all':
        if step not in (HINGE_PLAN if cfg.get('rig_type') == 'hinge' else PLAN): sys.exit(f"unknown step {step}; steps: {', '.join(STEPS)}")
        return run(cfg, step, extra)
    steps = HINGE_STEPS if cfg.get('rig_type') == 'hinge' else STEPS
    a = steps.index(extra[extra.index('--from') + 1]) if '--from' in extra else 0
    b = steps.index(extra[extra.index('--to') + 1]) if '--to' in extra else len(steps) - 1
    actions = [x['name'] for x in cfg.sub('actions.list', [])]
    for step in steps[a:b + 1]:
        if step in ('render', 'sheets'):
            for act in actions:
                for preset in ('player_views', 'secondary'):
                    if step == 'render': run(cfg, step, [act, preset])
                    else: run(cfg, step, [act, '', '', 'melee,mid,far,flank,above' if preset == 'player_views' else 'side,q34,back'])
        else:
            run(cfg, step, [])


if __name__ == '__main__':
    main()
