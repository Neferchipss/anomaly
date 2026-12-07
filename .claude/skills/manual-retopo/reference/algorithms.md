# Scripting the mechanical half

Contents: A1 Feature lines · A2 Patch tracing · A3 Edge-count solver · A4 Patch fill · A5 Snap + relax · A6 Metrics (see checks.md) · A7 Remesher guides · Build order.
Scripts never decide the layout. They suggest lines, solve counts, fill, snap, relax and score.
Candidate lines go to the agent/user as curve objects or edge attributes, never as final boundaries.
Citations: `research-report.md` § Scripting. Untested on 5.1 unless a script in `scripts/` proves it.

## A1. Feature-line extraction (suggestions only)

True ridge/valley lines (Ohtake 2004) are third-order and noise-sensitive. Practical pipeline [I]:
1. Smooth/decimate a copy; smoothing scale ≈ half the narrowest groove width (or the groove vanishes).
2. Per-vertex principal curvature k1/k2: `igl.principal_curvature(v, f)` (libigl; install into Blender's Python untested) or a numpy 2-ring quadric fit.
3. Valleys where k_min < −T, ridges where k_max > T.
4. Thin bands to centre lines (non-maximum suppression across the k1 direction).
5. Drop short fragments (length or integrated curvature).
6. Add dihedral creases (`edge.calc_face_angle()` > 25-40°) where the sculpt has hard edges.
A shut-line groove = a valley flanked by two ridges: valley centre = patch boundary, ridges = lip/support loops.

## A2. Patch tracing from the approved network [I]

1. Split curves at intersections → graph nodes.
2. Trace faces by "next edge counter-clockwise around the node", using the surface normal at the node as up (half-edge tracing).
3. A node is a patch corner where the turn angle > ~30°; a smooth through-curve makes a T-junction, not a corner.
4. Record each patch's sides as lists of segments (a side can hold several at T-junctions).

## A3. Edge-count solver

Variables n_s ≥ 1 per segment. Minimise Σ w_s·|n_s − L_s/h|. Hard: Σ over each patch boundary
= 2k_p (even); regular 4-sided patches Σbottom = Σtop and Σleft = Σright; optional pinned counts
(arch ring) and mirror pairs n_s = n_mirror(s).
- Solver: `scipy.optimize.milp` (HiGHS) if SciPy installs into Blender's Python.
- Fallback: union-find over opposite-side equality classes → each class is a **chord** (quad strip) with one count, rounded from its mean target; then fix parity greedily by bumping the cheapest segment of each odd patch (each bump flips parity on both neighbours: a T-join problem).
- Mental model to teach the user: changing one count runs all the way round its strip until a pole or a non-regular patch absorbs it.

## A4. Patch fill

**Coons (Boolean sum), 4-sided:**
`P(u,v) = (1−v)B(u) + vT(u) + (1−u)L(v) + uR(v) − [(1−u)(1−v)P00 + u(1−v)P10 + (1−u)vP01 + uvP11]`
Resample each side by arc length first and use per-side arc-length parameters (uniform i/n kinks
interior lines). Bilinear Coons is G0 across borders; the relax step (A5) smooths it.

**Blender Grid Fill** (`bmesh.ops.grid_fill`) is curvature-aware by default (rail-edge normal
frames); `use_interp_simple=True` is the plain blend. Use it whenever opposite counts match.

**Sketch-Retopo patterns, 4-sided** (sides B, T, R, L ordered so dX = B−T ≥ dY = R−L):

| Case | Pattern | Parameters |
|---|---|---|
| dX = dY = 0 | regular grid | — |
| dX = dY > 0 | 1 | α = R−L−1, pX = T−1, pY = L−1 |
| dX > dY, not extreme (B ≤ R+T+L) | 2 | α = (B−T+R−L−2)/2, β = (B−T−R+L−2)/2, pX = T−1, pY = R−1−α |
| extreme, dY = 0 | 3 | α = (B−T−2)/2 |
| extreme, dY > 0 | 4 | α = R−L−1, β = (B−T−3−α)/2 |

3-sided (B ≥ R ≥ L): pattern 1 if B ≤ R+L; else pattern 2 if R = L, pattern 3 if R > L.
Varying padding parameters moves poles without changing their number: this is how a pole is pushed
off a highlight line. 5/6-sided (A-pillar/cowl, arch-sill-bumper meets): Takayama 2014 ILP, or
midpoint split into N quads round one valence-N centre with sides padded even [I].
Interior positions: uniform Laplacian with the boundary fixed (a few hundred numpy Jacobi
iterations at ~500 quads). Estimated port: 300-500 lines [I].

## A5. Snap + relax loop [I]

1. `BVHTree.FromObject(src, depsgraph)` in the source's local space (check signature on 5.1).
2. Free vertex: L = centroid(neighbours) − v; L_t = L − (L·n)n; v += 0.5·L_t (edge-length-weighted centroid; no cotangent weights on quads).
3. Project: ray along ±n first, fall back to `tree.find_nearest(co, 2h)`; **reject hits whose normal · vertex normal < 0.5** (stops jumps across a shut line or through a thin panel).
4. Boundary/feature verts keep a parameter t on their curve; re-sample by arc length (`np.interp` on cumulative lengths), then project. Corners fixed.
5. Repeat 5-20×.
Native stand-ins: Shrinkwrap with a vertex group excluding pinned verts; `bmesh.ops.smooth_vert`; LoopTools Space/Relax.

## A6. Metrics

In `checks.md`. Reference for quad metric definitions: Verdict (Sandia SAND2007-1751).

## A7. Why not an auto-remesher with guides

No field-aligned remesher treats a curve network as a hard constraint (QuadWild/QRemeshify: sharp/seam/border features; Houdini Quad Remesh guides "soft"; Rhino QuadRemesh guides "try to"). pyQuadriFlow pip-installs with sharp/boundary flags. Auto output is a flow reference, not the deliverable.

## Build order for scripts/ (prove each on the door test before relying on it)

1. `fill_patch.py`: Coons + Grid Fill wrapper for 4-sided patches from four boundary curves at given counts.
2. `snap_relax.py`: A5 loop with pinned boundaries and the normal-dot guard.
3. `topo_metrics.py`: A6 metrics + valence positions vs a tier-line mask; writes JSON, prints ≤ 10 lines.
4. `solve_counts.py`: A3 fallback solver (pure Python), MILP if SciPy is available.
5. `patterns.py`: Sketch-Retopo 3/4-sided patterns + padding.
6. `feature_lines.py`: A1 candidate curves.
Each script follows game-retopo conventions: docstring is the manual, prints 1-10 lines, full data to files.
