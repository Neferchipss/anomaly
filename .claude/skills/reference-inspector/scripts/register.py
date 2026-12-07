"""Register our render to the reference (render -> reference pixel frame).

Two methods:
  landmarks  least-squares similarity from matching points (Umeyama); reports RMS px.
  edges      shift + scale by edge-magnitude correlation over a stable region
             (face, wheel arches...), never over the part being fitted; reports peak 0-1.
Always look at the 50/50 blend: doubled features = misregistered.

usage:
  python register.py --ref R --ours O --landmarks pts.json --out reg.json --sheet check.png
      pts.json = {"ref": [[x,y],...], "ours": [[x,y],...]}
  python register.py --ref R --ours O --edges [--region mask.png] --out reg.json --sheet check.png
"""
import argparse
import json

import numpy as np
from scipy import ndimage as nd
from scipy.signal import fftconvolve

from ri_common import Similarity, warp_to, load_rgb, luminance, save_img, emit, fail


def solve_landmarks(src_pts, dst_pts):
    """Similarity mapping src -> dst (Umeyama). Returns (Similarity, rms_px)."""
    s = np.asarray(src_pts, float)
    d = np.asarray(dst_pts, float)
    if s.shape != d.shape or len(s) < 2:
        raise ValueError("need >= 2 matching points")
    ms, md = s.mean(0), d.mean(0)
    S, D = s - ms, d - md
    C = D.T @ S / len(s)
    U, sig, Vt = np.linalg.svd(C)
    E = np.diag([1, np.sign(np.linalg.det(U @ Vt))])
    R = U @ E @ Vt
    var = (S ** 2).sum() / len(s)
    scale = float((sig * np.diag(E)).sum() / var)
    t = md - scale * R @ ms
    sim = Similarity(scale, np.degrees(np.arctan2(R[1, 0], R[0, 0])), t[0], t[1])
    rms = float(np.sqrt(((sim.apply(s) - d) ** 2).sum(1).mean()))
    return sim, rms


def _edges(g):
    g = nd.gaussian_filter(np.asarray(g, float), 2)
    return np.hypot(nd.sobel(g, 0), nd.sobel(g, 1))


def _corr(ref_e, ours_e):
    a = ref_e - ref_e.mean()
    b = ours_e - ours_e.mean()
    c = fftconvolve(a, b[::-1, ::-1], mode="same")
    norm = np.sqrt((a ** 2).sum() * (b ** 2).sum()) + 1e-9
    iy, ix = np.unravel_index(np.argmax(c), c.shape)

    def sub(v, i, n):
        if 0 < i < n - 1:
            den = v[i - 1] - 2 * v[i] + v[i + 1]
            return i + (0.5 * (v[i - 1] - v[i + 1]) / den if den != 0 else 0)
        return float(i)
    fy, fx = sub(c[:, ix], iy, c.shape[0]), sub(c[iy, :], ix, c.shape[1])
    H, W = ref_e.shape
    return float(c[iy, ix] / norm), fx - W // 2, fy - H // 2


SCALES = np.linspace(0.8, 1.25, 19)
PEAK_MIN = 0.3


def _base_scale(ref_shape, ours_shape):
    return float(np.sqrt((ref_shape[0] * ref_shape[1]) / float(ours_shape[0] * ours_shape[1])))


def solve_edges(ref_gray, ours_gray, region_mask=None, scales=SCALES):
    """Shift + scale (no rotation) taking ours -> ref. Returns (Similarity, peak 0-1).
    `scales` are relative to the size ratio of the two images, so a 2x render is searched around 0.5."""
    ref_e = _edges(luminance(ref_gray))
    if region_mask is not None:
        ref_e = ref_e * nd.gaussian_filter(np.asarray(region_mask, float), 3)
    ours_e = _edges(luminance(ours_gray))
    scales = np.asarray(scales, float) * _base_scale(ref_e.shape, ours_e.shape)

    def score(s):
        w = warp_to(ours_e, Similarity(s, 0, 0, 0), ref_e.shape)
        p, dx, dy = _corr(ref_e, w)
        return p, dx, dy

    best = max(((score(s), s) for s in scales), key=lambda r: r[0][0])
    step = (scales[1] - scales[0]) if len(scales) > 1 else 0.02
    fine = np.linspace(best[1] - step, best[1] + step, 21)
    (p, dx, dy), s = max(((score(s), s) for s in fine), key=lambda r: r[0][0])
    return Similarity(s, 0, dx, dy), p


def edge_fit_warnings(sim, peak, ref_shape, ours_shape, scales=SCALES, peak_min=PEAK_MIN):
    """Reasons not to trust an edge registration (empty list = no warning)."""
    w = []
    if peak < peak_min:
        w.append(f"low correlation peak {peak:.2f} < {peak_min}")
    b = _base_scale(ref_shape, ours_shape)
    lo, hi = scales[0] * b, scales[-1] * b
    step = (scales[1] - scales[0]) * b if len(scales) > 1 else 0
    if sim.scale <= lo + step or sim.scale >= hi - step:
        w.append(f"scale {sim.scale:.3f} at the edge of the search range [{lo:.3f}, {hi:.3f}]")
    return w


def landmark_fit_warnings(rms_px, rms_max=3.0):
    return [f"landmark RMS {rms_px:.1f} px > {rms_max}"] if rms_px > rms_max else []


def blend_overlay(ref_rgb, ours_rgb_warped):
    """50/50 blend and an edge overlay (cyan = reference edges, orange = ours)."""
    ref = np.asarray(ref_rgb, float)
    ours = np.asarray(ours_rgb_warped, float)
    blend = 0.5 * ref + 0.5 * ours
    ov = ref * 0.6
    for img, col in ((ref, (0, 230, 255)), (ours, (255, 120, 0))):
        e = _edges(luminance(img))
        m = e > np.percentile(e, 92)
        ov[m] = col
    return blend, ov


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--ref", required=True)
    ap.add_argument("--ours", required=True)
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument("--landmarks")
    g.add_argument("--edges", action="store_true")
    ap.add_argument("--region")
    ap.add_argument("--out", required=True)
    ap.add_argument("--sheet")
    a = ap.parse_args()
    try:
        ref, ours = load_rgb(a.ref), load_rgb(a.ours)
        if a.landmarks:
            pts = json.load(open(a.landmarks))
            sim, rms = solve_landmarks(pts["ours"], pts["ref"])
            res = {"method": "landmarks", "rms_px": rms, "warnings": landmark_fit_warnings(rms)}
        else:
            reg = load_rgb(a.region).mean(2) > 128 if a.region else None
            sim, peak = solve_edges(ref, ours, reg)
            res = {"method": "edges", "peak": peak,
                   "warnings": edge_fit_warnings(sim, peak, ref.shape[:2], ours.shape[:2])}
    except (OSError, ValueError, KeyError) as e:
        fail(str(e))
    res.update({"sim": sim.to_dict(), "ref_shape": list(ref.shape[:2])})
    if a.sheet:
        w = warp_to(ours, sim, ref.shape, cval=118)
        b, o = blend_overlay(ref, w)
        save_img(np.concatenate([b, o], 1), a.sheet)
        res["sheet"] = a.sheet
    emit(res, a.out)


if __name__ == "__main__":
    main()
