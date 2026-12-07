# Vehicles: hero car retopo

Contents: 1 Budgets · 2 Work order (recipe C1) · 3 Pole sites · 4 Panel gaps G1-G3 · 5 Separate parts · 6 Shading and LODs.
Citations: `research-report.md` § Cars. [I] = proposal.

## 1. Budgets

| Source | LOD0 | Lower LODs |
|---|---|---|
| GTA V stock cars (Modding Forum) | 60-120k tris | L1 20-30k @15 m, L2 10-15k @30 m, L3 5-10k @60-70 m, L4 0.5-1k @120-140 m |
| GTA V detailed mods | 100-150k | L1 30-40k |
| Forza 3 (unverified forum) | ~173k | LOD1 ~45k, LOD2 ~22k … LOD5 ~2.6k; cockpit ~80k |
| BeamNG | — | each LOD ≈ half the polys and materials; underbody ≈ half body texel density |
| Vendor ranges (weak) | open-world hero 40-80k, sim hero 80-200k, traffic 5-25k | — |

Mid-poly hero target for this project: **body 25-40k tris**, wheels ~1.5-2k each, interior extra
→ ~50-70k total [I].

Per-panel split [I, no shipped-game breakdown found]: give each panel its share of the body's
surface area, then weight up the dense zones (front and rear ends with lamps, arches, bumpers ~1.3-1.5×)
and down the flat ones (roof, door skins, bonnet centre ~0.7-0.8×). For a small hatchback at 25-40k
that gives roughly: front door 2.5-4k tris, rear door 2-3.5k, bonnet 2-3k, roof 1.5-2.5k, each
bumper 3-5k. Derive h for every panel from the same body-wide h, so densities match across shut
lines; never set a panel's density independently. 3-4 LOD steps at ~50% plus a single-material proxy (Turn 10/Simplygon);
weight detail to the rear, raise shading importance on paint/chrome; avoid big tri jumps (popping).

## 2. Recipe C1: body over a clean sculpt [I, assembled]

1. **Lock proportion**: scale, wheelbase, track, wheel centres; wheels as cylinders; silhouette
   check vs blueprint/photos. Good flow cannot fix a proportion error.
2. **Draw Tier 1-2 curves** on the sculpt: silhouette, arches, shoulder/character line,
   beltline/DLO, shut lines (doors, bonnet, boot, bumper splits). Lamps are Tier 3.
3. **Solo-check each line** in side/top/front: compare 3-5 neighbouring verts, kill outliers
   (AFL Auto Blendz). **User sign-off.**
4. **Arches first**: each arch its own concentric ring (guide circle, e.g. 18 verts for a subD cage,
   Monarco; or inset with Boundary off, Imphenzia). Keep the stretched quads where arch meets grid
   few and small (Kevin Gallant).
5. **Patch layout + edge counts.** Shut lines lie on loops, so door/wing/quarter edges line up
   across gaps. Mirror pairs equal. **User sign-off.**
6. **Fill outward from the arches.** Bodyside loops run lengthwise with the horizon highlight.
7. **Relax; reflection check on the joined shell** (stripe/chrome matcap, ≥ 3 angles, ortho too:
   "fine in perspective, a mess in ortho" - 1316 Digital). Fail → re-plan the region.
8. **Keep a copy of the passed shell** (normal source for G3).
9. **Cut panels**, add turn-ins, support loops or hard edges (section 4). Re-check.
10. Separate parts (section 5), then hand off to game-retopo for UV/bake/LOD/export.

"The last thing you want to do is start paneling when your form still needs work" (On Mars 3D).

## 3. Pole sites on a car body [I]

- **Allowed:** panel corners; inside shut-line turn-ins; under bumpers and sills; flat door centres
  away from the shoulder highlight; where a Tier-2 line dies out.
- **Forbidden:** bonnet and roof crowns; wing shoulders; on any Tier 1-2 loop; inside an arch ring;
  "right on the edge" (they don't subdivide well, AI Art Pipeline).
- 5-sided n-gons can converge flow near arches in a subD cage (BlenderArtists); in the game mesh
  resolve them to a 3/5 pair in an allowed site.

## 4. Panel gaps

Hero cars have real gaps: separate panels, a turn-in, a chamfered lip that catches a highlight;
gap interiors matte black or body colour, not densely modelled (Sunstrike). For mid-poly, body-cut
support edges can be replaced by smoothing groups / normals (1316 Digital).

- **G1 subD/high-poly (On Mars 3D):** form nearly final; route the line on existing edges;
  duplicate first; holding bevel ~10 mm 2 segments; centre edge bevel ~1.8 mm 2 segments, extrude
  inward ~5 mm, extract. Real gaps ~1.8 mm tight, ~4.5 mm large. Pass = highlight carries over body
  lines and gaps unbroken.
- **G2 modifier stack:** mark gap edges sharp (or bevel weight 1.0) → Edge Split (Edge Angle off)
  → Solidify (Only Rim / Fill Rim) → Bevel (angle) → Smooth by Angle ~30°. Only Rim halved a test
  (~8.5k → ~4k tris). Keep ≥ 2 face rows between neighbouring cuts.
- **G3 mid-poly + normal transfer (recommended for a 25-40k body) [I]:** cut gaps (Solidify +
  Bevel) on the panel copy, Weighted Normal, then Data Transfer custom normals from the **passed
  un-gapped shell**, limited to a vertex group of gap-adjacent verts (Brickolo_). No added topology.
  On-screen settings (frames in visual-atlas.md 7_finish): Solidify thickness = panel thickness;
  Bevel size any value larger than that thickness; Weighted Normal Keep Sharp + Face Influence,
  threshold 0.01; Data Transfer custom normals, Mix Mode Replace, factor 1.0, vertex group
  "transitions". Set up the gap-transition vertex group before applying the gaps.

Numbers: gaps 3-5 mm, turn-in 5-10 mm [I, unsourced]; BeamNG spaces detached panel verts ~6.35 mm.
Each panel edge costs ~2-3 rows (lip chamfer, turn-in face, optional flange). Inner and outer
panels that sit close need matching topology (BeamNG). **No normal maps on large paint panels**
(reflection artifacts, BeamNG): normal maps only for small details.

## 5. Separate parts

| Part | Rule |
|---|---|
| Wheels | Rim, tyre, disc, caliper, cap separate; pivot on the axle; sides in multiples of 4; hero 24-32 sides [I]; ~1.5-2k tris/wheel; one spoke modelled + radial instance; plain circle for the disc back; wheels as instances sharing UVs (project) |
| Lamps | Split by material; ring = extrude, scale in, extrude back; black blocker behind openings; a tiny gap to the body; opening ring count matched to body loops [I] |
| Glass | Thickness; most can be opaque with fresnel; DLO = one closed loop on the body |
| Grilles | Frame in mesh; fine mesh as alpha/normal; arrays with constant offset |
| Wipers, washers, bolts | A few polygons rather than omitted (Miklas); separate objects, origin on the pivot for animation |
| Badges, vents, switches, small holes | **Floating decal planes** (Larrieu, UE): model once, bake normal + alpha to a shared detail sheet, place planes slightly off the surface with a Deferred Decal / Translucent material. Body stays weighted-normal with no bake. One generic detail pack can serve many vehicles. See visual-atlas.md 7_finish |
| Mirrors, handles | Separate floaters, added after the body |
| Interior | Detail only what gameplay and replay cameras see |

## 6. Shading and LODs

- Weighted Normal (Face Area, Keep Sharp) so big panels keep flat normals and chamfers take the
  bend; auto-smooth ~45-60° fixes most exported car shading (BeamNG). In 5.1 use the Smooth by
  Angle modifier (Auto Smooth was removed in 4.1).
- LODs: ~50% per step, consistent materials across LODs, collapse tyre tread to normal map at
  distance, lower wheel side counts per LOD.
