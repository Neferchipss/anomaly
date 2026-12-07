# What grade.py measures

| Metric | Meaning | Source of the rule |
|---|---|---|
| ngons, tris, quad_ratio | face types | michael-vl (>98% quads deforming) |
| valence6plus, irregular_pct | 6+ poles; % interior verts not valence 4 | QuadWild300 good remeshers ~1.5% |
| non_manifold_edges, flipped_edges, degenerate_faces, loose_verts/parts | hygiene | Blender 3D Print Toolbox |
| sj_p5, sj_inverted_pct | scaled Jacobian per quad corner (-1..1); <-0.1 = folded/dart | Sandia Cubit (0.5-1 acceptable) |
| edge_length_cv | edge length spread (cloth wants even) | proposal |
| fid_mean/p99/max_pct | two-sided surface distance to --source, % of bbox diagonal | Hausdorff, both directions |
| archetype_mismatch | edge-set + vertex-count difference vs --archetype | Epic From Template |
| max_influences, weights_not_normalised, unweighted_verts | skin sanity on deform bones | Epic limits |
| joint_loops_short | joints with fewer closed loops than min_loops in the band | michael-vl, Novedge |
| joint_poles, joint_val6 | poles / 6-poles in shoulder-elbow-knee bands | michael-vl |
| deform_radius_p10_min | limb cross-section radius kept at extreme bend (p10 of band verts) | proposal |
| deform_folded | posed faces facing against their neighbours | proposal |
| deform_vs_ref_* | same, minus the --reference posed identically (removes plain-LBS artefacts) | proposal |
| uv_flipped, uv_overlap_px512, uv_padding_violations, uv_islands, uv_fill_pct | UV layout | proposal / prior knowledge |
| texel_spread_oct, texel_px_per_cm | area-weighted std of log2 texel density | FastAtlas |

## How joints are found
Profile `joints` maps a joint to a bone-name regex (MetaHuman/UE, Rigify, Mixamo names). Joint =
head of that bone; axis = mean of parent and child directions (child direction = head of the main
non-twist child). Limb region = vertices whose weights on the parent, the joint bone's subtree and
the parent's twist/corrective children sum >= 0.5. Radius = 60th percentile radial distance near the
joint. Loops = closed edge loops through valence-4 verts, >=75% in the region, centroid inside the
band (band x radius), plane within ~45 deg of the axis, mean radius 0.4-2.2x. `joints_skipped` and
each joint's `rejected` counts say why a joint found nothing.

## Deformation test
Each joint with `bend` is rotated by that angle around bone-local X and Z (both: rigs disagree on
which is the hinge), the evaluated mesh is measured, then reset. With --reference (the rigged
source, same skeleton), the reference is posed identically and only the difference fails.
Plain LBS: MetaHuman bodies rely on corrective bones/RBF that Blender doesn't evaluate, so their
absolute numbers look bad (radius 0.58, 65 folds) - that is why only vs-reference metrics fail.

## Calibration (2026-11-22, this project)
| Mesh | Verdict | Key numbers |
|---|---|---|
| Unbled MetaHuman body (known good) | WARN, 0 fail | quads 1.000, irregular 1.2%, SJ inverted 0.18%, all joints >= min loops, joint poles 6 |
| QR 9k on it, no guides (raw auto-retopo) | FAIL | 17 six-poles, shoulders/hips 0 loops, deform vs ref -0.24 |
| QR 7k guided | FAIL (better) | elbows/knees 15-17 loops 0 poles; shoulders/hips still fail |
| Wrap onto turban body + project | FAIL on fid_max / SJ | fidelity mean 0.088%, archetype topology kept |
| Yak QR 10.5k vs H22 11.6k | QR 1 fail, H22 4 fail | see tools.md |
Thresholds are starting proposals; move them only with a golden asset to justify it.
