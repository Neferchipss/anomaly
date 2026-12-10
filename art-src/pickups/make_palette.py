"""Writes the shared pickup palette strip (swatch order = constants in build_pickups.py).

Run from the repo root: python art-src/pickups/make_palette.py
No amber, cyan, red or acid green: those colours belong to enemies, glow rules and the HUD.
"""
from PIL import Image

# BONE, BONE_SH, INK, MED_BLUE, OLIVE, OLIVE_DK, UMBER, UMBER_DK, CANVAS, CANVAS_DK, METAL, BONE_HI
COLS = ["e6dcc0", "b9ad8e", "3a3235", "3a6a9a", "6f7a45", "4a5330", "7a5c48", "4d3a2e", "c4a870", "927c50", "b4aea2", "f6eed8"]
im = Image.new("RGB", (len(COLS), 1))
for i, c in enumerate(COLS):
    im.putpixel((i, 0), tuple(int(c[k:k + 2], 16) for k in (0, 2, 4)))
im.resize((len(COLS) * 8, 8), Image.NEAREST).save("game/art/pickups/pickup_palette.png")
