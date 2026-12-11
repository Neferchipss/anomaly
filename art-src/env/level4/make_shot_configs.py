"""Writes game/tools/shots/task-1032.json (AFTER) and .swarm/before.json (BEFORE) for the #1032 proof pairs.

Run:  python art-src/env/level4/make_shot_configs.py
"""
import json
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
SHOTS = [
    ("a1-west", [2, 1.7, 10], [-5, 1.0, -1]),
    ("a2-west", [186, 7, -8], [171, 2, -9]),
    ("a2-floor", [214, 7, 6], [199, 0, -4]),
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
