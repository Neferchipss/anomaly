"""Run a judge config: register, score every metric, keep categories separate,
write <round>_scores.json + <round>_judge.png and append rounds.jsonl.

usage: python judge.py CONFIG.yaml --round NAME [--no-log]

Config (paths relative to the config file; "{round}" is replaced by the round name):
  name: str
  px_per_mm: float            # reference-frame pixels per mm
  target: 85
  out_dir: judge_out          # optional
  views:
    <view>:
      ref: path               # reference image (already in the judge frame, or registered by reg)
      ref_mask: path          # reference part mask
      ours: path              # our beauty render
      ours_mask: path | {color: [r,g,b], from: path, tol: 60} | {channel: 0, min: 128, from: path} | {alpha: path}
      ours_base: {alpha: path}        # optional base surface (holes counted only on it)
      reg: path               # optional register.py output (ours -> ref)
      ref_flow: {theta: .npy, conf: .npy}   # optional precomputed reference direction field
      landmarks: path         # optional {"ref": {name: [x,y]}, "ours": {...}} for proportions
  metrics:
    - category: shape | hairline | flow | texture | look | <any>
      view: <view> | all
      scorer: outline | edge_offset | proportions | flow | texture | look
      key: result key; dotted for nesting ("dist_mm.a-b.err"); "1-iou" = 1 - iou
      bad: error at which the metric scores 0   (score = 100 * (1 - |err| / bad))
      mode: ratio | diff      # for [ref, ours] pairs: |1 - ours/ref|  or  |ours - ref|
      args: {...}             # scorer args; crop: [r0, r1, c0, c1] crops masks first
      tag: str                # optional label copied to the output metric
"""
import argparse
import json
import os

import numpy as np
import yaml

from ri_common import Similarity, warp_to, warp_mask, load_rgb, luminance, falloff, clean, fail
from masks import color_mask, channel_mask, alpha_mask, load_mask, load_rgba
import shape_score
import flow_score
import texture_score
import look_score
import report
import log as roundlog


def _p(base, path, rnd):
    return os.path.join(base, str(path).replace("{round}", rnd))


def _mask_spec(spec, base, rnd):
    if isinstance(spec, dict):
        src = load_rgba(_p(base, spec.get("from") or spec.get("alpha"), rnd))
        if "color" in spec:
            return color_mask(src, spec["color"], spec.get("tol", 60))
        if "channel" in spec:
            return channel_mask(src, spec["channel"], spec.get("min", 128))
        return alpha_mask(src)
    return load_mask(_p(base, spec, rnd))


class View:
    def __init__(self, name, v, base, rnd):
        self.name = name
        self.ref = load_rgb(_p(base, v["ref"], rnd))
        shape = self.ref.shape[:2]
        self.ref_mask = load_mask(_p(base, v["ref_mask"], rnd)) if v.get("ref_mask") else np.ones(shape, bool)
        ours = load_rgb(_p(base, v["ours"], rnd))
        om = _mask_spec(v["ours_mask"], base, rnd) if v.get("ours_mask") else np.ones(ours.shape[:2], bool)
        ob = _mask_spec(v["ours_base"], base, rnd) if v.get("ours_base") else None
        if v.get("reg"):
            regd = json.load(open(_p(base, v["reg"], rnd)))
            self.reg_warnings = regd.get("warnings", [])
            sim = Similarity.from_dict(regd["sim"])
            ours = warp_to(ours, sim, shape, cval=118)
            om = warp_mask(om, sim, shape)
            ob = warp_mask(ob, sim, shape) if ob is not None else None
        elif ours.shape[:2] != shape:
            raise ValueError(f"view {name}: render {ours.shape[:2]} != reference {shape}; add reg")
        self.ours, self.ours_mask, self.ours_base = ours, om, ob
        self.reg_warnings = getattr(self, "reg_warnings", [])
        self.ref_flow = None
        if v.get("ref_flow"):
            self.ref_flow = (np.load(_p(base, v["ref_flow"]["theta"], rnd)),
                             np.load(_p(base, v["ref_flow"]["conf"], rnd)))
        self.landmarks = json.load(open(_p(base, v["landmarks"], rnd))) if v.get("landmarks") else None
        self.flow_map = None


def _crop(a, crop):
    if a is None or not crop:
        return a
    r0, r1, c0, c1 = [int(x) for x in crop]
    return a[r0:r1, c0:c1]


def _run_scorer(view, scorer, args, ppm):
    args = dict(args or {})
    crop = args.pop("crop", None)
    rm, om = _crop(view.ref_mask, crop), _crop(view.ours_mask, crop)
    if scorer == "outline":
        return shape_score.outline_metrics(rm, om, _crop(view.ours_base, crop))
    if scorer == "edge_offset":
        return shape_score.edge_offset_mm(rm, om, int(args.get("axis", 1)), bool(args.get("first", True)),
                                          None, args.get("px_per_mm", ppm))
    if scorer == "proportions":
        L = view.landmarks or {}
        return shape_score.proportions(L.get("ref", {}), L.get("ours", {}), [tuple(p) for p in args.get("pairs", [])],
                                       [(tuple(a), tuple(b)) for a, b in args.get("ratios", [])], ppm)
    if scorer == "flow":
        lo = luminance(view.ours)
        g = {k: args[k] for k in ("wavelength", "sigma_u", "sigma_v", "k", "smooth") if k in args}
        if args.get("method", "gabor") == "tensor":
            to, co = flow_score.orient_tensor(lo, view.ours_mask)
        else:
            to, co = flow_score.orient_gabor(lo, view.ours_mask, **g)
        if view.ref_flow is not None:
            tr, cr = view.ref_flow
        elif args.get("method", "gabor") == "tensor":
            tr, cr = flow_score.orient_tensor(luminance(view.ref), view.ref_mask)
        else:
            tr, cr = flow_score.orient_gabor(luminance(view.ref), view.ref_mask, **g)
        region = view.ref_mask & view.ours_mask
        if crop:
            r0, r1, c0, c1 = [int(x) for x in crop]
            box = np.zeros_like(region); box[r0:r1, c0:c1] = True
            region = region & box
        e = flow_score.angle_error(tr, cr * view.ref_mask, to, co, region)
        if view.flow_map is None:
            view.flow_map = (e["map"], e["weight"])
        return {k: v for k, v in e.items() if k not in ("map", "weight")}
    if scorer == "texture":
        return texture_score.texture_metrics(_crop(luminance(view.ref), crop), rm,
                                             _crop(luminance(view.ours), crop), om, args.get("game_scale", 1 / 3.0))
    if scorer == "look":
        if args.get("mode", "global") == "region":
            return look_score.region_delta_e(view.ref, view.ours, {"part": view.ref_mask & view.ours_mask})["part"]
        return look_score.global_look(view.ref, view.ref_mask, view.ours, view.ours_mask)
    raise ValueError(f"unknown scorer {scorer}")


def _get(res, key):
    inv = key.startswith("1-")
    k = key[2:] if inv else key
    v = res
    for part in k.split("."):
        v = v[part]
    return 1 - v if inv else v


def _err(value, mode):
    if isinstance(value, (list, tuple)):
        r, o = float(value[0]), float(value[1])
        return abs(1 - o / r) if mode == "ratio" and r != 0 else abs(o - r)
    return abs(float(value))


def run_judge(config_path, round_name, log=True):
    cfg = yaml.safe_load(open(config_path))
    base = os.path.dirname(os.path.abspath(config_path))
    out_dir = os.path.join(base, cfg.get("out_dir", "judge_out"))
    os.makedirs(out_dir, exist_ok=True)
    ppm = float(cfg["px_per_mm"])
    target = float(cfg.get("target", 85))
    views = {n: View(n, v, base, round_name) for n, v in cfg["views"].items()}
    cache, metrics, cats, raw = {}, [], {}, {n: {} for n in views}
    for m in cfg["metrics"]:
        names = list(views) if m.get("view", "all") == "all" else [m["view"]]
        for vn in names:
            ck = (vn, m["scorer"], json.dumps(m.get("args", {}), sort_keys=True))
            if ck not in cache:
                cache[ck] = _run_scorer(views[vn], m["scorer"], m.get("args"), ppm)
                tag = m["scorer"] + (f"[{m['args']['name']}]" if m.get("args", {}).get("name") else "")
                n = 2
                while tag in raw[vn]:
                    tag = f"{m['scorer']}#{n}"; n += 1
                raw[vn][tag] = cache[ck]
            val = _get(cache[ck], m["key"])
            warned = isinstance(cache[ck], dict) and "warning" in cache[ck]
            sc = 0.0 if warned else falloff(_err(val, m.get("mode", "ratio")), m["bad"])   # missing part never scores
            metrics.append({"category": m["category"], "view": vn, "scorer": m["scorer"], "key": m["key"],
                            "value": val, "bad": m["bad"], "score": round(sc, 1),
                            **({"tag": m["tag"]} if "tag" in m else {}),
                            **({"warning": cache[ck]["warning"]} if isinstance(cache[ck], dict) and "warning" in cache[ck] else {})})
            cats.setdefault(m["category"], []).append(sc)
    categories = {k: int(round(float(np.mean(v)))) for k, v in cats.items()}
    res = {"round": round_name, "name": cfg.get("name"), "target": target, "categories": categories,
           "overall": int(round(float(np.mean(list(categories.values()))))) if categories else 0,
           "below_target": [k for k, v in categories.items() if v < target],
           "metrics": metrics, "views": raw,
           "warnings": [f"{n}: registration: {w}" for n, v in views.items() for w in v.reg_warnings]}
    rounds_path = os.path.join(out_dir, "rounds.jsonl")
    prev = roundlog.last(rounds_path, exclude=round_name) if log else None
    if prev:
        res["prev_round"] = prev["round"]
        res["delta"] = {k: v - prev["categories"].get(k, v) for k, v in categories.items()}
    sheet = os.path.join(out_dir, f"{round_name}_judge.png")
    report.make_sheet({n: report.view_panels(v) for n, v in views.items()}, res, sheet, prev)
    res["sheet"] = sheet
    res = clean(res)
    with open(os.path.join(out_dir, f"{round_name}_scores.json"), "w") as f:
        json.dump(res, f, indent=1)
    if log:
        roundlog.append(rounds_path, res)
    return res


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("config")
    ap.add_argument("--round", required=True)
    ap.add_argument("--no-log", action="store_true")
    a = ap.parse_args()
    try:
        r = run_judge(a.config, a.round, log=not a.no_log)
    except (OSError, ValueError, KeyError) as e:
        fail(f"{type(e).__name__}: {e}")
    print(json.dumps({k: r[k] for k in ("round", "categories", "overall", "below_target", "sheet")}
                     | ({"delta": r["delta"]} if "delta" in r else {}), indent=1))


if __name__ == "__main__":
    main()
