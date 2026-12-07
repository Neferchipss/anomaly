"""Report sheets: per view  reference | ours | outline overlay | diff or flow error,
header with category scores, target and delta vs the previous round.
make_html builds one self-contained progress page from rounds.jsonl + sheets.

usage: python report.py html ROUNDS.jsonl SHEETS_DIR OUT.html
"""
import base64
import html
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd

from flow_score import error_sheet
from ri_common import luminance

PANEL_H = 300


def view_panels(view):
    """Panels for a judge View: ref, ours, overlay (cyan = ref outline, orange = ours), diff."""
    ref, ours = view.ref, view.ours
    ov = ref.copy()
    for m, c in ((view.ref_mask, (0, 230, 255)), (view.ours_mask, (255, 90, 0))):
        e = m ^ nd.binary_erosion(m, iterations=2)
        ov[e] = c
    if view.flow_map is not None:
        diff = error_sheet(luminance(ours), *view.flow_map)
    else:
        diff = np.full(ref.shape, 40.0)
        diff[view.ref_mask & ~view.ours_mask] = (0, 200, 255)   # reference has it, we don't
        diff[view.ours_mask & ~view.ref_mask] = (255, 90, 0)    # we have extra
        diff[view.ref_mask & view.ours_mask] = (90, 90, 90)
    return {"ref": ref, "ours": ours, "overlay": ov, "diff": diff}


def _fit(a, h):
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    w = max(1, int(round(im.width * h / im.height)))
    return im.resize((w, h))


def make_sheet(views_imgs, result, path, prev=None):
    rows = []
    for name, p in views_imgs.items():
        tiles = [_fit(p[k], PANEL_H) for k in ("ref", "ours", "overlay", "diff") if k in p]
        w = sum(t.width for t in tiles) + 4 * (len(tiles) - 1)
        row = Image.new("RGB", (w, PANEL_H + 18), (30, 30, 30))
        x = 0
        for t in tiles:
            row.paste(t, (x, 18)); x += t.width + 4
        ImageDraw.Draw(row).text((4, 3), f"{name}: reference | ours | outlines (cyan ref, orange ours) | "
                                          f"diff (blue missing, orange extra) or flow error (green ok, red off)",
                                 fill=(220, 220, 220))
        rows.append(row)
    W = max([r.width for r in rows] + [900])
    head = 46
    sheet = Image.new("RGB", (W, head + sum(r.height + 6 for r in rows)), (20, 20, 20))
    d = ImageDraw.Draw(sheet)
    cats = result.get("categories", {})
    tgt = result.get("target", 85)
    line = "   ".join(f"{k} {v}" + (f" ({v - prev['categories'][k]:+d})" if prev and k in prev.get("categories", {}) else "")
                       for k, v in cats.items())
    d.text((6, 4), f"{result.get('name') or ''}  round {result.get('round')}   target {tgt:g} each", fill=(255, 255, 140))
    d.text((6, 24), line + (f"   below target: {', '.join(result.get('below_target', []))}" if result.get("below_target") else "   all at target"),
           fill=(255, 255, 255))
    y = head
    for r in rows:
        sheet.paste(r, (0, y)); y += r.height + 6
    sheet.save(path)


def make_html(rounds_path, sheets_dir, path):
    rounds = [json.loads(l) for l in open(rounds_path) if l.strip()]
    cats = sorted({c for r in rounds for c in r.get("categories", {})})
    trs = "".join("<tr><td>" + html.escape(str(r["round"])) + "</td>" +
                  "".join(f"<td>{r['categories'].get(c, '')}</td>" for c in cats) + "</tr>" for r in rounds)
    imgs = ""
    for r in reversed(rounds):
        p = os.path.join(sheets_dir, f"{r['round']}_judge.png")
        if os.path.exists(p):
            b = base64.b64encode(open(p, "rb").read()).decode()
            imgs += f"<h2>{html.escape(str(r['round']))}</h2><img src='data:image/png;base64,{b}'>"
    doc = (f"<!doctype html><meta charset='utf-8'><title>judge rounds</title>"
           f"<style>body{{font:14px system-ui;background:#151515;color:#eee;margin:24px}}"
           f"table{{border-collapse:collapse}}td,th{{border:1px solid #444;padding:4px 10px;text-align:right}}"
           f"img{{max-width:100%;margin-bottom:24px}}</style>"
           f"<h1>Judge rounds</h1><table><tr><th>round</th>{''.join(f'<th>{c}</th>' for c in cats)}</tr>{trs}</table>{imgs}")
    with open(path, "w", encoding="utf-8") as f:
        f.write(doc)


if __name__ == "__main__":
    if len(sys.argv) == 5 and sys.argv[1] == "html":
        make_html(sys.argv[2], sys.argv[3], sys.argv[4]); print(sys.argv[4])
    else:
        print(__doc__); sys.exit(0 if "--help" in sys.argv or "-h" in sys.argv else 2)
