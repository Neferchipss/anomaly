---
name: game-retopo
description: Retopology and the game-ready chain for real-time assets - riggable characters (humans, creatures, quadrupeds), garments, static props, hard surface - from AI-generated meshes (Tripo/Hunyuan/Meshy), sculpts, scans or kitbash, through UVs, bake, LODs, collision and UE5 FBX export, with an automatic grader (poles, joint loops, posed deformation, fidelity, UVs). Use whenever a mesh needs retopo, quad remeshing, wrapping a base topology (Topo Transfer / R3DS Wrap / MetaHuman conform), auto-quad (Quad Remesher, Houdini Quad Remesh), checking topology or deformation quality, UV/bake/LOD/collision/export for Unreal, or deciding whether Nanite makes retopo unnecessary - even if the user just says "clean up this model", "make it game ready" or "is this topology good".
---

# Game retopo

Accuracy comes from **routing** each asset to the right method and **grading** the result with
numbers, not from a smarter remesher. Everything runs headless with free/owned tools:
Blender 5.1 (`blender -b --factory-startup -P script -- args`), Houdini 22 `hython`, Quad Remesher.
Scripts live in `scripts/`; each prints 1-10 lines and writes full data to files. Run them, don't
read them (the docstring at the top is the manual: `head -25 scripts/X.py` if unsure).

Paths on this machine:
- Blender: `"C:/Program Files/Blender Foundation/Blender 5.1/blender.exe"`
- hython: `"C:/Program Files/Side Effects Software/Houdini 22.0.466/bin/hython.exe"`
- Mesh spec everywhere: `FILE` or `FILE::OBJECT` (.blend .fbx .obj .glb .ply .stl). Grade
  `.blend/.fbx/.obj`, never `.glb` (glTF stores triangles, so quads and poles read wrong).
- OBJ between Blender and Houdini is raw Blender space (Z up): use `to_obj.py`.

## 0. Route (confirm with the user before work starts)

`inspect_mesh.py FILE` first (faces, parts, holes, height, rig, UVs). Then pick one:

| Route | When | Stage 2 method |
|---|---|---|
| `humanoid-wrap` | humanoid, a template with good topology exists (MetaHuman body, CC0 human base) | wrap template -> target |
| `creature-autoquad` | deforming, no matching template (quadrupeds, creatures, humanoids with extra parts) | guided Quad Remesher + H22 Quad Remesh, grader picks |
| `garment` | separate cloth meshes | auto-quad, even density (no guides), single layer |
| `prop-nanite` | static, opaque/masked, UE5 only | no retopo: clean + decimate, UVs, still needs a material |
| `prop-classic` | static, also ships to our Rust engine (no Nanite) or non-Nanite UE | decimate/auto-quad to budget + bake + LODs + UCX |
| `hardsurface` | kitbash/CAD/booleans | bevel silhouette edges + weighted normals, tris OK; quads only if it deforms |
| `manual` | hand-quality designed topology wanted (hero cars/vehicles, showcase props, stylised characters), or auto-quad mangled a clean source | **manual-retopo skill** (curve network → approved layout → scripted fill/snap/relax); back here for stages 3-7. `hardsurface` grading is too loose for it (it passed a car with roof spikes): use manual-retopo `reference/checks.md` |

Record the route, source type and target engines (UE5 / Rust engine) in `<asset>/route.json`.
Nanite can't do morph targets, cloth, grooms, translucency (Epic, Aug 2026), so faces and cloth
characters are never Nanite. Details and budgets: `reference/routing.md`.

## 1. Prep by source

- **AI mesh / scan:** `prep_ai.py IN --out prep.blend --height H --voxel 0.004..0.008 --tris 200000`
  (keeps `orig` as the bake source). Needle triangles make both remeshers fail; prep fixes that.
  Split garments from the body before this (project colour rules), de-light albedo separately.
- **Sculpt:** retopo each subtool separately; no prep beyond decimating to ~200-300k tris.
- **Hard surface:** weld, dissolve degenerate faces, fix booleans; skip the voxel pass.

## 2. Retopo

**Wrap (humanoids)** - keeps the template's UVs, weights, blendshapes (point order unchanged):
```
wrap_prefit.py TEMPLATE TARGET --out W [--target-rig RIGGED]   # rig: rest-pose retarget by bone; else scale
hython wrap_h22.py W [--landmarks lm.json] [--nonlinear]         # Topo Transfer
apply_positions.py TEMPLATE W/wrapped.obj --out wrapped.blend    # positions back onto the template
project_relax.py wrapped.blend::OBJ TARGET --out final.blend     # snap + tangential relax
```
MetaHuman heads/bodies must keep the archetype topology: grade with `--archetype`.

**Auto-quad (creatures, garments, fallback)** - always run both, let the grader pick:
```
guides.py PREP --rig RIGGED --out g.blend          # joint bands as materials + soft density map
autoquad_qr.py g.blend::OBJ --out D --quads N --sym X --materials --density --tag a
to_obj.py PREP in.obj ; hython autoquad_h22.py in.obj h22.obj --quads N --sym x
clean_mesh.py h22.obj --out h22c.blend --name h22c   # H22 leaves n-gons/non-manifold; QR output is clean
```
No rig for a creature: skip guides (or pass `--joints joints.json`) and paint density by region.
Guides fix elbows/knees; shoulders/hips of humanoids still fail auto-quad - wrap those.
Yak (2026-11-22, `--joints` from UniRig): the joint BANDS broke QR (n-gons, non-manifold, 667
degenerate, folded quads at every band); the density map alone gave 12k, 100% quads, 6 poles. Try
`--density` without `--materials` first on creatures; bands with --joints get no limb length (0.15 x diag).
Weight-guided QR (density from UniRig weight mixing, parts cut on their 50/50 lines as materials) did
not help: density alone 0 closed loops at shoulders/elbows, bending worse than the rig mesh; part
materials tore QR again (126 6-poles, n-gons). QR won't ring this yak's limbs: wrap a base instead.
Gotchas, settings and quad budgets: `reference/tools.md`.

## 3-4. UVs and bake

Rules, numbers, calibration: `reference/uv.md`. Pick by asset:
```
uv_seams_parts.py MESH --out uv.blend --profile character|creature [--rig RIGGED | --parts-csv R.csv]
                  [--packer uvpm] [--name ASSET] [--sets JSON|none] [--split-front torso]
uv_head_sym.py uv.blend --out uvh.blend [--set head]  # head set: symmetric face layout, one cut under the jaw
uv_houdini.py uv.blend::OBJ --out uvh.blend          # same seams, Houdini ABF + Layout: 2nd candidate
uv_unwrap.py MESH --out uv.blend --method seams|smart [--keep] [--rotate AXIS_ALIGNED] [--packer uvpm]
grade.py uv.blend::OBJ --profile P --only uv ; python scripts/pick.py A_qa/grade.json B_qa/grade.json
uv_sheet.py uv.blend::OBJ out.png                    # only on FAIL / when asked: checker + heatmaps
bake.py uv.blend::OBJ HIGH --out bake --name ASSET --res 2048 [--colour]
```
Characters/creatures: anatomy seams (`uv_seams_parts`), never Smart UV (hundreds of tiny islands).
**Texture sets by default** (profile `uv_sets`): body in UDIM tile 1001, head in 1002, one material
per set (`M_<ASSET>_Body`, `M_<ASSET>_Head`), one mesh. Character head set = face + skull + neck
(MetaHuman seam at the neck base); creature head set = face + skull, neck/horns/hooves stay in the
body set. Painter paints across UDIM tiles of ONE texture set but never across texture sets: send
it the mesh with one material, ship to UE with the per-set slots (wrap sampling reads tile 1002 as
0-1). Each set has its own texture size; keep `uv_set_seam_ratio` under 2 (head 2K on a 4K body is
often right). Fur grooms read the body set at their roots: never starve it.
Unnamed auto-rigs (UniRig): parts from cleaned regions `--parts-csv`; the best weights so far are
UniRig's skeleton skinned by SkinTokens (`--use_skeleton`, 10 beams fit 6 GB) + one head fix.
Props/hard surface: `uv_unwrap --method seams` (every hard edge becomes a seam). Wrapped characters
keep template UVs (`--keep` repacks). Furred skins: few big islands, no mirroring.
The bake triangulates the low and saves `<name>_low_tri.blend`: export that exact mesh (MikkT sync).
With texture sets it writes `<name>_<set>_<map>.png` per set at the set's size (`--res-all` overrides).
It prints the % of normal texels tilted > 70 deg; above ~0.5% raise `--cage`/`--ray` or fix the low.
**Kitbash / multi-piece gear (fodder, 2026-11-22): bake EXPLODED.** Touching or overlapping pieces
(mask on head, straps on plate) steal each other's rays: 5% bad texels + black AO blotches that
no cage, hard-edge or low-rebuild fixed. Offset each low part (face int attr `part`) and its own
high piece by i x 5 m, bake, move the `_low_tri` back. 5% -> 1.8%, blotches gone. Cage/ray are
fractions of the EXPLODED diagonal, so rescale them. Merged overlapping skin sculpts: bake from a
1.5 mm voxel shell of the high (no buried faces).
**Rigid gear budget (same asset):** don't split tris by area alone. Head/mask/focal pieces need
3-4x (user flagged crumpled helmet, shoulder strap, knees at 12-140 quads/piece). Per piece run QR
with and without `--hard-edges`, grade `--only fidelity --source piece`, keep the lower mean.
Small thin plates (< ~0.2 m, few mm thick): QR collapses them (7-34% max miss); plain collapse
decimate to 100-300 tris gave < 2%. Rigid pieces may be triangles.
**After any hand-made islands (cut tips, single-quad islands) run Average Islands Scale before
`uv_unwrap --keep`:** the repack keeps island scale, and grade.py does NOT flag a 1-quad island
covering a quarter of the sheet (bake showed it as giant gradient triangles).

## 5. Grade (the gate) and pick

```
grade.py MESH --profile character|creature|garment|prop|hardsurface --source HIGH
         [--reference RIGGED_REF] [--archetype TEMPLATE] [--only topology,fidelity,joints,deform,uv,skin]
python scripts/pick.py A_qa/grade.json B_qa/grade.json
```
Joint/deform checks need an armature: `skin_transfer.py RETOPO RIGGED --out skinned.blend` first,
then grade with `--reference RIGGED`. Read only the printed lines; open `grade.json` details
(`joints`, `deform`, `sj_worst_faces`, `fid_worst_points`) only for the failing metric.
Thresholds + their reasons: `profiles/*.json`; what each metric means: `reference/metrics.md`.
**Fix loop:** FAIL -> fix the cause (prep, guides, density, quad count, landmarks) -> re-run
stage 2 -> grade. After two failed fixes of the same metric, stop and tell the user what's failing.
Only on FAIL or when asked: `contact_sheet.py MESH out.png --mark A_qa/grade.json [--focus x,y,z,r]`
(one small image; read it once). Show the user renders for visual calls - numbers don't replace eyes.

## 6-7. LODs, collision, export

```
lods.py MESH --out lods.blend [--ratios 0.5,0.25,0.125]            # skeletal: prefer UE reduction
collision.py lods.blend::OBJ_LOD3 --out lods.blend --into [--method parts|coacd|box]
export_ue.py lods.blend --mesh OBJ_LOD0 --out ue --kind static|skeletal [--lods] [--with-collision]
```
Characters export as FBX (UE's glTF import cuts skin weights to 4). UE import gotchas
(Interchange regressions, normal-map green flip, naming): `reference/ue5.md`.

## Cost rules

- Never read a script body or a full grade.json; docstrings and printed lines are enough.
- One contact sheet per failure, never a render loop. No screenshots of passing work.
- Batch: run independent candidates in one shell call; `--only` to re-grade one stage.
- Paid tools are optional: R3DS Wrap ($50/mo) only as a one-month rental for a wrap Topo Transfer
  can't do; Marmoset not needed. CoACD is free (`pip install coacd`).

## Calibration and evals

Thresholds are proposals tuned on this project's meshes (no studio publishes pass/fail numbers).
The golden-asset evals used to tune them are not included in this repo; if you change a profile,
check it against a known-good mesh from this project and record the result in the art lane file.
