import numpy as np
from look_score import value_stats, region_delta_e, global_look


def _img():
    a = np.zeros((120, 120, 3)); a[:60] = [200, 60, 40]; a[60:, :60] = [40, 90, 200]; a[60:, 60:] = [230, 230, 220]
    return a


def test_same_image_zero():
    a = _img(); m = np.ones(a.shape[:2], bool)
    r = region_delta_e(a, a, {"all": m}); g = global_look(a, m, a, m)
    assert r["all"]["dE_mean"] < 1e-6 and g["value_hist_dist"] < 1e-9


def test_brightness_shift():
    a = np.full((50, 50, 3), 100.0); b = a + 20
    r = region_delta_e(a, b, {"all": np.ones((50, 50), bool)})
    assert r["all"]["dL"] > 5     # lighter in L*
    assert "status" not in r or r.get("status") == "unproven"


def test_palette_shapes_differ():
    a = _img(); b = np.rot90(a).copy(); m = np.ones(a.shape[:2], bool)
    g = global_look(a, m, b, m)
    assert g["palette_dE"] < 2 and g["value_hist_dist"] < 0.05 and g["status"] == "unproven"


def test_value_stats_range():
    v = value_stats(np.tile(np.linspace(0, 255, 256), (10, 1)), np.ones((10, 256), bool))
    assert len(v["hist"]) == 16 and v["range"] > 200
