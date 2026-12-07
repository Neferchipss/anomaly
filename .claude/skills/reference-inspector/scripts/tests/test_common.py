import numpy as np
from ri_common import Similarity, warp_to, load_rgb, falloff


def test_similarity_roundtrip():
    s = Similarity(1.3, 25.0, 40.0, -12.0)
    p = np.array([[0, 0], [10, 5], [-3, 99.5]], float)
    q = s.inverse().apply(s.apply(p))
    assert np.allclose(p, q, atol=1e-9)
    assert Similarity.from_dict(s.to_dict()).to_dict() == s.to_dict()


def test_warp_shift(disk):
    m = disk((200, 200), (80, 90), 20).astype(float)
    w = warp_to(m, Similarity(1, 0, 10, 5), (200, 200))
    yy, xx = np.nonzero(w > 0.5)
    assert abs(xx.mean() - 90) < 0.5 and abs(yy.mean() - 95) < 0.5


def test_load_rgb_alpha(tmp_png):
    a = np.zeros((4, 4, 4), np.uint8); a[..., 0] = 255   # red, alpha 0
    rgb = load_rgb(tmp_png(a, "RGBA"))
    assert np.allclose(rgb[0, 0], [118, 118, 118])


def test_falloff():
    assert falloff(0, 8) == 100 and falloff(4, 8) == 50 and falloff(9, 8) == 0
