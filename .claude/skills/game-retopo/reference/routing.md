# Routing, rules and budgets

## Route decision
1. Does it deform (skinned/simulated)? No -> static. Yes -> 2.
2. Static: opaque/masked material and UE5 only -> `prop-nanite` (clean, decimate to a sane working
   count, UVs; Nanite still needs UVs and materials). Ships to our Rust/Slang engine (no Nanite),
   VR/MSAA, translucent -> `prop-classic` with tri budget, bake, LODs, UCX. Booleans/CAD -> `hardsurface`.
3. Deforming: humanoid and a template exists (MetaHuman body/head archetype, Blender Human Base
   Meshes CC0, MakeHuman/MPFB CC0) -> `humanoid-wrap`. Parts the base lacks (wings, tail, extra
   limbs, fused/missing digits) or post-wrap edge stretch > ~2x over large regions -> auto-quad.
4. Quadrupeds/birds: no CC0 base exists -> `creature-autoquad` (or a house base built once from a
   good auto-quad, e.g. the bear body remesh, then wrapped for later quadrupeds).
5. Garments: separate meshes, `garment` profile (even quads; thick double-layer garments simulate
   as a single-layer proxy; coincident verts break Panel Cloth).
Licences: SMPL/SMPL-X are non-commercial - never use as a base. MetaHuman: any engine since UE 5.6,
free under $1M revenue.

## Topology rules (what grade.py checks)
- Hinge joints (elbow, knee, knuckles): >= 3 loops across the bend, tighter on the crease side.
- Shoulder: one loop around the deltoid, a 3-pole in the armpit. Hip: waist loop splits into the
  legs through a pair of poles (Y). Wrist/ankle: a loop at the glove/shoe line.
- Forearm: >= 3 evenly spaced rings elbow -> wrist (twist without candy-wrapping).
- No 6+ valence vertices; 3/5-poles only off bending lines; >= 98% quads on deforming meshes;
  zero n-gons at export (triangles fine if you control the triangulation).
- Face: concentric eye and mouth rings, nasolabial line nose-wing -> mouth corner, poles above/below
  the eye never on lid or lip edge; canthi, mouth corners, brows mirror exactly.
- Tails: 3-4 loops per joint if prehensile, 1-2 if rigid. Digitigrade legs: extra hinge band.
- No published guidance for wings or wide-gape jaws: test with posed grading.

## Budgets (only primary source: Epic MetaHuman spec)
| Mesh | LOD0 | LOD1 | LOD2 | LOD3 | lowest |
|---|---|---|---|---|---|
| Head verts / influences | 24,000 / 12 (+669 blendshapes) | 12,000 | 6,000 | 2,500 / 8 | LOD7 130 / 4 |
| Body verts / influences | 30,500 / 8 | 7,600 | 3,350 | 1,507 / 4 | - |
| Hair cards verts | 30,000 | 15,000 | 10,000 | 3,000 | LOD4 1,500 |
Mobile starts at LOD3. Hunt: Showdown main character 35-70k tris LOD0. Other numbers online are
unverified. This project: bear body 31k quads (density-painted), yak 10-12k quads, MetaHuman 30k.
UE limits: 4 or 8 influences/vertex by default, 12 max ("unlimited"); 256 bones/section (75 mobile).
Texel density convention: 10.24 px/cm first person, 5.12 third person, 2.56 top-down.
