"""Prints the linear mean colour of each Level 5 texture band (used as `detail_mean` in l5_detail.gd).

Run:  python art-src/env/level5/measure_bands.py
Bands are (top, bottom) in 1024ths of the sheet height, the unit the detail shader uses; the sheets are 2048 px.
"""
import os

import numpy as np
from PIL import Image

TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "textures")
BANDS = {
    "l5_trim_furnace_brick": {"brick": (3, 253), "slab": (261, 456), "girder": (466, 557)},
    "l5_trim_industrial_steel": {"plates": (3, 253), "bolts": (464, 561), "frame": (871, 1020), "plain": (900, 984)},
    "l5_ground": {"ground": (0, 1024)},
}


def lin(a):
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


for sheet, bands in BANDS.items():
    img = Image.open(os.path.join(TEX, sheet + ".png")).convert("RGB")
    a = np.asarray(img, dtype=np.float32) / 255
    s = a.shape[0] / 1024.0
    for name, (y0, y1) in bands.items():
        print(sheet, name, (y0, y1), [round(float(x), 4) for x in lin(a[int(y0 * s):int(y1 * s)]).mean((0, 1))])
