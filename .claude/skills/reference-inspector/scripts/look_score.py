"""Look / material / lighting comparison.  STATUS: UNPROVEN - tested on synthetic
images only.  On its first real job, validate it (determinism, sensitivity, does the
score agree with the user's eye) before trusting the numbers, then save that case as
the look regression fixture under examples/.

Two modes:
  region  geometry already matches (registered): CIELAB dE / dL / dSat per named region.
  global  shapes differ (style reference of another scene): value histogram distance,
          5-colour palette dE, contrast / saturation / edge-softness ratios (ours / ref).

usage: python look_score.py --ref R --ours O [--reg reg.json]
           [--regions regions.json  {"name": "mask.png", ...}]
           [--mask-ref M --mask-ours M2] --out look.json
"""
import argparse
import json
import os

import cv2
import numpy as np

from ri_common import Similarity, warp_to, warp_mask, load_rgb, luminance, emit, fail
from masks import load_mask

STATUS = "unproven"


def _lab(rgb):
    u8 = np.clip(np.asarray(rgb, float), 0, 255).astype(np.uint8)
    lab = cv2.cvtColor(u8, cv2.COLOR_RGB2LAB).astype(float)
    lab[..., 0] *= 100 / 255.0
    lab[..., 1:] -= 128
    return lab


def value_stats(gray, mask):
    v = np.asarray(gray, float)[np.asarray(mask, bool)]
    if v.size == 0:
        return {"p5": 0, "p50": 0, "p95": 0, "range": 0, "hist": [0] * 16, "warning": "empty mask"}
    h, _ = np.histogram(v, 16, (0, 255))
    p5, p50, p95 = np.percentile(v, [5, 50, 95])
    return {"p5": float(p5), "p50": float(p50), "p95": float(p95), "range": float(p95 - p5),
            "hist": (h / h.sum()).round(4).tolist()}


def region_delta_e(ref_rgb, ours_rgb, regions):
    """Matched-geometry mode. regions = {name: bool mask in the reference frame}."""
    lr, lo = _lab(ref_rgb), _lab(ours_rgb)
    out = {}
    for name, m in regions.items():
        m = np.asarray(m, bool)
        if not m.any():
            out[name] = {"dE_mean": 0.0, "dL": 0.0, "dSat": 0.0, "warning": "empty region"}
            continue
        a, b = lr[m], lo[m]
        out[name] = {
            "dE_mean": float(np.sqrt(((a - b) ** 2).sum(1)).mean()),
            "dL": float(b[:, 0].mean() - a[:, 0].mean()),
            "dSat": float(np.hypot(b[:, 1], b[:, 2]).mean() - np.hypot(a[:, 1], a[:, 2]).mean()),
        }
    return out


def _palette(rgb, mask, k=5):
    px = _lab(rgb)[np.asarray(mask, bool)].astype(np.float32)
    if len(px) < k:
        return np.zeros((k, 3)), np.ones(k) / k
    if len(px) > 20000:
        px = px[np.random.default_rng(0).choice(len(px), 20000, replace=False)]
    crit = (cv2.TERM_CRITERIA_EPS + cv2.TERM_CRITERIA_MAX_ITER, 50, 0.1)
    cv2.setRNGSeed(0)
    _, lab, cen = cv2.kmeans(px, k, None, crit, 3, cv2.KMEANS_PP_CENTERS)
    w = np.bincount(lab.ravel(), minlength=k) / len(lab)
    return cen.astype(float), w


def _palette_de(ca, wa, cb, wb):
    """Greedy match of palette colours by dE, weighted by the reference weights."""
    used, tot = set(), 0.0
    for i in np.argsort(-wa):
        d = [(np.linalg.norm(ca[i] - cb[j]), j) for j in range(len(cb)) if j not in used]
        dd, j = min(d)
        used.add(j)
        tot += wa[i] * dd
    return float(tot)


def _softness(gray, mask):
    g = np.clip(np.asarray(gray, float), 0, 255).astype(np.uint8)
    e = cv2.Canny(g, 40, 120) > 0
    e &= np.asarray(mask, bool)
    gm = np.hypot(cv2.Sobel(g, cv2.CV_64F, 1, 0), cv2.Sobel(g, cv2.CV_64F, 0, 1))
    return float(gm[e].mean()) if e.any() else 0.0


def global_look(ref_rgb, ref_m, ours_rgb, ours_m):
    """Shapes-differ mode: compares distributions, not pixels."""
    gr, go = luminance(ref_rgb), luminance(ours_rgb)
    vr, vo = value_stats(gr, ref_m), value_stats(go, ours_m)
    ca, wa = _palette(ref_rgb, ref_m)
    cb, wb = _palette(ours_rgb, ours_m)
    sat = lambda rgb, m: float(np.hypot(*_lab(rgb)[np.asarray(m, bool)][:, 1:].T).mean()) if np.asarray(m).any() else 0.0
    sr, so = sat(ref_rgb, ref_m), sat(ours_rgb, ours_m)
    er, eo = _softness(gr, ref_m), _softness(go, ours_m)
    return {
        "status": STATUS,
        "value_hist_dist": float(np.abs(np.array(vr["hist"]) - np.array(vo["hist"])).sum() / 2),
        "value_ref": vr, "value_ours": vo,
        "palette_dE": _palette_de(ca, wa, cb, wb),
        "contrast_ratio": vo["range"] / max(vr["range"], 1e-6),
        "saturation_ratio": so / max(sr, 1e-6),
        "edge_softness_ratio": eo / max(er, 1e-6),
    }


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--ref", required=True)
    ap.add_argument("--ours", required=True)
    ap.add_argument("--reg")
    ap.add_argument("--regions")
    ap.add_argument("--mask-ref")
    ap.add_argument("--mask-ours")
    ap.add_argument("--out")
    a = ap.parse_args()
    try:
        ref, ours = load_rgb(a.ref), load_rgb(a.ours)
        res = {"status": STATUS}
        if a.regions:
            if not a.reg and ours.shape != ref.shape:
                fail("region mode needs matching geometry: pass --reg")
            if a.reg:
                ours = warp_to(ours, Similarity.from_dict(json.load(open(a.reg))["sim"]), ref.shape, cval=118)
            base = os.path.dirname(os.path.abspath(a.regions))
            regs = {k: load_mask(os.path.join(base, v)) for k, v in json.load(open(a.regions)).items()}
            res["regions"] = region_delta_e(ref, ours, regs)
        mr = load_mask(a.mask_ref) if a.mask_ref else np.ones(ref.shape[:2], bool)
        mo = load_mask(a.mask_ours) if a.mask_ours else np.ones(ours.shape[:2], bool)
        res["global"] = global_look(ref, mr, ours, mo)
    except (OSError, ValueError, KeyError) as e:
        fail(str(e))
    emit(res, a.out)


if __name__ == "__main__":
    main()
