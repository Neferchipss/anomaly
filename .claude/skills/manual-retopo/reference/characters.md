# Characters, creatures, garments

Citations: `research-report.md` § Characters and § Garments. [I] = proposal. For realistic humans
that need facial animation, **wrap the MetaHuman conform mesh** (game-retopo `humanoid-wrap`);
hand-lay stylised and creature heads.

## Face

- Concentric eye and mouth rings first, then connect them.
- Minimum: **3 loops + 2 proximity loops** for brows, eyes and mouth (Blender Studio).
- Nasolabial diagonal from nose wing to mouth corner; cheek loop along the zygomatic (without it the smile pinches).
- Poles above and below the eye and above the mouth corners, where the systems meet. Never on the eyelid edge, mouth corner or any deformation line. No valence 6+.
- Ear gets its own insertion ring.

## Body and creatures

- Elbows/knees: ≥ 3 loops across the bend.
- Shoulder: continuous deltoid loop where sleeves cut, 3-pole in the armpit, an extra loop between armpit and bicep, a clavicle band.
- Hip: waist loop splits into the legs through a Y-shaped pole pair at the crotch; one extra hip loop keeps leg volume.
- Wrist/ankle: a loop where gloves/shoes separate.
- Model in A-pose over T-pose.
- Candy-wrapper twist is a skinning problem: twist joints (two on the forearm), DQ or swing/twist; the mesh just needs even, untwisted rings.
- Creatures: scapula slide over the ribcage, digitigrade bends, separate wing and tail chains; test with a low-angle locomotion cycle.
- ≥ 98% quads on deforming meshes. Keep a symmetric copy before shrinkwrapping to an asymmetric sculpt.

## Budgets

- MetaHuman head verts LOD0-7: 24,000 / 12,000 / 6,000 / 2,500 / 1,300 / 560 / 270 / 130; 669 blendshapes and 713 joints at LOD0. Body LOD0-3: 30,500 / 7,600 / 3,350 / 1,507 verts (Epic).
- Vendor/forum ranges (weak): mobile hero 20-40k tris, console/PC hero 40-80k, cinematic 150k+; NPCs ≤ half the hero; animals 10-30k.

## Pose-test set [I]

Arms up 180°, arms forward, arms crossed, deep squat, leg kick to 90°, wrist ±90° twist,
neck ±70°; blink, smile, mouth open if rigged. Run in UE with linear skinning.

## Garments

- Marvelous Designer output has no usable flow: always retopo.
- Loops follow tension, compression and pattern seams; keep quad sizes uniform for simulation.
- Thickness only at collar, cuffs and hem; close off interiors. Two proximity loops where body meets cloth.
- Skinned garments copy the body's joint loops at a constant offset so weights transfer [I].
- Chaos Cloth: low-res single-layer sim mesh drives the render mesh via the proxy deformer.
- Hide body faces under opaque cloth.
