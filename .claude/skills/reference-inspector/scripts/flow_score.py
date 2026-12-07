"""Direction fields (hair flow, brush strokes, panel/groove direction) and their error.

Scale matters: on wavy hair a strand-scale filter only sees the lit rising half of
each wave and reads "/" everywhere.  Use a LOCK-scale Gabor (wavelength ~ spacing of
the dark gaps between locks) for guide direction and the flow score; keep strand scale
for texture.  Angles are radians in [0, pi), image coords (x right, y down).

The reference field can be saved (--field) as .npz {theta, conf} and fed to the build
(e.g. a Houdini python SOP that projects it onto the scalp as v@flow).

usage: python flow_score.py --ref R --ours O --mask M [--ours-mask M2] [--reg reg.json]
           [--wavelength 15] [--method gabor|tensor] --out flow.json [--field ref.npz] [--sheet flow.png]
"""
import argparse
import json

import numpy as np
from scipy import ndimage as nd
from scipy.signal import fftconvolve

from ri_common import Similarity, warp_to, warp_mask, load_gray, save_img, emit, fail
from masks import load_mask


def orient_tensor(gray, mask, sigma_grad=1.5, sigma_avg=6):
    """Structure-tensor direction (along the strands) and coherence 0-1 (times mask)."""
    g = nd.gaussian_filter(np.asarray(gray, float), sigma_grad)
    gx, gy = nd.sobel(g, 1), nd.sobel(g, 0)
    J = [nd.gaussian_filter(a, sigma_avg) for a in (gx * gx, gy * gy, gx * gy)]
    th = 0.5 * np.arctan2(2 * J[2], J[0] - J[1]) + np.pi / 2
    lam = np.sqrt((J[0] - J[1]) ** 2 + 4 * J[2] ** 2)
    coh = lam / (J[0] + J[1] + 1e-6)
    return np.mod(th, np.pi), coh * np.asarray(mask, float)


def orient_gabor(gray, mask, wavelength=15.0, sigma_u=13.0, sigma_v=5.0, k=24, smooth=14,
                 pre_blur=2.5, highpass=18, half=30):
    """Gabor-bank direction at a chosen scale (constable lock-scale defaults) and confidence."""
    m = np.asarray(mask, float)
    lum = nd.gaussian_filter(np.asarray(gray, float), pre_blur)
    lum = lum - nd.gaussian_filter(lum, highpass)
    ang = np.arange(k) * np.pi / k
    yy, xx = np.mgrid[-half:half + 1, -half:half + 1].astype(float)
    resp = []
    for t in ang:
        u = xx * np.cos(t) + yy * np.sin(t)
        v = -xx * np.sin(t) + yy * np.cos(t)
        ker = np.exp(-(u * u / (2 * sigma_u ** 2) + v * v / (2 * sigma_v ** 2))) * np.cos(2 * np.pi * v / wavelength)
        ker -= ker.mean()
        resp.append(np.abs(fftconvolve(lum, ker, mode="same")))
    resp = np.array(resp)
    th0 = ang[resp.argmax(0)]
    conf = (resp.max(0) - np.median(resp, 0)) / (resp.max(0) + 1e-6)
    w = conf * m
    c2 = nd.gaussian_filter(np.cos(2 * th0) * w, smooth)
    s2 = nd.gaussian_filter(np.sin(2 * th0) * w, smooth)
    ww = nd.gaussian_filter(w, smooth) + 1e-6
    return np.mod(0.5 * np.arctan2(s2, c2), np.pi), np.sqrt(c2 ** 2 + s2 ** 2) / ww


def angle_error(theta_ref, conf_ref, theta_ours, conf_ours, region=None):
    """Confidence-weighted pi-periodic angle error (degrees)."""
    d = np.abs(np.asarray(theta_ref) - np.asarray(theta_ours))
    d = np.minimum(d, np.pi - d)
    w = np.sqrt(np.clip(conf_ref, 0, None) * np.clip(conf_ours, 0, None))
    if region is not None:
        w = w * np.asarray(region, float)
    if w.sum() <= 1e-9:
        return {"err_deg": 0.0, "p90_deg": 0.0, "map": np.degrees(d), "weight": w, "warning": "no overlap"}
    deg = np.degrees(d)
    order = np.argsort(deg.ravel())
    cw = np.cumsum(w.ravel()[order]) / w.sum()
    p90 = float(deg.ravel()[order][np.searchsorted(cw, 0.9)])
    return {"err_deg": float((deg * w).sum() / w.sum()), "p90_deg": p90, "map": deg, "weight": w}


def save_field(theta, conf, path_npz):
    np.savez_compressed(path_npz, theta=theta.astype(np.float32), conf=conf.astype(np.float32))


def error_sheet(gray, err_deg, weight, bad=45.0):
    """Green = agrees, red = off by >= bad degrees; faint grey where there's no confidence."""
    out = np.zeros(gray.shape + (3,))
    on = weight > 0.05
    t = np.clip(err_deg / bad, 0, 1)
    out[..., 0] = t * 255 * on
    out[..., 1] = (1 - t) * 255 * on
    return out * 0.8 + np.asarray(gray, float)[..., None] * 0.2


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--ref", required=True)
    ap.add_argument("--ours", required=True)
    ap.add_argument("--mask", required=True, help="reference part mask")
    ap.add_argument("--ours-mask")
    ap.add_argument("--reg")
    ap.add_argument("--method", choices=["gabor", "tensor"], default="gabor")
    ap.add_argument("--wavelength", type=float, default=15.0)
    ap.add_argument("--out")
    ap.add_argument("--field")
    ap.add_argument("--sheet")
    a = ap.parse_args()
    try:
        ref, ours = load_gray(a.ref), load_gray(a.ours)
        rm = load_mask(a.mask)
        om = load_mask(a.ours_mask) if a.ours_mask else None
    except OSError as e:
        fail(str(e))
    if a.reg:
        sim = Similarity.from_dict(json.load(open(a.reg))["sim"])
        ours = warp_to(ours, sim, ref.shape, cval=118)
        om = warp_mask(om, sim, ref.shape) if om is not None else None
    elif ours.shape != ref.shape:
        fail("images differ in size; pass --reg")
    om = rm if om is None else om
    f = (lambda g, m: orient_gabor(g, m, a.wavelength)) if a.method == "gabor" else orient_tensor
    tr, cr = f(ref, rm)
    to, co = f(ours, om)
    e = angle_error(tr, cr, to, co, rm & om)
    if a.field:
        save_field(tr, cr, a.field)
    if a.sheet:
        save_img(error_sheet(ours, e["map"], e["weight"]), a.sheet)
    emit({k: v for k, v in e.items() if k not in ("map", "weight")}, a.out)


if __name__ == "__main__":
    main()
