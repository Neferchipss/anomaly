# Step 4, skin (plain Python, NEFER's PC only: SkinTokens + CUDA GPU; tool:rigging).
# Predicts skin weights on OUR cleaned skeleton (--use_skeleton). Then run skin_apply.py in Blender.
# Run: python tools/rig/steps/skin.py <character.json>      (needs RIG_SKINTOKENS)
# Out: skin_skintokens.glb
# Gotcha (Jackal run): --use_transfer crashed (it looks the armature up by a name that doesn't exist), so it is off;
# skin_apply.py maps the result back by nearest vertex and matches SkinTokens' bone_N ids to our bones by position.
import os, subprocess, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg

cfg = rigcfg.load()
ST = cfg.machine('skintokens') or sys.exit("set RIG_SKINTOKENS to the SkinTokens checkout")
out = cfg.work('skin_skintokens.glb')
with open(cfg.work('skin_skintokens.log'), 'w', encoding='utf-8') as log:
    subprocess.run([rigcfg.venv_python(ST), 'demo.py', '--input', cfg.work('rig_clean.glb'), '--output', out, '--use_skeleton'],
                   cwd=ST, env=dict(os.environ, PYTHONIOENCODING='utf-8'), stdout=log, stderr=subprocess.STDOUT, check=True)
print("SkinTokens ->", out)
