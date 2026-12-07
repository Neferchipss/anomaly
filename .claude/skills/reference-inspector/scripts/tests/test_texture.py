import numpy as np
from texture_score import band_spectrum, percentiles, texture_metrics


def test_contrast_orders():
    rng = np.random.default_rng(0)
    n = rng.normal(0, 1, (200, 200)); m = np.ones((200, 200), bool)
    hi = band_spectrum(128 + 40 * n, m)["contrast"]; lo = band_spectrum(128 + 5 * n, m)["contrast"]
    assert hi > lo * 3


def test_percentiles_known():
    img = np.tile(np.linspace(0, 255, 256), (100, 1)); m = np.ones_like(img, bool)
    p = percentiles(img, m, erode=0)
    assert abs(p["p5"] - 0.05 * 255) < 1.5 and abs(p["p90"] - 0.9 * 255) < 1.5


def test_identical_inputs():
    rng = np.random.default_rng(1)
    img = 128 + 30 * rng.normal(0, 1, (300, 300)); m = np.zeros((300, 300), bool); m[50:250, 50:250] = True
    t = texture_metrics(img, m, img, m)
    for k in ("lock_contrast", "fine_detail", "dark_gaps_p5", "close_contrast", "close_gaps_p5", "highlight_p90"):
        assert t[k][0] == t[k][1]
    assert t["texture_dist"] == 0
