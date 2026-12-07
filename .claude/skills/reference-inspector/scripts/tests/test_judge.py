import json, os
import numpy as np
import yaml
from PIL import Image
from judge import run_judge
from ri_common import falloff


def _write_case(tmp_path, disk, offset=10, round_name="r1"):
    ref = np.full((200, 200, 3), 90.0); m = disk((200, 200), (100, 100), 40); ref[m] = 200
    ours = np.zeros((200, 200, 4)); om = disk((200, 200), (100 + offset, 100), 40)
    ours[om] = [255, 0, 0, 255]
    Image.fromarray(ref.astype(np.uint8)).save(tmp_path / "ref.png")
    Image.fromarray((m * 255).astype(np.uint8)).save(tmp_path / "ref_mask.png")
    Image.fromarray(ours.astype(np.uint8), "RGBA").save(tmp_path / f"{round_name}_mask.png")
    cfg = {"name": "t", "px_per_mm": 2, "target": 85,
           "views": {"front": {"ref": "ref.png", "ref_mask": "ref_mask.png",
                               "ours": "{round}_mask.png", "ours_mask": {"color": [255, 0, 0], "from": "{round}_mask.png"}}},
           "metrics": [{"category": "shape", "view": "all", "scorer": "outline", "key": "1-iou", "bad": 0.4},
                       {"category": "shape", "view": "front", "scorer": "edge_offset", "key": "mean_mm", "bad": 8,
                        "args": {"axis": 1, "first": False}},
                       {"category": "hairline", "view": "front", "scorer": "edge_offset", "key": "mean_mm", "bad": 8,
                        "args": {"axis": 0, "first": True}}]}
    p = tmp_path / "judge.yaml"; p.write_text(yaml.safe_dump(cfg))
    return str(p)


def test_judge_synthetic(tmp_path, disk):
    r = run_judge(_write_case(tmp_path, disk), "r1")
    iou = r["views"]["front"]["outline"]["iou"]
    edge = r["metrics"][1]["value"]
    assert abs(edge - 5) < 0.6                                  # 10 px right at 2 px/mm
    want = round((falloff(1 - iou, 0.4) + falloff(abs(edge), 8)) / 2)
    assert r["categories"]["shape"] == want and r["categories"]["shape"] < 100


def test_determinism(tmp_path, disk):
    c = _write_case(tmp_path, disk)
    a = run_judge(c, "r1", log=False); b = run_judge(c, "r1", log=False)
    assert json.dumps(a, sort_keys=True) == json.dumps(b, sort_keys=True)


def test_categories_separate(tmp_path, disk):
    r = run_judge(_write_case(tmp_path, disk, offset=30), "r1")
    assert set(r["categories"]) == {"shape", "hairline"}
    assert r["below_target"] == [c for c, v in r["categories"].items() if v < 85]
    assert "shape" in r["below_target"]


def test_sheet_written(tmp_path, disk):
    r = run_judge(_write_case(tmp_path, disk), "r1")
    im = Image.open(r["sheet"]); assert im.size[0] > 0


def test_prev_delta(tmp_path, disk):
    c = _write_case(tmp_path, disk, offset=20, round_name="r1"); run_judge(c, "r1")
    c = _write_case(tmp_path, disk, offset=5, round_name="r2"); r = run_judge(c, "r2")
    assert r["delta"]["shape"] > 0 and r["prev_round"] == "r1"


def test_empty_ours_scores_zero(tmp_path, disk):
    c = _write_case(tmp_path, disk)
    Image.fromarray(np.zeros((200, 200, 4), np.uint8), "RGBA").save(tmp_path / "r1_mask.png")
    r = run_judge(c, "r1", log=False)
    assert all(m["score"] == 0 for m in r["metrics"]), [(m["key"], m["score"]) for m in r["metrics"]]
    assert all(v == 0 for v in r["categories"].values())
