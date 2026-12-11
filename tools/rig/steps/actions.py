# Step 7, actions (Blender): coded keyframe animation. Loads the character's actions module (actions.module in the
# config) and calls its build(A, cfg), which keys every action with anim_lib (tools/rig/lib/anim_lib.py) and returns
# {name: action}. Every pose is code: a parameter dict over the character's stance, arms authored by target.
# Run: blender -b <work>/<name>_hair.blend --python tools/rig/steps/actions.py -- <character.json>
#      (no hair? use <name>_controls.blend)
# Out: <name>_actions.blend. Check: render.py <action> player_views + sheets.py, against the checklist in
# kb/character-animation-pipeline.md.
import bpy, importlib.util, os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg, meshparts as MP, anim_lib as A

cfg = rigcfg.load()
bpy.context.scene.render.fps = 30
A.init(cfg.sub('objects.rig', cfg['name'] + '_rig'), chest=cfg.sub('actions.chest_bone', 'spine_03'))
path = cfg.local_path(cfg.sub('actions.module'))
spec = importlib.util.spec_from_file_location('character_actions', path); mod = importlib.util.module_from_spec(spec)
spec.loader.exec_module(mod)
acts = mod.build(A, cfg)
want = [a['name'] for a in cfg.sub('actions.list', [])]
missing = [n for n in want if n not in acts]
if missing: sys.exit(f"actions module did not build {missing}")
for n, a in acts.items(): print("ACTION", n, tuple(a.frame_range), len(A.fcurves(a)), "fcurves")
A.use(acts[want[0]])
MP.save(cfg, 'actions')
