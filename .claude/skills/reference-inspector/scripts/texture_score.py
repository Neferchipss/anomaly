"""Texture: detail spectrum, local contrast, dark gaps and highlights - at game
distance (downscaled, default 1/3) AND close range, as the constable judge.

Don't score single-strand thickness against AI concepts: they draw strands too thick.
The usual texture gap is dark gaps between locks + glossy crests (lock shape + soft key).

usage: python texture_score.py --ref R --ref-mask M --ours O --ours-mask M2 [--reg reg.json]
           [--game-scale 0.333] --out tex.json
"""
import argparse
import json

import numpy as np
from scipy import ndimage as nd

from ri_common import Similarity, warp_to, warp_mask, load_gray, emit, fail
from masks import load_mask


def band_spectrum(gray, mask, bands=((1, 2), (2, 4), (4, 8), (8, 16))):
    """Band energies (difference of Gaussians) inside the mask.
    contrast = (e[1]+e[2]) / mean, fine = (e[0]+e[1]) / mean, bands normalised to sum 1."""
    g = np.asarray(gray, float)
    m = nd.binary_erosion(np.asarray(mask, bool), iterations=2)
    out = []
    for lo, hi in bands:
        b = nd.gaussian_filter(g, lo) - nd.gaussian_filter(g, hi)
        out.append(float(np.sqrt((b[m] ** 2).mean())) if m.any() else 0.0)
    e = np.array(out)
    mean = float(g[m].mean()) if m.any() else 1.0
    return {"bands": (e / (e.sum() + 1e-9)).round(3).tolist(),
            "contrast": float(e[1] + e[2]) / (mean + 1e-6),
            "fine": float(e[0] + e[1]) / (mean + 1e-6)}


def percentiles(gray, mask, erode=6):
    m = np.asarray(mask, bool)
    if erode:
        m = nd.binary_erosion(m, iterations=erode)
    if not m.any():
        return {"p5": 0.0, "p90": 0.0, "warning": "empty mask"}
    v = np.asarray(gray, float)[m]
    return {"p5": float(np.percentile(v, 5)), "p90": float(np.percentile(v, 90))}


def texture_metrics(ref_gray, ref_m, ours_gray, ours_m, game_scale=1 / 3.0):
    """Pairs are [ref, ours].  Game distance = blur 1.2 then zoom by game_scale."""
    def gd(img):
        return nd.zoom(nd.gaussian_filter(np.asarray(img, float), 1.2), game_scale, order=1)

    def gm(m):
        return nd.zoom(np.asarray(m, float), game_scale, order=1) > 0.5

    lc3, lo3, cm3, om3 = gd(ref_gray), gd(ours_gray), gm(ref_m), gm(ours_m)
    sc, so = band_spectrum(lc3, cm3), band_spectrum(lo3, om3)
    cc, co = band_spectrum(ref_gray, ref_m), band_spectrum(ours_gray, ours_m)
    out = {
        "lock_contrast": [sc["contrast"], so["contrast"]],
        "fine_detail": [sc["fine"], so["fine"]],
        "dark_gaps_p5": [percentiles(lc3, cm3, 2)["p5"], percentiles(lo3, om3, 2)["p5"]],
        "close_contrast": [cc["contrast"], co["contrast"]],
        "close_gaps_p5": [percentiles(ref_gray, ref_m, 6)["p5"], percentiles(ours_gray, ours_m, 6)["p5"]],
        "highlight_p90": [percentiles(ref_gray, ref_m, 8)["p90"], percentiles(ours_gray, ours_m, 8)["p90"]],
        "texture_bands": [sc["bands"], so["bands"]],
    }
    out["texture_dist"] = float(np.abs(np.array(sc["bands"]) - np.array(so["bands"])).sum())
    if not np.asarray(ours_m, bool).any() or not np.asarray(ref_m, bool).any():
        out["warning"] = "empty mask"
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--ref", required=True)
    ap.add_argument("--ref-mask", required=True)
    ap.add_argument("--ours", required=True)
    ap.add_argument("--ours-mask", required=True)
    ap.add_argument("--reg")
    ap.add_argument("--game-scale", type=float, default=1 / 3.0)
    ap.add_argument("--out")
    a = ap.parse_args()
    try:
        ref, ours = load_gray(a.ref), load_gray(a.ours)
        rm, om = load_mask(a.ref_mask), load_mask(a.ours_mask)
    except OSError as e:
        fail(str(e))
    if a.reg:
        sim = Similarity.from_dict(json.load(open(a.reg))["sim"])
        ours, om = warp_to(ours, sim, ref.shape, cval=118), warp_mask(om, sim, ref.shape)
    emit(texture_metrics(ref, rm, ours, om, a.game_scale), a.out)


if __name__ == "__main__":
    main()
