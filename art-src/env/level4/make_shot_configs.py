"""Writes game/tools/shots/task-1032.json (AFTER) and .swarm/before.json (BEFORE) for the #1032 proof pairs.

Run:  python art-src/env/level4/make_shot_configs.py
"""
import json
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
SHOTS = [
    ("a1-west", [-4, 1.7, 6], [-16, 1.8, -4]),
    ("a2-west", [188, 1.7, 0], [171, 2, 0]),
    ("a2-floor", [200, 1.7, 12], [192, 0.3, 2]),
]


def cfg(tag):
    return {
        "scene": "res://art/env/level4/l4_detail_proof.tscn", "output_dir": "res://proof_out",
        "width": 1920, "height": 1080, "initial_settle_frames": 20, "default_settle_frames": 20,
        "shots": [{"name": "task-1032-%s-%s" % (tag, n), "position": p, "look_at": look, "fov": 80} for n, p, look in SHOTS],
    }


json.dump(cfg("AFTER"), open(os.path.join(ROOT, "game", "tools", "shots", "task-1032.json"), "w"), indent=2)
os.makedirs(os.path.join(ROOT, ".swarm"), exist_ok=True)
json.dump(cfg("BEFORE"), open(os.path.join(ROOT, ".swarm", "before.json"), "w"), indent=2)
