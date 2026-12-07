"""Use the reference's OWN line work: extract lines from a drawing/photo, close
them into faces, and export SVG curves (mm, y-up) that Plasticity import_svg or
Blender can take directly.  Prefer this over hand-typed points or estimates.

usage: python lines.py IMG [--faces] [--snap 1.5] [--px-per-mm K] --svg out.svg [--json out.json]
"""
import argparse
import json

import cv2
import numpy as np
from shapely.geometry import LineString, Polygon, MultiPolygon
from shapely.ops import unary_union

from ri_common import load_gray, emit, fail


def edge_polylines(gray, low=50, high=150, simplify_px=1.0, min_len_px=20):
    """Canny edges -> contour polylines (N,2) in pixel coords, simplified (Douglas-Peucker)."""
    g = np.clip(np.asarray(gray, float), 0, 255).astype(np.uint8)
    e = cv2.Canny(g, low, high)
    cs, _ = cv2.findContours(e, cv2.RETR_LIST, cv2.CHAIN_APPROX_NONE)
    out = []
    for c in cs:
        if cv2.arcLength(c, False) < min_len_px:
            continue
        s = cv2.approxPolyDP(c, simplify_px, False).reshape(-1, 2).astype(float)
        if len(s) >= 2:
            out.append(s)
    return out


def polygonize(polylines, snap_px=1.5):
    """Close line work into faces: lines are thickened by snap_px (merging double edges and
    small gaps); the enclosed regions are the faces. Sorted by area, largest first."""
    geoms = [LineString(p) for p in polylines if len(p) >= 2]
    if not geoms:
        return []
    ink = unary_union([g.buffer(snap_px, cap_style=1, join_style=1) for g in geoms])
    polys = list(ink.geoms) if isinstance(ink, MultiPolygon) else [ink]
    faces = [Polygon(r) for p in polys for r in p.interiors]
    faces = [f.buffer(snap_px, join_style=2) for f in faces if f.area > 4 * snap_px ** 2]  # undo the shrink
    return sorted(faces, key=lambda f: -f.area)


def _coords(g):
    if isinstance(g, Polygon):
        return [np.asarray(g.exterior.coords)], True
    return [np.asarray(g, float)], False


def to_svg(polys_or_lines, path, px_per_mm=None, height_px=None):
    """Write paths. With px_per_mm: units mm and y flipped to y-up (needs height_px)."""
    paths, maxx, maxy = [], 1.0, 1.0
    for g in polys_or_lines:
        for c, closed in [_coords(g)]:
            c = c[0].copy()
            if px_per_mm:
                if height_px is None:
                    raise ValueError("height_px needed for y-up mm output")
                c[:, 1] = height_px - c[:, 1]
                c = c / px_per_mm
            maxx, maxy = max(maxx, c[:, 0].max()), max(maxy, c[:, 1].max())
            d = "M " + " L ".join(f"{x:.3f} {y:.3f}" for x, y in c) + (" Z" if closed else "")
            paths.append(f'<path d="{d}" fill="none" stroke="black" stroke-width="0.2"/>')
    unit = "mm" if px_per_mm else "px"
    if px_per_mm:
        maxy = max(maxy, height_px / px_per_mm)
    svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{maxx:.3f}{unit}" height="{maxy:.3f}{unit}" '
           f'viewBox="0 0 {maxx:.3f} {maxy:.3f}">\n' + "\n".join(paths) + "\n</svg>\n")
    with open(path, "w") as f:
        f.write(svg)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("img")
    ap.add_argument("--faces", action="store_true", help="close lines into faces")
    ap.add_argument("--snap", type=float, default=1.5)
    ap.add_argument("--low", type=float, default=50)
    ap.add_argument("--high", type=float, default=150)
    ap.add_argument("--min-len", type=float, default=20)
    ap.add_argument("--px-per-mm", type=float)
    ap.add_argument("--svg", required=True)
    ap.add_argument("--json")
    a = ap.parse_args()
    try:
        g = load_gray(a.img)
    except OSError as e:
        fail(str(e))
    lines = edge_polylines(g, a.low, a.high, min_len_px=a.min_len)
    geoms = polygonize(lines, a.snap) if a.faces else lines
    to_svg(geoms, a.svg, a.px_per_mm, g.shape[0])
    res = {"lines": len(lines), "svg": a.svg}
    if a.faces:
        res["faces"] = [{"id": i, "area_px": f.area, "centroid": list(f.centroid.coords[0]),
                         "bbox": list(f.bounds)} for i, f in enumerate(geoms)]
    emit(res, a.json)


if __name__ == "__main__":
    main()
