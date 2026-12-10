"""Writes the shared Remnant palette strip and glow mask (swatch order = constants in build_remnants.py).

Run from the repo root: python art-src/props/remnants/make_palette.py
"""
from PIL import Image

# BONE, BONE_SH, RUST, RUST_DK, INK, TAN, BONE_HI, METAL
COLS = ["e6dcc0", "bcb092", "b0572f", "74402a", "3a3235", "c0a46c", "f6eed8", "b4aea2"]
GLOW_SWATCH = 6  # BONE_HI: the only swatch the pickup's emission pulse lights
OUT = "game/art/props/remnants/"

im = Image.new("RGB", (8, 1))
for i, c in enumerate(COLS):
    im.putpixel((i, 0), tuple(int(c[k:k + 2], 16) for k in (0, 2, 4)))
im.resize((64, 8), Image.NEAREST).save(OUT + "remnant_palette.png")
m = Image.new("L", (8, 1), 0)
m.putpixel((GLOW_SWATCH, 0), 255)
m.resize((64, 8), Image.NEAREST).save(OUT + "remnant_glow_mask.png")
