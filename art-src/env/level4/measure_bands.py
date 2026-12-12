"""Prints the linear mean colour of each Level 4 trim band (used as `detail_mean` in l4_detail.gd).

Run:  python art-src/env/level4/measure_bands.py
Sheets are 2048 px; bands are pixel rows (top, bottom) picked inside the painted frames.
"""
import os

import numpy as np
from PIL import Image

TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "textures")
BANDS = {
    "wall": ("l4_trim_bunker_concrete", 530, 1010),
    "plate": ("l4_trim_military_steel", 530, 910),
    "hardware": ("l4_trim_military_steel", 940, 1115),  # latches and hinges, props (#1032)
    "sack": ("l4_trim_sandbag_canvas", 0, 480),  # four courses of bags (#1032)
}


def lin(a):
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def mean(name, y0=0, y1=2048):
    a = np.asarray(Image.open(os.path.join(TEX, name + ".png")).convert("RGB"), dtype=np.float32) / 255
    return [round(float(x), 4) for x in lin(a[y0:y1]).mean((0, 1))]


print("ground", Image.open(os.path.join(TEX, "l4_ground.png")).size, mean("l4_ground"))
for k, (n, y0, y1) in BANDS.items():
    print(k, n, y0, y1, mean(n, y0, y1))
