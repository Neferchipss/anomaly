"""Measures the linear mean colour of each Level 2 trim band (#1029); the numbers go into
game/art/env/level2/l2_detail.gd as `detail_mean`. Run: python art-src/env/level2/measure_bands.py
Rows are in the 1024 px game copies (the 2048 px sources downsampled)."""
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.join(HERE, "..", "..", "..", "game", "art", "env", "level2", "textures")
BANDS = {
    "l2_trim_concrete_brick": {"blocks": (6, 252), "plain": (262, 446), "brick": (562, 764), "cracked": (856, 1020)},
    "l2_trim_scrap_metal": {"plate": (6, 252), "corrug": (264, 452), "rustplate": (570, 764)},
    "l2_ground": {"ground": (0, 1024)},
}


def lin(a):
    a = a / 255.0
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


for sheet, bands in BANDS.items():
    a = np.asarray(Image.open(os.path.join(GAME, sheet + ".png")).convert("RGB")).astype(float)
    for name, (top, bottom) in bands.items():
        m = lin(a[top:bottom]).reshape(-1, 3).mean(0)
        print("%s %s %d %d Vector3(%.4f, %.4f, %.4f)" % (sheet, name, top, bottom, *m))
