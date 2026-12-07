# UE5 chain: UVs, bake, LODs, collision, Nanite, export

## UVs
- Split UVs at every hard edge (Marmoset invariant). Bevels need no splits.
- Padding: 8 px at 2K, 16 px at 4K; Blender pack margin type FRACTION = pad/tex is pixel exact.
- Mirrored UVs: fine for colour/AO, but the normal map must be baked to match; grade flags flips.
- Characters after a wrap keep template UVs; repack only.

## Bake
- Triangulate once, compute MikkT, bake, export that triangulation (bake.py saves _low_tri).
- The cage, not the low, must enclose the high. Sub-pixel detail won't bake. 8-bit normals band:
  16-bit PNG (bake.py does).
- Normal maps from Blender are OpenGL (Y+). UE expects DirectX: tick Flip Green Channel on the
  texture, or flip on import. Our engine and glTF use OpenGL.
- Albedo from AI generators has baked lighting; de-light separately.

## LODs
- Skeletal: UE Skeletal Mesh Reduction + reusable LODSettings asset (Remap Morph Targets,
  per-LOD Bones to Remove). Screen size = share of screen the bounds cover (MetaHuman LOD1 at 0.2).
- Offline LODs (lods.py) only to lock seams/silhouette; imported LODs must share the pivot.
- Nanite static meshes need no LODs.

## Collision
- `UBX_/UCP_/USP_/UCX_<RenderMeshName>_##`, same FBX, convex, non-intersecting, only the first mesh
  of a multi-mesh FBX gets them. Box/sphere fail on non-uniformly scaled meshes.
- CoACD: fewer, more faithful hulls than V-HACD, 10-100x slower, slightly inflated.
- Characters: Physics Asset, not UCX.

## Nanite
- Enable "wherever possible": static props, rocks, buildings; foliage (masked, clamped WPO; skinned
  Nanite Foliage experimental in 5.7).
- Not: morph targets, cloth, grooms (Epic staff Aug 2026, still missing), translucency, forward
  rendering, VR stereo, MSAA. Our Rust engine has no Nanite at all.

## Export / import
- Blender FBX: apply transforms, FBX Units Scale, Smoothing = Face, no leaf bones, deform bones
  only, tangents on. Feet at z=0, front facing Blender -Y (UE +Y, MetaHuman forward), real height.
- Characters as FBX: UE's Interchange glTF importer truncates skin weights to 4/vertex.
- Interchange regressions: 5.5 discards imported normals by default; bind pose taken from frame 0
  when the FBX has animation; 5.7 crashes on morph targets + Use T0 As Ref Pose; UCX broke in 5.5.
  Console `Interchange.FeatureFlags.Import.FBX 0` = legacy importer.
- Naming: SM_ static, SK_ skeletal, T_ textures.
