"""Slices the 4x4 RGBA decal sheet into 16 trimmed decals (#965).

Run:  python art-src/env/level1/slice_decals.py [sheet.png]
Reads art-src/env/level1/textures/decals.png, writes game/art/env/level1/textures/decals/decal_<name>.png.
Each cell is cropped to the bounding box of its alpha above ALPHA_MIN (the sheet carries a faint haze outside
the painted shapes), the haze is cleared, and the crop is padded to a square so a Decal node's size maps 1:1.
"""
import os
import sys

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "textures", "decals.png")
OUT = os.path.join(HERE, "..", "..", "..", "game", "art", "env", "level1", "textures", "decals")
ALPHA_MIN = 40
NAMES = [
    "rust_streak_a", "rust_streak_b", "rust_streak_c", "grime_a",
    "grime_b", "crack_a", "crack_b", "crack_c",
    "scorch_a", "scorch_rust", "bullets_ring", "bullets_scatter",
    "arrow", "hazard_stripes", "oil_puddle", "splatter",
]


def main():
    os.makedirs(OUT, exist_ok=True)
    sheet = np.asarray(Image.open(SRC).convert("RGBA"))
    cell = sheet.shape[0] // 4
    for i, name in enumerate(NAMES):
        r, c = divmod(i, 4)
        tile = sheet[r * cell:(r + 1) * cell, c * cell:(c + 1) * cell].copy()
        a = tile[..., 3]
        ys, xs = np.where(a > ALPHA_MIN)
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        crop = tile[y0:y1, x0:x1].copy()
        crop[..., 3] = np.where(crop[..., 3] > ALPHA_MIN // 2, crop[..., 3], 0)
        side = max(crop.shape[0], crop.shape[1]) + 4
        out = np.zeros((side, side, 4), np.uint8)
        oy, ox = (side - crop.shape[0]) // 2, (side - crop.shape[1]) // 2
        out[oy:oy + crop.shape[0], ox:ox + crop.shape[1]] = crop
        path = os.path.join(OUT, "decal_%s.png" % name)
        Image.fromarray(out).save(path)
        print(name, "%dx%d" % (crop.shape[1], crop.shape[0]), "->", side)


main()
