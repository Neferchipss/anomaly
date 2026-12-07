"""Shared helpers for reference-inspector tools.

Conventions: float64 images 0-255, RGB HxWx3 or gray HxW; masks bool HxW;
points (x, y) in pixels with y down.
"""
import json
import math
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd

BG = 118.0  # grey that transparent render pixels are composited over (as in the constable judge)


def load_rgb(path, bg=BG):
    im = Image.open(path)
    if im.mode in ("RGBA", "LA", "PA") or (im.mode == "P" and "transparency" in im.info):
        a = np.asarray(im.convert("RGBA")).astype(float)
        al = a[..., 3:] / 255.0
        return a[..., :3] * al + bg * (1 - al)
    return np.asarray(im.convert("RGB")).astype(float)


def load_gray(path, bg=BG):
    return luminance(load_rgb(path, bg))


def luminance(rgb):
    rgb = np.asarray(rgb, float)
    return rgb.mean(2) if rgb.ndim == 3 else rgb


def save_img(arr, path):
    a = np.asarray(arr)
    if a.dtype == bool:
        a = a.astype(np.uint8) * 255
    Image.fromarray(np.clip(np.round(a), 0, 255).astype(np.uint8)).save(path)


class Similarity:
    """Maps source points to output points: p' = scale * R(angle) p + (tx, ty)."""

    def __init__(self, scale=1.0, angle_deg=0.0, tx=0.0, ty=0.0):
        self.scale, self.angle_deg, self.tx, self.ty = float(scale), float(angle_deg), float(tx), float(ty)

    def matrix(self):
        t = math.radians(self.angle_deg)
        c, s = math.cos(t) * self.scale, math.sin(t) * self.scale
        return np.array([[c, -s], [s, c]]), np.array([self.tx, self.ty])

    def apply(self, pts):
        A, b = self.matrix()
        return np.asarray(pts, float) @ A.T + b

    def inverse(self):
        A, b = self.matrix()
        Ai = np.linalg.inv(A)
        tb = -Ai @ b
        return Similarity(1.0 / self.scale, -self.angle_deg, tb[0], tb[1])

    def to_dict(self):
        return {"scale": self.scale, "angle_deg": self.angle_deg, "tx": self.tx, "ty": self.ty}

    @staticmethod
    def from_dict(d):
        return Similarity(d["scale"], d["angle_deg"], d["tx"], d["ty"])

    def __repr__(self):
        return f"Similarity({self.scale:.4f}, {self.angle_deg:.3f}, {self.tx:.2f}, {self.ty:.2f})"


def warp_to(img, sim, out_shape, order=1, cval=0.0):
    """Resample img into an out_shape frame; sim maps img (source) coords -> output coords."""
    img = np.asarray(img, float)
    H, W = out_shape[:2]
    yy, xx = np.mgrid[0:H, 0:W].astype(float)
    src = sim.inverse().apply(np.stack([xx.ravel(), yy.ravel()], 1))
    sx, sy = src[:, 0].reshape(H, W), src[:, 1].reshape(H, W)
    if img.ndim == 3:
        return np.stack([nd.map_coordinates(img[..., c], [sy, sx], order=order, cval=cval)
                         for c in range(img.shape[2])], -1)
    return nd.map_coordinates(img, [sy, sx], order=order, cval=cval)


def warp_mask(mask, sim, out_shape):
    return warp_to(np.asarray(mask, float), sim, out_shape, order=1) > 0.5


def px_to_mm(px, px_per_mm):
    return float(px) / float(px_per_mm)


def falloff(err, bad):
    """Linear score: 100 at err 0, 0 at err >= bad (constable judge rule)."""
    return max(0.0, 100.0 * (1.0 - float(err) / float(bad)))


def clean(o):
    """Make results JSON-safe: numpy -> python, NaN/inf -> None."""
    if isinstance(o, dict):
        return {str(k): clean(v) for k, v in o.items()}
    if isinstance(o, (list, tuple)):
        return [clean(v) for v in o]
    if isinstance(o, np.ndarray):
        return clean(o.tolist())
    if isinstance(o, (np.floating, float)):
        f = float(o)
        return None if not math.isfinite(f) else round(f, 6)
    if isinstance(o, (np.integer,)):
        return int(o)
    if isinstance(o, np.bool_):
        return bool(o)
    return o


def emit(result, out=None):
    txt = json.dumps(clean(result), indent=1)
    if out:
        with open(out, "w") as f:
            f.write(txt)
    print(txt)


def fail(msg):
    print(f"error: {msg}", file=sys.stderr)
    sys.exit(2)
