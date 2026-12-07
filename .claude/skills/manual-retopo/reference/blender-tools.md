# Blender 5.1 tools for manual retopo

Contents: 1 Native setup · 2 Installed add-ons on this machine · 3 Add-on landscape · 4 Plasticity route (P1) · 5 Gotchas.
Citations: `research-report.md` § Blender 5.1 and § Plasticity route. Verify UI labels in the live install.

## 1. Native setup

| Setting | Value |
|---|---|
| Objects | Retopo mesh and reference are separate objects; reference unselectable; snapping "Exclude Non-Selectable" |
| Snap target for individual elements | **Face Project** for visible surfaces; **Face Nearest** for occluded/inner (arch liners, door shuts). ("Project Individual Elements" is the pre-4.0 name.) |
| Snap base | Closest. Since 4.2 the popover has Snap Base / Snap Target / Snap Target for Individual Elements |
| Snap to Same Target | ON (stops jumping to other overlapping meshes) |
| Backface Culling | ON (nothing snaps to the far side of a thin panel) [I] |
| Overlay | Retopology overlay ON (since 3.5), small offset; avoid X-ray clutter |
| Modifier stack | Mirror (Clipping + Merge) → Shrinkwrap (Above Surface or Nearest Surface Point, offset ~0.5-2 mm at car scale [I], On Cage + Edit Mode) → optional Subdivision last for preview (+ a second Shrinkwrap after it to see the smoothed result on the surface [I]) |
| Mirror care | Centre verts exactly at X = 0; hide the Mirror when working away from the centre |
| Relax | 5.1: Smooth Vertices, the LoopTools extension (Space first, then Relax, sparingly), or the scripted relax. 5.2 adds native To Circle/Space/Flatten, 5.3 native Relax/Curve/Gstretch |
| Smoothing gotcha | Smooth/Space act before modifiers: **apply and re-add the Shrinkwrap first** |
| Face creation | J (connect vertex path), not F, to split faces; Face Orientation overlay on |
| Grid Fill | Opposite sides equal; select starting from one corner, end on another; on error, end on a different vertex or fill a separated duplicate |
| Reference proxy | Decimate the source to 0.1-0.3 (e.g. 2M → 300k) for snapping; keep the full-res hidden for bake |
| Backup | Hidden backup collection; apply Mirror + Shrinkwrap at the end |

## 2. Installed on this machine (Blender 5.1, checked 2026-12-04)

| Tool | Module | Use |
|---|---|---|
| RetopoFlow 4.2.0 | `bl_ext.user_default.retopoflow` | Contours, PolyStrips, Strokes, **Patches**, Relax/Tweak. Long car panels: Relax with Boundary = Slide; "Straighten edges only" keeps rectangular quads. Interactive (user-driven), not scriptable |
| SpeedRetopo 0.4.4 | `speedretopo` | Setup and pie-menu helper only |
| QRemeshify | `bl_ext.user_default.qremeshify` | Auto (QuadWild + Bi-MDF); flow guide only; guide tracking reported broken in some versions |
| Quad Remesher 1.3 | `quad_remesher_1_3` (op `bpy.ops.qremesher.remesh`, engine in `C:\ProgramData\Exoside\QuadRemesher\Datas_Blender\QuadRemesherEngine_1.3`) | Auto; flow guide; CAD → SubD route |
| LoopTools | **not installed** | Free extension; needed for Space/Relax on 5.1 |

## 3. Landscape (Dec 2026)

- RetopoFlow 4 (Orange Turbine): the only actively developed manual suite; 4.2.2 is current (Nov 2026), Blender 4.2-5.2, ~$60 on Superhive. RetopoFlow 3 tutorials are outdated.
- PolyQuilt fork: free quad drawing, 4.2+.
- QuadGuide: paid, you draw loops the remesher follows; closest commercial match to the network idea; untested.
- Hardcraft (free alpha, 5.0+) / PatchGAP (Gumroad, 5.2): CAD/Plasticity faces → patch meshes.
- Auto-remeshers with guides (Houdini Quad Remesh, Rhino QuadRemesh, QRemeshify, Quad Remesher) treat guides as **soft** constraints. To make one respect the network: cut the source along the network and mark those edges sharp/seam on the whole mesh, then expect its counts not to match yours. Remesh connected meshes whole (project rule).

## 4. Plasticity route (recipe P1) [I]

Plasticity OBJ export: Tris / Quads (quads + triangles) / Ngons; Density drives the rest; raise
Min Width against tiny polys on small fillets, lower Max Width for uniform sizes; plane tolerance
0.01 low / 0.0001 high; angle 0.35 / 0.15 rad; **Plane Angle** gives more quads; **Simplify Radial
Surfaces** aligns cylinders. Output is per-face tessellation, not designed flow.

1. Model the body as **untrimmed four-sided patches** whose boundaries are the curve network
   (xNURBS quad-sided, lofts). Trims make fans and triangles.
2. Export Quads with Plane Angle + Simplify Radial.
3. In Blender: Hardcraft/PatchGAP, or treat each CAD face as a patch boundary and re-fill at solved counts.
4. Trimmed areas (fillet ends, three-way corners) are manual zones.

Use it for static props and crisp car sub-parts. Do not use it for deforming parts, subD cages,
or surfaces held to the patch-network standard: there the Plasticity mesh is the reference to retopo over.
Project notes (plasticity skill): Refacet NGON 0.01/0.35 ≈ 80% quads; EAR_CLIP not BEAUTY when
triangulating thin ngons; stop Live Link and duplicate before UV work.

## 5. Gotchas

- Quad Remesher zip nests the add-on two folders deep; "Install from Disk" then reports `Modules Installed ()`. Install per its READ ME (add-on folder to `scripts/addons`, engine to ProgramData).
- Verts snapping across a shut lip or thin panel: backface culling, Snap to Same Target, and a normal-dot guard in scripts.
- `mesh.loopcut` cancels without a viewport; use bmesh.
