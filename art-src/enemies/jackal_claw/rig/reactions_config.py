"""Writes a copy of jackal_claw_v4b.json that also lists the four reaction actions (#954), for the rig pipeline's
hair_bake, render and sheets steps. The runtime GLB does not need it: export takes every action in the .blend.
Run from the repo root: python art-src/enemies/jackal_claw/rig/reactions_config.py
then pass .swarm/rig/v4b/jackal_claw_reactions.json to tools/rig/rig.py instead of the v4b config."""
import json
import os

SRC = 'tools/rig/characters/jackal_claw_v4b.json'
OUT = '.swarm/rig/v4b/jackal_claw_reactions.json'
ACTIONS = {  # name: (frames, sheet frames)
    'hit_react': (9, [0, 1, 2, 3, 4, 6, 9]),
    'stagger': (45, [0, 2, 4, 8, 13, 23, 32, 39, 45]),
    'death': (48, [0, 3, 11, 18, 24, 27, 33, 36, 48]),
    'death_weakpoint': (42, [0, 2, 6, 12, 19, 25, 29, 32, 42]),
}

with open(SRC, encoding='utf-8') as f:
    cfg = json.load(f)
for name, (frames, sheet) in ACTIONS.items():
    cfg['actions']['list'].append({'name': name, 'loop': False, 'frames': frames, 'settle_frames': 45})
    cfg['render']['sheet_frames'][name] = sheet
# the copy lives elsewhere, so the files named relative to the config need full paths
folder = os.path.abspath(os.path.dirname(SRC))
for section, key in (('actions', 'module'), ('hair', 'layout'), ('hooks', 'after_decimate')):
    cfg[section][key] = os.path.join(folder, cfg[section][key])
os.makedirs(os.path.dirname(OUT), exist_ok=True)
with open(OUT, 'w', encoding='utf-8') as f:
    json.dump(cfg, f, indent=2)
print('wrote', OUT)
