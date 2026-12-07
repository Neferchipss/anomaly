"""Does each build setting move its score?  Small greedy search.  Plateau check.

Run `sens` BEFORE optimising: a setting that moves nothing is either dead or the
judge can't see it (both are findings).  When settings plateau, stop tuning and name
the structural change (constable: 10-setting greedy search found nothing; nape
density + lock structure + light did).

apply_cmd is a shell command with {param} placeholders for every parameter; it must
apply the values to the build and write the render(s) the judge config reads.
Judging uses round names sweep_<n>, not logged into rounds.jsonl.

usage:
  python sweep.py sens   CONFIG "APPLY_CMD" --base '{"a":1,"b":2}' --range a 0 2 --range b 1 3
  python sweep.py greedy CONFIG "APPLY_CMD" --base '{...}' --range a 0 2 [--steps 2 --max-evals 15]
  python sweep.py plateau ROUNDS.jsonl [--window 3 --min-gain 2]
"""
import argparse
import json
import subprocess

import numpy as np

from judge import run_judge
import log as roundlog

_n = [0]


def _eval(apply_cmd, cfg, values):
    cmd = apply_cmd
    for k, v in values.items():
        cmd = cmd.replace("{" + k + "}", str(v))
    p = subprocess.run(cmd, shell=True, capture_output=True, text=True)
    if p.returncode != 0:
        raise RuntimeError(f"apply_cmd failed ({p.returncode}): {p.stderr.strip()[-300:]}")
    _n[0] += 1
    return run_judge(cfg, f"sweep_{_n[0]}", log=False)


def _mkey(m):
    return "/".join(str(x) for x in (m["view"], m["category"], m["scorer"], m["key"], m.get("tag", "")))


def sensitivity(apply_cmd, judge_cfg, params, base):
    """For each param: category delta between its lo and hi value (others at base).
    'insensitive' lists params that moved no category by >= 1 point."""
    out, insens, moved = {}, [], set()
    allm = set()
    for name, (lo, hi) in params.items():
        a = _eval(apply_cmd, judge_cfg, {**base, name: lo})
        b = _eval(apply_cmd, judge_cfg, {**base, name: hi})
        out[name] = {c: b["categories"][c] - a["categories"][c] for c in a["categories"]}
        sa = {_mkey(m): m["score"] for m in a["metrics"]}
        sb = {_mkey(m): m["score"] for m in b["metrics"]}
        allm |= set(sa)
        mm = {k: round(sb[k] - sa[k], 2) for k in sa if k in sb}
        out[name + ".metrics"] = mm
        hit = {k for k, d in mm.items() if abs(d) >= 0.5}
        moved |= hit
        if not hit:
            insens.append(name)
    _eval(apply_cmd, judge_cfg, base)          # leave the build at base
    out["insensitive"] = insens                 # settings that moved no metric
    out["dead_metrics"] = sorted(allm - moved)  # metrics no setting moved: dead or blind
    return out


def greedy(apply_cmd, judge_cfg, params, base, steps=2, max_evals=15):
    """Coordinate search on the mean category score; returns best values + history."""
    def total(c):
        return float(np.mean(list(c.values())))
    best = dict(base)
    bc = _eval(apply_cmd, judge_cfg, best)["categories"]
    hist, evals = [{"values": dict(best), "categories": bc}], 1
    improved = True
    while improved and evals < max_evals:
        improved = False
        for name, (lo, hi) in params.items():
            for v in np.linspace(lo, hi, 2 * steps + 1):
                if evals >= max_evals:
                    break
                v = float(v)
                if v == best[name]:
                    continue
                cand = {**best, name: v}
                c = _eval(apply_cmd, judge_cfg, cand)["categories"]; evals += 1
                hist.append({"values": cand, "categories": c})
                if total(c) > total(bc) + 0.5:
                    best, bc, improved = cand, c, True
    _eval(apply_cmd, judge_cfg, best)
    return {"best": best, "best_categories": bc, "start_categories": hist[0]["categories"],
            "evals": evals, "history": hist}


def plateau(rounds, window=3, min_gain=2):
    """Per category: True when the last `window` rounds gained < min_gain points."""
    cats = sorted({c for r in rounds for c in r["categories"]})
    out = {}
    for c in cats:
        v = [r["categories"][c] for r in rounds if c in r["categories"]]
        out[c] = bool(len(v) >= window and max(v[-window:]) - v[-window] < min_gain)
    return out


def _ranges(rs):
    return {n: (float(lo), float(hi)) for n, lo, hi in rs}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("mode", choices=["sens", "greedy", "plateau"])
    ap.add_argument("target", help="judge config (sens/greedy) or rounds.jsonl (plateau)")
    ap.add_argument("apply_cmd", nargs="?")
    ap.add_argument("--base", default="{}")
    ap.add_argument("--range", nargs=3, action="append", metavar=("NAME", "LO", "HI"), default=[])
    ap.add_argument("--steps", type=int, default=2)
    ap.add_argument("--max-evals", type=int, default=15)
    ap.add_argument("--window", type=int, default=3)
    ap.add_argument("--min-gain", type=float, default=2)
    a = ap.parse_args()
    if a.mode == "plateau":
        print(json.dumps(plateau(roundlog.load(a.target), a.window, a.min_gain), indent=1)); return
    if not a.apply_cmd:
        ap.error("apply_cmd required")
    base = json.loads(a.base)
    f = sensitivity if a.mode == "sens" else greedy
    kw = {} if a.mode == "sens" else {"steps": a.steps, "max_evals": a.max_evals}
    print(json.dumps(f(a.apply_cmd, a.target, _ranges(a.range), base, **kw), indent=1, default=float))


if __name__ == "__main__":
    main()
