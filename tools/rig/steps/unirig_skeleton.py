# Step 2, unirig_skeleton (plain Python, NEFER's PC only: UniRig + CUDA GPU; tool:rigging).
# Predicts the skeleton with several seeds, scores each one in Blender (skeleton_score.py) and keeps the best.
# Run: python tools/rig/steps/unirig_skeleton.py <character.json>
# Needs RIG_UNIRIG (UniRig checkout with .venv) and RIG_BLENDER. Out: skel_<seed>.fbx, skel_<seed>.json, skeleton_best.json
import json, os, subprocess, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'lib'))
import rigcfg

cfg = rigcfg.load()
UNIRIG = cfg.machine('unirig') or sys.exit("set RIG_UNIRIG to the UniRig checkout")
PY = rigcfg.venv_python(UNIRIG)
BLENDER = cfg.machine('blender')
inp = cfg.work('unirig_input.glb')
npz = cfg.work('unirig_npz')
env = dict(os.environ, PYTHONIOENCODING='utf-8')
# 1. extract once (UniRig's launch/inference/extract.sh, without bash)
subprocess.run([PY, '-m', 'src.data.extract', '--config=configs/data/quick_inference.yaml', f'--input={inp}',
                f'--output_dir={npz}', '--require_suffix=obj,fbx,FBX,dae,glb,gltf,vrm', '--force_override=true',
                '--num_runs=1', '--id=0', '--time=rig', '--faces_target_count=50000'], cwd=UNIRIG, env=env, check=True)
# 2. one skeleton per seed (launch/inference/generate_skeleton.sh step 2)
results = []
for seed in cfg.sub('skeleton.seeds', [12345, 777, 4242]):
    out = cfg.work(f'skel_{seed}.fbx')
    if not os.path.exists(out):
        with open(cfg.work(f'skel_{seed}.log'), 'w', encoding='utf-8') as log:
            subprocess.run([PY, 'run.py', '--task=configs/task/quick_inference_skeleton_articulationxl_ar_256.yaml',
                            f'--seed={seed}', f'--input={inp}', f'--output={out}', f'--npz_dir={npz}'],
                           cwd=UNIRIG, env=env, stdout=log, stderr=subprocess.STDOUT, check=True)
    # 3. score in Blender: joints mapped to world, bone count, bones outside the mesh, under the floor, asymmetry
    subprocess.run([BLENDER, '-b', cfg.blend('unirig_input'), '--python', os.path.join(rigcfg.RIG_DIR, 'steps', 'skeleton_score.py'),
                    '--', cfg.path, out], check=True)
    results.append(json.load(open(cfg.work(f'skel_{seed}.json'))) | {'seed': seed})
# 4. best of N: lowest score (see skeleton_score.py); ties keep the later seed
best = min(results, key=lambda r: (r['score'], -results.index(r)))
for r in results:
    print(f"seed {r['seed']}: bones {r['n_bones']} outside {r['outside']} under_floor {r['under_floor']} asym {r['asym_m']:.3f} -> score {r['score']:.2f}")
print("BEST seed", best['seed'])
json.dump(best, open(cfg.work('skeleton_best.json'), 'w'), indent=1)
