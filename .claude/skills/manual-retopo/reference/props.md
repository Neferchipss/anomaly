# Hard-surface props

Citations: `research-report.md` § Hard-surface props. [I] = proposal.

## Two pipelines

- **Mid-poly:** real bevels in geometry + face-weighted / Weighted Normal. Angelic (UE5) calls FWN "necessary", prefers simple bevels with more loops over supporting edges, sets bevel density by screen size, splits UVs less. Small bevels: one segment, weighted; big silhouette bevels not weighted.
- **Low + bake:** hard edges on UV seams ("a smoothing split always needs a UV split"); triangulate the low yourself before baking/export; floaters flush and shallow; delete unseen faces.
- **Nanite:** classic hard edges on UV seams, or geometry-driven soft edges with support geometry ("least amount of artifacting… even during LOD shifts", UE forum). Nanite only pays off when detail is visible.

## Rules

- Cylinder sides: "exactly as high as it needs to be" to kill a jagged silhouette at the closest camera distance. Multiples of 4 [I]: fasteners 6-8, medium 12-16, hero/first-person 24-32. Some double sides when diameter doubles.
- Hole in a flat face: multiple of 4 routed into a square border. Hole in a curved surface: match the tube's segment spacing. Intersecting shapes: match segment counts so loops route cleanly.
- 5+ poles on smooth-shaded areas → dark spots; add a support ring or move the pole.
- Geometry vs bake [I]: model a feature if it changes the silhouette at the closest camera distance or its normal deviation exceeds ~45°; otherwise bake.
- Budgets (forum): first-person weapons 5-15k up to 20-30k tris (AAA ~40k); third-person < 5k.

## Recipe H1 [I]

1. Silhouette pass from 3-4 ortho views and the main 3/4 view.
2. Big planes and primary curvature at the chosen side counts.
3. Decide every edge: real bevel, one-segment chamfer, or bake.
4. Route holes with matched counts.
5. Cut unseen faces.
6. Sharp/seam pass.
7. Triangulate.
8. Test bake + checks.md.
