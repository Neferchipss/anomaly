"""Masks from flat-colour judge passes, polygons, or mask images.

Flat judge pass convention: the target part is rendered as pure emissive red
(255,0,0), the base (head / body) blue, lights off, transparent background.
"""
import numpy as np
from PIL import Image, ImageDraw


def color_mask(img, color=(255, 0, 0), tol=60, alpha_min=128):
    """Pixels within tol of color (every channel) and alpha > alpha_min."""
    a = np.asarray(img, float)
    d = np.abs(a[..., :3] - np.asarray(color, float)).max(-1) <= tol
    if a.shape[-1] == 4:
        d &= a[..., 3] > alpha_min
    return d


def channel_mask(img, channel=0, min_value=128, alpha_min=128):
    """Pixels whose channel > min_value and alpha > alpha_min (constable: red > 128).
    Keeps antialiased edge pixels a strict colour match would drop."""
    a = np.asarray(img, float)
    d = a[..., channel] > min_value
    if a.shape[-1] == 4:
        d &= a[..., 3] > alpha_min
    return d


def alpha_mask(img, alpha_min=128):
    a = np.asarray(img, float)
    return a[..., 3] > alpha_min if a.shape[-1] == 4 else np.ones(a.shape[:2], bool)


def polygon_mask(shape, pts):
    im = Image.new("L", (shape[1], shape[0]), 0)
    ImageDraw.Draw(im).polygon([tuple(map(float, p)) for p in pts], fill=255)
    return np.asarray(im) > 127


def load_mask(path, thresh=128):
    im = Image.open(path)
    if im.mode in ("RGBA", "LA"):
        a = np.asarray(im.convert("RGBA")).astype(float)
        return (a[..., :3].mean(-1) >= thresh) & (a[..., 3] >= 128)
    return np.asarray(im.convert("L")).astype(float) >= thresh


def load_rgba(path):
    return np.asarray(Image.open(path).convert("RGBA")).astype(float)
