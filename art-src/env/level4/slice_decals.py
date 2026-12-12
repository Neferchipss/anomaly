"""Slices l4_decals.png (RGBA 4x4) into 16 cropped decals (#1032): game/art/env/level4/decals/l4_decal_NN.png.

Run:  python art-src/env/level4/slice_decals.py
Each cell is cropped to its alpha bounding box (alpha < 16 counts as empty) plus a 4 px clear margin.
Index = row * 4 + column.
"""
import os

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(ROOT, "textures", "l4_decals.png")
OUT = os.path.abspath(os.path.join(ROOT, "..", "..", "..", "game", "art", "env", "level4", "decals"))
os.makedirs(OUT, exist_ok=True)
img = Image.open(SRC).convert("RGBA")
w, h = img.size
cw, ch = w // 4, h // 4
for i in range(16):
    r, c = divmod(i, 4)
    cell = img.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
    a = np.asarray(cell)[:, :, 3]
    ys, xs = np.where(a >= 16)
    box = (max(xs.min() - 4, 0), max(ys.min() - 4, 0), min(xs.max() + 5, cw), min(ys.max() + 5, ch))
    out = cell.crop(box)
    out.save(os.path.join(OUT, "l4_decal_%02d.png" % i))
    print(i, out.size, "alpha max", int(a.max()))
