"""Prints the linear mean colour of each Level 1 trim-sheet band (used as `detail_mean` in l1_detail.gd).

Run:  python art-src/env/level1/measure_bands.py
Bands are pixel rows (top, bottom) of trim_masonry.png, picked inside the painted frames.
"""
import os

import numpy as np
from PIL import Image

TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "textures")
BANDS = {"blocks": (6, 338), "plain": (352, 506), "plaster": (580, 764), "slab": (864, 1022)}


def lin(a):
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def mean(name, y0=0, y1=1024):
    a = np.asarray(Image.open(os.path.join(TEX, name + ".png")).convert("RGB"), dtype=np.float32) / 255
    return [round(float(x), 4) for x in lin(a[y0:y1]).mean((0, 1))]


# #965: metal and wood sheets (pixel rows picked inside the painted frames)
METAL = {"plates": (6, 250), "corrug": (264, 468), "bolts": (484, 542), "plain": (560, 730), "tread": (752, 836), "pipe": (876, 1012)}
WOOD = {"vplanks": (6, 244), "hplanks": (268, 456), "log": (480, 546), "canvas": (574, 762), "ends": (900, 1020)}

print("ground_sand", Image.open(os.path.join(TEX, "ground_sand.png")).size, mean("ground_sand"))
for k, b in BANDS.items():
    print(k, b, mean("trim_masonry", *b))
for k, b in METAL.items():
    print("metal", k, b, mean("trim_metal", *b))
for k, b in WOOD.items():
    print("wood", k, b, mean("trim_wood", *b))
