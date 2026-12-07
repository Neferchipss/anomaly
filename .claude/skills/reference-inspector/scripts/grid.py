"""Gridded, zoomed crops of a reference for dissection and landmark reading.

Grid lines and labels are in SOURCE pixel coordinates, so a value read off a
crop maps straight back to the full image.

usage: python grid.py IMG [--step 50] [--crop x0 y0 x1 y1] [--zoom 3] --out PATH
"""
import argparse

import numpy as np
from PIL import Image, ImageDraw

from ri_common import load_rgb, fail


def make_grid(img, step_px=50, crop=None, zoom=1.0, color=(255, 40, 200)):
    img = np.asarray(img, float)
    H, W = img.shape[:2]
    x0, y0, x1, y1 = crop if crop else (0, 0, W, H)
    x0, y0 = max(0, int(x0)), max(0, int(y0))
    x1, y1 = min(W, int(x1)), min(H, int(y1))
    if x1 <= x0 or y1 <= y0:
        raise ValueError("empty crop")
    sub = img[y0:y1, x0:x1]
    if sub.ndim == 2:
        sub = np.stack([sub] * 3, -1)
    im = Image.fromarray(np.clip(sub, 0, 255).astype(np.uint8))
    ow, oh = int(round((x1 - x0) * zoom)), int(round((y1 - y0) * zoom))
    im = im.resize((ow, oh), Image.NEAREST if zoom >= 2 else Image.BILINEAR)
    dr = ImageDraw.Draw(im)
    gx = (x0 // step_px + (1 if x0 % step_px else 0)) * step_px
    for x in range(gx, x1, step_px):
        X = int(round((x - x0) * zoom))
        dr.line([(X, 0), (X, oh)], fill=color, width=1)
        dr.text((X + 2, 2), str(x), fill=color)
    gy = (y0 // step_px + (1 if y0 % step_px else 0)) * step_px
    for y in range(gy, y1, step_px):
        Y = int(round((y - y0) * zoom))
        dr.line([(0, Y), (ow, Y)], fill=color, width=1)
        dr.text((2, Y + 2), str(y), fill=color)
    return np.asarray(im).astype(float)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("img")
    ap.add_argument("--step", type=int, default=50)
    ap.add_argument("--crop", type=float, nargs=4)
    ap.add_argument("--zoom", type=float, default=1.0)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    try:
        out = make_grid(load_rgb(a.img), a.step, a.crop, a.zoom)
    except (OSError, ValueError) as e:
        fail(str(e))
    Image.fromarray(out.astype(np.uint8)).save(a.out)
    print(a.out)


if __name__ == "__main__":
    main()
