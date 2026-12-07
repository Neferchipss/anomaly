import numpy as np
from ri_common import Similarity, warp_to
from register import solve_landmarks, solve_edges, blend_overlay


def _scene(shape=(400, 400)):
    yy, xx = np.mgrid[0:shape[0], 0:shape[1]].astype(float)
    img = np.full(shape, 60.0)
    for cx, cy, r in ((150, 160, 30), (250, 160, 30), (200, 250, 18)):
        img[(xx - cx) ** 2 + (yy - cy) ** 2 < r * r] = 220
    img[300:310, 140:260] = 220
    img[100:105, 120:280] = 180
    return img


def test_landmarks_recover():
    rng = np.random.default_rng(1)
    src = rng.uniform(0, 500, (6, 2))
    true = Similarity(1.3, 12, 40, -20)
    sim, rms = solve_landmarks(src, true.apply(src))
    d, t = sim.to_dict(), true.to_dict()
    assert all(abs(d[k] - t[k]) < 1e-6 for k in d) and rms < 1e-6


def test_landmarks_bad_fit_reports_rms():
    rng = np.random.default_rng(2)
    src = rng.uniform(0, 500, (6, 2))
    dst = Similarity(1.0, 5, 3, 3).apply(src)
    dst[0] += 30
    _, rms = solve_landmarks(src, dst)
    assert rms > 5


def test_edges_recover_shift_scale():
    ref = _scene()
    true = Similarity(1.1, 0, 15, -8)          # ours -> ref
    ours = warp_to(ref, true.inverse(), ref.shape)
    sim, peak = solve_edges(ref, ours)
    assert abs(sim.scale - 1.1) < 0.02
    p = sim.apply([[200, 200]])[0]; q = true.apply([[200, 200]])[0]
    assert np.hypot(*(p - q)) < 1.5 and peak > 0.5


def test_different_sizes():
    ref = _scene((400, 400))
    ours = _scene((300, 360))
    sim, _ = solve_landmarks([[0, 0], [100, 0], [0, 100]], [[0, 0], [100, 0], [0, 100]])
    w = warp_to(ours, sim, ref.shape)
    b, o = blend_overlay(np.stack([ref] * 3, -1), np.stack([w] * 3, -1))
    assert w.shape == ref.shape and b.shape == (400, 400, 3) and o.shape == (400, 400, 3)


def test_edges_recover_across_sizes():
    from scipy import ndimage as nd
    ref = _scene((400, 400))
    ours = nd.zoom(ref, 2.0, order=1)                     # render at 2x the reference resolution
    sim, peak = solve_edges(ref, ours)
    assert abs(sim.scale - 0.5) < 0.02
    p = sim.apply([[400, 400]])[0]
    assert np.hypot(*(p - [200, 200])) < 2


def test_edges_bad_fit_warns():
    from register import edge_fit_warnings
    rng = np.random.default_rng(5)
    ref = _scene(); junk = rng.uniform(0, 255, (400, 400))
    sim, peak = solve_edges(ref, junk)
    assert edge_fit_warnings(sim, peak, ref.shape, junk.shape)
