"""Round log (rounds.jsonl): one line per judged round; print the trend.

usage: python log.py ROUNDS.jsonl
"""
import json
import os
import sys


def append(rounds_path, result):
    keep = {k: result[k] for k in ("round", "categories", "overall", "below_target") if k in result}
    with open(rounds_path, "a") as f:
        f.write(json.dumps(keep) + "\n")


def load(rounds_path):
    if not os.path.exists(rounds_path):
        return []
    return [json.loads(l) for l in open(rounds_path) if l.strip()]


def last(rounds_path, exclude=None):
    rs = [r for r in load(rounds_path) if r.get("round") != exclude]
    return rs[-1] if rs else None


def trend(rounds_path):
    rs = load(rounds_path)
    if not rs:
        return "(no rounds)"
    cats = sorted({c for r in rs for c in r["categories"]})
    w = max(8, max(len(str(r["round"])) for r in rs) + 1)
    out = ["round".ljust(w) + "".join(c[:9].rjust(10) for c in cats)]
    for r in rs:
        out.append(str(r["round"]).ljust(w) + "".join(str(r["categories"].get(c, "")).rjust(10) for c in cats))
    return "\n".join(out)


if __name__ == "__main__":
    if len(sys.argv) != 2 or sys.argv[1] in ("-h", "--help"):
        print(__doc__); sys.exit(0 if len(sys.argv) == 2 else 2)
    print(trend(sys.argv[1]))
