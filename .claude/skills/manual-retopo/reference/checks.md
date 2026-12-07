# Checks, metrics and failure modes

Contents: 1 Pre-flight · 2 Stage-done · 3 Metrics · 4 Failure modes · 5 Calibration log.

## 1. Pre-flight (before any quad is laid)

1. Proportion and silhouette match the reference in side, front and top.
2. Network approved by the user; every line tiered (design-eye.md).
3. Every pole site chosen with a one-line reason ("arch flow meets sill flow").
4. Edge counts solved: every patch sum even, chords consistent, mirror pairs equal.
5. Budget split per part (body, wheels, glass, interior) and per LOD.

## 2. Stage-done (spec the stage, measure, look, then present)

1. **Source comparison:** source and retopo rendered from identical cameras, side by side. Any flaw the source doesn't have is ours.
2. **Silhouette:** flat black at game distance over the reference; deviation measured.
3. **Matcap / zebra rotation:** glossy "check" or stripe matcap through 360°; Studio light with World Space Lighting swept. Horizon and shoulder highlights are one smooth band; the highlight crosses gaps and body lines undisturbed (On Mars 3D). Grey Workbench shading is often more honest than fancy reflections (AI Art Pipeline).
4. **Ortho pass:** every region in side/top/front ortho, not just perspective.
5. **Solo-loop test:** each Tier 1-2 loop is a smooth curve in every view.
6. **Wireframe-only read:** identity lines nameable.
7. **Metrics** (section 3) within thresholds.
8. **Hygiene:** Face Orientation all blue; 0 non-manifold, loose, zero-area, doubles; 0 n-gons in export; sharp edges ⊆ UV seams; tri count within budget.
9. **Deforming assets:** pose-test set in UE with linear skinning (characters.md).
10. **Bake assets:** test bake under a rotating HDRI (game-retopo bake.py).

## 3. Metrics (all thresholds are proposals until calibrated)

| Metric | Computation | Flag |
|---|---|---|
| Scaled Jacobian | min over corners of (e_prev × e_next)·n / (\|e_prev\|\|e_next\|) | ≤ 0 inverted = fail; < 0.5 on paint = review |
| Corner-angle deviation | max \|θ − 90°\| per quad; mean and p95 | p95 > 35° on body panels |
| Edge ratio | longest / shortest edge per quad | > 3 on curved panels; > 5 on flat panels (lengthwise strips on flat sides are normal in game cars, visual-atlas.md); > 10-20 anywhere smooth-shaded |
| Adjacent spacing | ratio of neighbouring parallel edge lengths | > 1.5-2× inside a patch |
| Valence | interior verts ≠ 4, with positions | any on a Tier 1-2 loop or highlight ridge; any ≥ 6 |
| Fidelity | BVHTree distance retopo → source: max (one-sided Hausdorff) and RMS; after SubD if it ships as SubD | relative to bbox diagonal; also feeds bake cage distance |
| Flow alignment | angle between edge and nearer principal direction, weighted by \|k1 − k2\| | high weighted mean on curved regions |
| Normal deviation | split normal vs face normal on large faces | > 2-5° on large flats predicts gradients |
| Cylinder roundness | radial deviation of ring verts from best-fit circle | visible wobble |
| Seam/sharp | sharp edges − UV seams | must be empty |
| Texel density | sqrt(UV area × res² / 3D area); spread per material | underbody ~0.5× body (BeamNG) |

game-retopo's `hardsurface` profile is too loose for this work (it passed a car body with roof
spikes). Grade hand retopo with these metrics plus the visual checks; a `manual` profile in
game-retopo is the place to encode calibrated values.

## 4. Failure modes

| Symptom | Likely cause | Fix |
|---|---|---|
| Spikes, melted grille/badges, torn glass edge after auto-remesh | Small features traced at body density; remesher guessing the layout | Remove Tier 3 from topology; build from an approved network |
| Wavy/wobbly reflection on a panel | Uneven spacing, stray pole, bumpy loop | Even spacing; move the pole to an allowed site; solo and straighten; Space then Relax |
| Highlight breaks at a hole or extrusion | Edges run into the hole's corner | Supporting face loop around it |
| Pinch at a crease | Crease weights instead of support | Support pair; no crease weights on bodywork |
| Dark spot at a 5+ pole | Normal averaging across differing angles | Support ring or move the pole |
| Gradient smear on a large flat | Fan triangles; normal averaged with a 90° neighbour | Chamfer + Weighted Normal (Face Area, Keep Sharp) / Harden Normals; or sharp + UV split |
| Harsh shading beside a panel gap | Gap split broke smooth normals | Data Transfer normals from the un-gapped shell, vertex-group limited |
| Reflection artifacts on paint | Normal map on large panels | Normal maps only for small details |
| Inner panel pokes through | Inner/outer topology mismatch | Match topology |
| Grid Fill fails or twists | Odd total, unequal opposite sides, wrong start vertex | Fix counts (parity); start/end on corners; fill a separated duplicate |
| Smoothing pulls verts off the surface | Smooth acts before Shrinkwrap | Apply + re-add Shrinkwrap, or script snap → relax → re-project |
| Verts snap to the far side of a panel or shut lip | Nearest-point snapping across thin geometry | Backface culling; Snap to Same Target; normal-dot guard |
| See-through seams at material borders | Pieces retopologised separately | One connected surface, one network |
| Seam line in bake | Sharp edge without a UV split | UV split on every sharp |
| LOD popping | Big tri jumps; materials differ | ~50% per step; same materials |
| Smile pinch / shoulder collapse | Missing cheek loop; shoulder starved | Zygomatic loop; extra loop armpit → bicep |
| Candy-wrapper wrist | Linear blend skinning | Twist joints in the rig; even rings in the mesh |
| Cloth jitter | Non-uniform quad sizes | Uniform sim grid; proxy deformer |
| Fine in perspective, wrong in ortho | Perspective hides misalignment | Ortho pass on every region |

## 5. Calibration log

Record measured values from reference-quality meshes here (asset, metric, value), and replace the
proposal thresholds above once 2-3 references agree.

| Date | Reference mesh | Metric | Value | Note |
|---|---|---|---|---|
| | | | | |
