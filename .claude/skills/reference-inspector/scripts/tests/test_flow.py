import numpy as np
from flow_score import orient_tensor, orient_gabor, angle_error


def _median_deg(theta, conf):
    d = np.degrees(theta[conf > np.percentile(conf, 50)])
    return np.degrees(0.5 * np.angle(np.exp(2j * np.radians(d)).mean())) % 180


def test_tensor_angle(stripes):
    img = stripes((200, 200), 30, 12); m = np.ones((200, 200))
    th, coh = orient_tensor(img, m)
    assert abs(_median_deg(th[40:160, 40:160], coh[40:160, 40:160]) - 30) < 2


def test_gabor_angle(stripes):
    img = stripes((200, 200), 120, 15); m = np.ones((200, 200))
    th, conf = orient_gabor(img, m, wavelength=15)
    assert abs(_median_deg(th[40:160, 40:160], conf[40:160, 40:160]) - 120) < 3


def test_angle_error_periodic():
    a = np.zeros((20, 20)); b = np.full((20, 20), np.radians(178)); c = np.ones((20, 20))
    assert abs(angle_error(a, c, b, c)["err_deg"] - 2) < 1e-6


def test_same_image_zero_err(stripes):
    img = stripes((120, 120), 60, 12); m = np.ones((120, 120))
    t, c = orient_tensor(img, m)
    assert angle_error(t, c, t, c)["err_deg"] < 1
