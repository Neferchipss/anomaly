import numpy as np
from masks import color_mask, polygon_mask


def test_color_mask_red_with_alpha():
    a = np.zeros((10, 10, 4)); a[..., 3] = 255; a[2:5, 2:5, 0] = 255; a[..., 2] = 0
    a[0, 0] = [255, 0, 0, 0]          # transparent red: excluded
    m = color_mask(a, (255, 0, 0))
    assert m.sum() == 9 and not m[0, 0]


def test_polygon_mask():
    m = polygon_mask((100, 100), [(10, 10), (60, 10), (60, 60), (10, 60)])
    assert abs(m.sum() - 2500) < 150
