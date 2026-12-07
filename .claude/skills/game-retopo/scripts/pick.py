"""Pick the best retopo candidate from several grade.json files (plain python, no Blender).

    python pick.py A_qa/grade.json B_qa/grade.json [...]

Ranking: fewer FAILs, then fewer WARNs, then a quality score: joint loops short, val-6 poles,
deformation vs reference, fidelity mean, irregular %, scaled-Jacobian p5. One line per candidate.
"""
import json, sys

rows = []
for p in sys.argv[1:]:
    d = json.load(open(p)); m = d["metrics"]
    lv = [r["level"] for r in d["rows"]]
    score = (m.get("joint_loops_short", 0) * 10 + m.get("joint_val6", 0) * 3 + m.get("valence6plus", 0) * 0.5
             - min(0, m.get("deform_vs_ref_radius_min", 0)) * 50 + m.get("fid_mean_pct", 0) * 20
             + m.get("irregular_pct", 0) * 0.3 + (1 - m.get("sj_p5", 1)) * 5
             # UV candidates: stretch, flips, density spread, fill (same mesh, different layouts)
             + max(0, m.get("uv_stretch_L2", 1) - 1) * 20 + m.get("uv_flipped", 0) * 0.05
             + m.get("texel_spread_oct", 0) * 5 + max(0, 75 - m.get("uv_fill_pct", 75)) * 0.1)
    rows.append((lv.count("FAIL"), lv.count("WARN"), score, p, m))
rows.sort()
for i, (f, w, s, p, m) in enumerate(rows):
    print(f"{'WIN ' if i == 0 else '    '}{f} fail / {w} warn / score {s:.2f}  {p}  "
          f"(uv L2 {m.get('uv_stretch_L2', 0):.3f} fill {m.get('uv_fill_pct', 0):.0f}% flips {m.get('uv_flipped', 0)}, fid {m.get('fid_mean_pct', 0):.3f}%, irr {m.get('irregular_pct', 0):.1f}%, 6-poles {m.get('valence6plus', 0)}, SJp5 {m.get('sj_p5', 0):.2f})")
