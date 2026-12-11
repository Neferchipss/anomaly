"""Sets VRAM compression + mipmaps on the sliced decal imports (#1032); test_perf_budget.gd requires compress/mode=2.

Run:  python art-src/env/level4/fix_decal_imports.py   (after `godot --import`)
"""
import glob
import os

D = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "game", "art", "env", "level4", "decals")
for p in sorted(glob.glob(os.path.join(D, "*.png.import"))):
    s = open(p, encoding="utf-8").read()
    s = s.replace("compress/mode=0", "compress/mode=2").replace("mipmaps/generate=false", "mipmaps/generate=true")
    open(p, "w", encoding="utf-8", newline="\n").write(s)
    print("fixed", os.path.basename(p))
