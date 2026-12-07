# Tools: settings, gotchas, measured results

## Quad Remesher (autoquad_qr.py)
- Settings file keys (from the add-on's own writer, qr_operators.py): TargetQuadCount,
  CurvatureAdaptivness, ExactQuadCount, UseVertexColorMap, UseMaterialIds, UseIndexedNormals,
  AutoDetectHardEdges, and symmetry = `SymAxis=X` (any of XYZ) + `SymLocal=1`.
- Density map MULTIPLIES the target: target 12000 with a 4x map gave 31k on the bear. Only the
  density map separated the bear's fingers; global count + adaptivity alone fused them.
- Curve guides are still WIP: force loops with material/face-set borders (guides.py).
- Fails on needle triangles and very noisy meshes -> prep_ai.py first. Licence needed (owned).
- Runs in 3-10 s for 7-12k quads on this machine.

## Houdini 22 Quad Remesh SOP (autoquad_h22.py)
- Free with Houdini, headless. Parms used: targetquadcount, adaptivityweight, xaxis/yaxis/zaxis
  (symmetry). Also has featuredges, adaptivitysizingattrib (per-prim size), guide fields.
- Measured on the raw Hunyuan yak (prep: voxel 8 mm, 200k tris), 12k target:
  H22 12.6k quads, fidelity mean 0.037%, BUT 4 n-gons, 4 non-manifold edges, 10 degenerate faces,
  13 six-poles. QR 10.5k quads, fidelity 0.047%, 6 six-poles, clean. QR won (pick.py).
- clean_mesh.py on the H22 yak: fixed the 4 n-gons and 4 non-manifold edges, but filling the holes
  left behind added degenerate faces, 8 flipped edges and more 6-poles (13 -> 25). Still lost to QR.
  The defects sit where the horns meet the head: the voxel prep fused the horns into the skull,
  leaving thin crevices. Real fix: split parts like horns before prep and remesh them separately.
- Labs "Exoside QuadRemesher" node is just a wrapper around QR (needs the QR licence).

## Topo Transfer (wrap_h22.py)
- Inputs: template (must be manifold), target, template landmarks, target landmarks (points with a
  string `landmark` attribute, matched by label). Coarse-to-fine over reduced levels; rigid weights
  1 -> 0.001; Non Linear solver for big pose gaps; Geometry Constraints for eyes/teeth/nails.
- Measured: Unbled MetaHuman body (2.57 m) wrapped onto the turban warrior body (1.75 m):
  scale prefit + TT = 47.5 mm mean vertex error vs ground truth, surface fidelity 0.15% of diag;
  + project_relax: fidelity 0.088% (~2.3 mm). Remaining misses (to ~4% diag) at hands/groin:
  add landmarks there. Relax raised folded quads to ~0.9%: use --relax 0.3 or fewer iterations.
  Rig prefit (rest-pose retarget by bone) got 63 mm before TT - better when poses differ.
- 100-170 s per 30k-vert wrap. Solver uses MKL: results differ slightly between machines.
- R3DS Wrap: $50/mo, $360/yr; CLI + in-graph Python only, no external API. Rental, not dependency.
- Blender-only wraps (Shrinkwrap) slide eyes/lips/ears; add-ons (B-Skin, BWrap) are GUI-only.

## Landmarks
- Automatic humanoid landmarks: Muke (MIT) / MediaPipe multi-view - NOT available here (system
  Python 3.14 has no mediapipe wheels). Use a rig fitted to the target (MetaHuman conform,
  auto-rig) via wrap_prefit --target-rig, or hand-place a few pairs in lm.json.
- Too many landmarks over-constrain the solve; place them in detailed regions.

## Guides (guides.py)
- Bands perpendicular to each joint's bone, soft density falloff (no box masks). Shoulder/hip/wrist
  rings are offset onto the limb cylinder (`guide_offset` in the profile).
- Measured on the MetaHuman body, QR 7k: unguided elbows/knees 9 loops with poles -> guided 15-17
  loops, 0 poles. Shoulders/hips stayed 0 loops with ~20 poles either way: humanoids -> wrap.

## Other
- Instant Meshes/Quadriflow: fast, clearly behind QR. QRemeshify (free, GPL): headless undocumented.
- ML retopo (MeshAnything V2, Hunyuan PolyGen, vendor "quad" buttons): props/LODs only; no
  evidence of deformation-ready loops. Treat their output as raw input.
- Copernicus Bake Geometry Textures 2.0: node loads in hython (inputs size_ref/low/high/cage/skew,
  outputs normal/occlusion/curvature/cavity/thickness/...), full headless bake not yet wired.
  bake.py (Cycles, OptiX) is the default: yak 1K normal+AO, 0.095% bad texels.
- Blender has no scipy/PIL inside; system python has numpy/scipy/cv2 (run with -I).
