import os, sys
import numpy as np
import pytest
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))


def _disk(shape, center, r):
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]]
    return (xx - center[0]) ** 2 + (yy - center[1]) ** 2 <= r * r


def _stripes(shape, angle_deg, period):
    """Gray stripes whose lines run along angle_deg (x right, y down)."""
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]].astype(float)
    t = np.radians(angle_deg)
    v = -xx * np.sin(t) + yy * np.cos(t)          # distance across the stripes
    return 128 + 100 * np.cos(2 * np.pi * v / period)


@pytest.fixture
def disk():
    return _disk


@pytest.fixture
def stripes():
    return _stripes


@pytest.fixture
def tmp_png(tmp_path):
    n = [0]

    def save(arr, mode=None):
        n[0] += 1
        p = tmp_path / f"img{n[0]}.png"
        a = np.asarray(arr)
        if a.dtype == bool:
            a = a.astype(np.uint8) * 255
        Image.fromarray(np.clip(a, 0, 255).astype(np.uint8), mode).save(p)
        return str(p)
    return save
