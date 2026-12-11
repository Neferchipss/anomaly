"""Copies the Level 4 texture set from the team texture folder into art-src and game (#1031).

Run:  python art-src/env/level4/install_textures.py [source_dir]
Then: godot --headless --path game --import   (Godot writes the .import files with their uid)
Then run this script again: it switches each game .import to VRAM compressed + mipmaps (compress/mode=2,
mipmaps/generate=true, the same settings as Level 1), which Godot's default import does not do.
"""
import os
import shutil
import sys

ROOT = os.path.dirname(os.path.abspath(__file__))
SRC = sys.argv[1] if len(sys.argv) > 1 else r"C:\Work\anomaly-swarm\textures\levels"
ART = os.path.join(ROOT, "textures")
GAME = os.path.abspath(os.path.join(ROOT, "..", "..", "..", "game", "art", "env", "level4", "textures"))
SETS = ["l4_trim_bunker_concrete", "l4_trim_military_steel", "l4_trim_sandbag_canvas", "l4_ground", "l4_decals"]

os.makedirs(ART, exist_ok=True)
os.makedirs(GAME, exist_ok=True)
shutil.copy(os.path.join(SRC, "l4_sheet.png"), ART)
for n in SETS:
    shutil.copy(os.path.join(SRC, n + ".png"), ART)
    shutil.copy(os.path.join(SRC, n + ".png"), GAME)
    imp = os.path.join(GAME, n + ".png.import")
    if not os.path.exists(imp):
        print("no .import yet for", n, "- run godot --import, then this script again")
        continue
    text = open(imp, encoding="utf-8").read()
    text = text.replace("compress/mode=0", "compress/mode=2").replace("mipmaps/generate=false", "mipmaps/generate=true")
    open(imp, "w", encoding="utf-8", newline="\n").write(text)
print("installed", len(SETS), "textures")
