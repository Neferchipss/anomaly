import re
import numpy as np
from lines import edge_polylines, polygonize, to_svg


def test_square_with_cross():
    img = np.full((300, 300), 255.0)
    img[50:52, 50:251] = 0; img[249:251, 50:251] = 0
    img[50:251, 50:52] = 0; img[50:251, 249:251] = 0
    img[149:151, 50:251] = 0; img[50:251, 149:151] = 0
    faces = polygonize(edge_polylines(img, min_len_px=10), snap_px=3)
    big = [f for f in faces if f.area > 3000]
    assert len(big) == 4
    areas = np.array([f.area for f in big])
    assert areas.std() / areas.mean() < 0.02


def test_svg_mm_scale(tmp_path):
    line = np.array([[10.0, 20.0], [110.0, 20.0]])
    p = tmp_path / "o.svg"
    to_svg([line], str(p), px_per_mm=2, height_px=100)
    txt = p.read_text()
    nums = [float(x) for x in re.findall(r"-?\d+\.?\d*", txt.split('d="')[1].split('"')[0])]
    (x0, y0, x1, y1) = nums[:4]
    assert abs((x1 - x0) - 50) < 0.5
    assert abs(y0 - (100 - 20) / 2) < 0.5         # y flipped to y-up, in mm
    assert 'mm"' in txt and 'viewBox="0 0 ' in txt
