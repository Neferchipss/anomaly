"""Shape scoring: outline overlap, edge offsets in mm, part proportions.

Masks must already be in the same (reference) pixel frame - warp ours with the
registration first (--reg).  Signs: + = ours further out / larger.

usage: python shape_score.py --ref-mask R --ours-mask O [--reg reg.json]
           --px-per-mm K [--band axis first r0 r1]... --out m.json
"""
import argparse
import json

import numpy as np
from scipy import ndimage as nd

from ri_common import Similarity, warp_mask, emit, fail
from masks import load_mask

EMPTY = "empty mask"


def outline_metrics(ref_m, ours_m, base_mask=None):
    """base_mask (optional): our base surface (e.g. head alpha); holes are only counted on it."""
    ref_m, ours_m = np.asarray(ref_m, bool), np.asarray(ours_m, bool)
    if not ref_m.any() or not ours_m.any():
        return {"iou": 0.0, "missing_pct": 100.0 if ref_m.any() else 0.0, "extra_pct": 0.0,
                "holes_pct": 0.0, "warning": EMPTY + (" (reference)" if not ref_m.any() else " (ours)")}
    inter, union = (ref_m & ours_m).sum(), (ref_m | ours_m).sum()
    hull = nd.binary_fill_holes(nd.binary_closing(ours_m, iterations=12))
    if base_mask is not None:
        hull &= nd.binary_erosion(np.asarray(base_mask, bool), iterations=3)
    return {
        "iou": float(inter / union),
        "missing_pct": float((ref_m & ~ours_m).sum() / ref_m.sum() * 100),
        "extra_pct": float((ours_m & ~ref_m).sum() / ref_m.sum() * 100),
        "holes_pct": float((hull & ~ours_m).sum() / max(hull.sum(), 1) * 100),
    }


def edges(mask, axis, first=True):
    """Per line along `axis`: index of the first/last mask pixel; NaN where none."""
    mask = np.asarray(mask, bool)
    if first:
        idx = mask.argmax(axis)
    else:
        idx = mask.shape[axis] - 1 - np.flip(mask, axis).argmax(axis)
    return np.where(mask.any(axis), idx, np.nan).astype(float)


def edge_offset_mm(ref_m, ours_m, axis, first, band, px_per_mm):
    """Offset of ours' boundary vs the reference along `axis` (0 = top/bottom edge per column,
    1 = left/right edge per row). first=True is the low-index side (top / left).
    + = ours further out. band = slice over the other axis (rows for axis 1, cols for axis 0)."""
    r, o = np.asarray(ref_m, bool), np.asarray(ours_m, bool)
    if band is not None:
        r = r[band] if axis == 1 else r[:, band]
        o = o[band] if axis == 1 else o[:, band]
    er, eo = edges(r, axis, first), edges(o, axis, first)
    ok = ~np.isnan(er) & ~np.isnan(eo)
    if not ok.any():
        return {"mean_mm": 0.0, "absmean_mm": 0.0, "profile_mm": [], "warning": EMPTY}
    sign = 1.0 if first else -1.0
    d = (er[ok] - eo[ok]) * sign / px_per_mm
    return {"mean_mm": float(d.mean()), "absmean_mm": float(np.abs(d).mean()),
            "profile_mm": [float(x) for x in d[::max(1, len(d) // 16)]]}


def proportions(landmarks_ref, landmarks_ours, pairs=(), ratios=(), px_per_mm=1.0):
    """Distances (mm) between named landmarks and ratios of distances; err = ours - ref."""
    def dist(L, a, b):
        return float(np.hypot(*(np.asarray(L[a], float) - np.asarray(L[b], float))))
    out = {"dist_mm": {}, "ratio": {}}
    for a, b in pairs:
        rv, ov = dist(landmarks_ref, a, b) / px_per_mm, dist(landmarks_ours, a, b) / px_per_mm
        out["dist_mm"][f"{a}-{b}"] = {"ref": rv, "ours": ov, "err": ov - rv}
    for (a, b), (c, d) in ratios:
        rv = dist(landmarks_ref, a, b) / max(dist(landmarks_ref, c, d), 1e-9)
        ov = dist(landmarks_ours, a, b) / max(dist(landmarks_ours, c, d), 1e-9)
        out["ratio"][f"{a}-{b}/{c}-{d}"] = {"ref": rv, "ours": ov, "err": ov - rv}
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--ref-mask", required=True)
    ap.add_argument("--ours-mask", required=True)
    ap.add_argument("--reg")
    ap.add_argument("--px-per-mm", type=float, required=True)
    ap.add_argument("--band", nargs=4, action="append", metavar=("AXIS", "FIRST", "LO", "HI"),
                    help="edge offset: axis 0|1, first 1|0, band range lo hi")
    ap.add_argument("--out")
    a = ap.parse_args()
    try:
        ref = load_mask(a.ref_mask)
        ours = load_mask(a.ours_mask)
        if a.reg:
            ours = warp_mask(ours, Similarity.from_dict(json.load(open(a.reg))["sim"]), ref.shape)
        elif ours.shape != ref.shape:
            fail("masks differ in size; pass --reg")
    except OSError as e:
        fail(str(e))
    res = {"outline": outline_metrics(ref, ours), "edges": {}}
    for ax, fi, lo, hi in a.band or []:
        k = f"axis{ax}_{'first' if fi == '1' else 'last'}_{lo}_{hi}"
        res["edges"][k] = edge_offset_mm(ref, ours, int(ax), fi == "1", slice(int(lo), int(hi)), a.px_per_mm)
    emit(res, a.out)


if __name__ == "__main__":
    main()
