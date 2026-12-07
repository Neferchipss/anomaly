import json, math
import numpy as np
from shape_score import outline_metrics, edge_offset_mm, proportions
from ri_common import clean


def _iou_analytic(r, d):
    a = 2 * r * r * math.acos(d / (2 * r)) - d / 2 * math.sqrt(4 * r * r - d * d)
    u = 2 * math.pi * r * r - a
    return a / u


def test_iou_known(disk):
    a = disk((300, 300), (150, 150), 50); b = disk((300, 300), (170, 150), 50)
    m = outline_metrics(a, b)
    assert abs(m["iou"] - _iou_analytic(50, 20)) < 0.01


def test_edge_offset_sign(disk):
    ref = disk((300, 300), (150, 150), 50); ours = disk((300, 300), (150, 150), 60)
    r = edge_offset_mm(ref, ours, axis=1, first=False, band=slice(140, 160), px_per_mm=2)
    assert abs(r["mean_mm"] - 5) < 0.5          # right side 10 px further out = +5 mm


def test_proportions():
    ref = {"a": (0, 0), "b": (100, 0), "c": (0, 50)}
    ours = {"a": (10, 10), "b": (110, 10), "c": (10, 60)}
    p = proportions(ref, ours, pairs=[("a", "b")], ratios=[(("a", "b"), ("a", "c"))], px_per_mm=2)
    assert p["dist_mm"]["a-b"]["ref"] == 50 and p["dist_mm"]["a-b"]["err"] == 0
    assert p["ratio"]["a-b/a-c"]["err"] == 0


def test_empty_ours_mask(disk):
    ref = disk((100, 100), (50, 50), 20); ours = np.zeros_like(ref)
    m = outline_metrics(ref, ours)
    e = edge_offset_mm(ref, ours, axis=0, first=True, band=None, px_per_mm=1)
    assert m["iou"] == 0 and "warning" in m and "warning" in e
    txt = json.dumps(clean({"m": m, "e": e}))
    assert "NaN" not in txt
