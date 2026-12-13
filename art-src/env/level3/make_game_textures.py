"""Writes the 1024 px game copies of the Level 3 texture set (#1057) and prints each band's linear mean.

Run:  python art-src/env/level3/make_game_textures.py
The means are `detail_mean` in game/art/env/level3/l3_detail.gd and apply_trim.py. Bands are pixel rows
(top, bottom) of the 1024 px copy, picked inside the dark frames between bands.
"""
import os

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
SRC = os.path.join(HERE, "textures")
OUT = os.path.join(HERE, "..", "..", "..", "game", "art", "env", "level3", "textures")
SHEETS = ["l3_trim_plaster_mudbrick", "l3_trim_tin_wood", "l3_trim_fabric", "l3_ground", "l3_decals"]


def lin(a):
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def main():
    os.makedirs(OUT, exist_ok=True)
    for name in SHEETS:
        img = Image.open(os.path.join(SRC, name + ".png"))
        img.resize((1024, 1024), Image.LANCZOS).save(os.path.join(OUT, name + ".png"), optimize=True)


if __name__ == "__main__":
    main()
