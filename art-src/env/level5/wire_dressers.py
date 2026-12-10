"""Adds the WreckDressing node (#605) to the two Level 5 walk scenes. Idempotent; touches no other node.

Run:  python art-src/env/level5/wire_dressers.py
"""
import os
import re

REPO = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
SCENES = (
    ("l5_c5a_breach_intake.tscn", "intake"),
    ("l5_c5b_spine_catwalk.tscn", "catwalk"),
)

for fname, kind in SCENES:
    path = os.path.join(REPO, "game", "levels", "level5", fname)
    text = open(path, encoding="utf-8").read()
    if "WreckDressing" in text:
        print("already wired", fname)
        continue
    m = re.match(r"\[gd_scene load_steps=(\d+)", text)
    text = text.replace(m.group(0), "[gd_scene load_steps=%d" % (int(m.group(1)) + 1), 1)
    end_first_ext = text.index("\n", text.index("[ext_resource")) + 1
    text = (
        text[:end_first_ext]
        + '[ext_resource type="Script" path="res://art/env/level5/l5_dress_%s.gd" id="dress"]\n' % kind
        + text[end_first_ext:]
    )
    text = text.rstrip("\n") + '\n\n[node name="WreckDressing" type="Node3D" parent="."]\nscript = ExtResource("dress")\n'
    open(path, "w", encoding="utf-8", newline="\n").write(text)
    print("wired", fname)
