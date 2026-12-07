import numpy as np
from grid import make_grid
from ri_common import load_rgb


def test_grid_labels_source_coords():
    img = np.full((400, 400, 3), 200.0)
    out = make_grid(img, step_px=50, crop=(100, 100, 300, 300), zoom=2.0)
    assert out.shape[:2] == (400, 400)
    x = (150 - 100) * 2                      # source x=150 grid line
    col = out[200:260, x]                    # below the label area
    assert (np.abs(col - 200).sum(1) > 30).any()


def test_rgba_input(tmp_png):
    a = np.zeros((60, 60, 4), np.uint8)
    p = tmp_png(a, "RGBA")
    img = load_rgb(p)
    out = make_grid(img, step_px=20)
    assert out.shape[:2] == (60, 60) and np.isclose(img[30, 30], 118).all()
