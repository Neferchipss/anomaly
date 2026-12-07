import sys, yaml
import numpy as np
from PIL import Image
from sweep import sensitivity, plateau

MAKE = (f'"{sys.executable}" -c "import numpy as n,PIL.Image as I;'
        'y,x=n.mgrid[0:200,0:200];m=((x-100)**2+(y-100)**2<={radius}**2);'
        'a=n.zeros((200,200,4),n.uint8);a[m]=[255,0,0,255];I.fromarray(a,\'RGBA\').save(r\'{dir}/sw_mask.png\')"')


def _cfg(tmp_path, disk):
    ref = np.full((200, 200, 3), 90.0); m = disk((200, 200), (100, 100), 40); ref[m] = 200
    Image.fromarray(ref.astype(np.uint8)).save(tmp_path / "ref.png")
    Image.fromarray((m * 255).astype(np.uint8)).save(tmp_path / "ref_mask.png")
    cfg = {"name": "s", "px_per_mm": 2, "views": {"f": {"ref": "ref.png", "ref_mask": "ref_mask.png", "ours": "sw_mask.png",
           "ours_mask": {"color": [255, 0, 0], "from": "sw_mask.png"}}},
           "metrics": [{"category": "shape", "view": "all", "scorer": "outline", "key": "1-iou", "bad": 0.4}]}
    p = tmp_path / "j.yaml"; p.write_text(yaml.safe_dump(cfg)); return str(p)


def test_sensitive_param(tmp_path, disk):
    c = _cfg(tmp_path, disk)
    cmd = MAKE.replace("{dir}", str(tmp_path))
    r = sensitivity(cmd, c, {"radius": (30, 50)}, {"radius": 40, "dummy": 1})
    assert abs(r["radius"]["shape"]) >= 1 and "radius" not in r["insensitive"]


def test_insensitive_flagged(tmp_path, disk):
    c = _cfg(tmp_path, disk)
    cmd = MAKE.replace("{dir}", str(tmp_path))
    r = sensitivity(cmd, c, {"dummy": (0, 5)}, {"radius": 40, "dummy": 1})
    assert "dummy" in r["insensitive"]


def test_plateau():
    rs = lambda xs: [{"categories": {"shape": x}} for x in xs]
    assert plateau(rs([50, 51, 51, 52]), window=3, min_gain=2)["shape"] is True
    assert plateau(rs([50, 55, 60]), window=3, min_gain=2)["shape"] is False


def test_dead_metric_flagged(tmp_path, disk):
    c = _cfg(tmp_path, disk)
    cfg = yaml.safe_load(open(c))
    cfg["metrics"].append({"category": "shape", "view": "all", "scorer": "edge_offset", "key": "absmean_mm",
                           "bad": 8, "args": {"axis": 1, "first": True, "crop": [0, 20, 0, 200]}})   # band with no part: never moves
    open(c, "w").write(yaml.safe_dump(cfg))
    cmd = MAKE.replace("{dir}", str(tmp_path))
    r = sensitivity(cmd, c, {"radius": (30, 50)}, {"radius": 40})
    assert any("edge_offset" in k for k in r["dead_metrics"]), r["dead_metrics"]
    assert "radius" not in r["insensitive"]
