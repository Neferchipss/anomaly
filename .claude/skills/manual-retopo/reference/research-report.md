# Draw the network, then let quads follow

Manual retopology for UE5 game assets works best as a two-layer job. A person or agent decides a **curve network of design lines and patch boundaries**, and scripts or tools handle the mechanical parts: filling patches with quads, choosing edge counts that agree across neighbours, snapping to the source and relaxing. Practitioners describe the same order on every asset type. Lock proportion first, then lay out an edge outline that works as a "3D blueprint", then fill patches, check reflections or deformation, and only then cut panels or add detail ([80.lv, Miklas](https://80.lv/articles/vehicle-production-for-games); [80.lv, 1316 Digital](https://80.lv/articles/modeling-vehicles-for-aaa-games)). The geometry has one hard law: a patch can only be filled with quads if the **sum of its boundary edge counts is even** ([Takayama et al. 2014](https://cims.nyu.edu/gcl/papers/pattern-based-quadrangulation.pdf)). Within that law, 3- and 4-sided patches with unequal sides can be filled by closed-form patterns, each with a fixed and minimal number of poles ([Sketch-Retopo tech report](https://kenshi84.github.io/sketch-retopo/sketch-retopo-techreport.pdf)).

For a mid-poly hero car with a 25–40k-tri body, the body is retopologised first as **one unbroken shell** along two or three identity lines plus the shut lines. Its reflections are checked, and then it is split into panels with turn-ins. Smoothing groups and weighted normals often replace subdivision support loops ([80.lv, 1316 Digital](https://80.lv/articles/modeling-vehicles-for-aaa-games); [Polycount snippet](https://polycount.com/discussion/222893/car-modelling-workflow)). In Blender 5.1 the native kit is enough: Face Project snapping, a Shrinkwrap modifier as a safety net, the Retopology overlay, Grid Fill and Mirror with clipping. RetopoFlow 4.2 is the only manual add-on with evidence of active development in 2026. The Plasticity route gives clean quads only where the NURBS model is built from untrimmed four-sided patches. Characters and garments follow the same network-first logic, but the network comes from anatomy and seams, and the checks are pose tests rather than reflection checks.

## How to read this report: sourced facts versus proposals

This report is written to become a Claude skill named `manual-retopo`, so it favours rules, numbers, recipes and tables over narrative wherever the user asked for them. Every claim carries one of two kinds of support. **Sourced facts** have an inline citation. **Inferences and proposals** are marked **[I]**. These include thresholds, recipes I assembled from several sources, and conventions found in practitioner knowledge but not in any source fetched for this research. A skill built from this report should keep that marking, so the agent knows which numbers are measured and which are starting points to tune.

Source access shaped the evidence. **Polycount (forum and wiki), the Wayback Machine, docs.blender.org, developer.blender.org release notes, Marmoset docs and Blender Studio course pages returned 403 or refused connection** during research. As a result, Polycount content appears only as search-result snippets, labelled "(snippet)". Blender manual text was read from the RST manual bundled with the Blender MCP or from search snippets, and Blender 5.0–5.2 UI labels should be verified in the live 5.1 install. The quality-bar threads the user cares about (Kapustin 911, Kuechmeister Mini) could not be fetched, so nothing here is quoted from them. Most car tutorial transcripts come from mid-level YouTube educators. No top-tier AAA vehicle artist transcript was found. Vendor blogs (Sunstrike Studios, Tripo3d, Game-Ace, StraySpark) are cited where nothing better existed and are flagged as weaker sources.

## One workflow fits every asset: network, counts, fill, snap, relax, check

### The universal seven-step method

Every source family describes a version of the same pipeline. Practitioners call the first stage a "harness or cage of faces that captures the main form… so you can focus on the edge flow before you fill the gaps" ([Noggi](https://www.youtube.com/watch?v=sCdhkLUCV8A)), "topology islands" ([in2vert](https://www.youtube.com/watch?v=ZycsVBejZN4)), or a guide outline filled "like a jigsaw puzzle" ([designersoup](https://www.youtube.com/watch?v=cbRXVt1ZWPE)). The research literature formalises the same idea as Sketch-Retopo: sketch patch boundaries on the target, set an edge count per boundary, fill each patch with a pattern, and position the inside with Laplacian smoothing ([Takayama et al. 2013](https://kenshi84.github.io/sketch-retopo/sketch-retopo-techreport.pdf)).

| Step | What happens | Who decides | Sourced anchor |
|---|---|---|---|
| 0. Prep | Lock scale and proportion. Decimate a snapping proxy of the source and keep the full-res mesh hidden for baking. | Agent | Decimate ratio 0.1, ~2M → ~300k ([in2vert](https://www.youtube.com/watch?v=ZycsVBejZN4)); 0.1–0.3 ([michael-vl wiki](https://michael-vl.github.io/learning-wiki/blender/topology/)) |
| 1. Design lines | Extract or draw candidate feature lines. Rank them and approve the network. | Agent/human (scripts suggest) | Edge outline as "3D blueprint" ([80.lv Miklas](https://80.lv/articles/vehicle-production-for-games)) |
| 2. Patch layout | Split the network at nodes into patches, preferring 4-sided ones. Plan where the poles go. | Agent | Plan poles where major flows intersect ([3D Artist's Handbook](https://sidney-eliot.github.io/3d-artists-handbook/theory/topology-and-retopology)) |
| 3. Edge counts | One integer per boundary segment. Every patch sum must be even, opposite sides should match, and counts should be close to length ÷ target edge length. | Solver, agent overrides | Parity law ([Takayama 2014](https://cims.nyu.edu/gcl/papers/pattern-based-quadrangulation.pdf)) |
| 4. Fill | Grid/Coons fill for matched 4-sided patches. Pattern fill for mismatched or 3-, 5- and 6-sided ones. | Script / Grid Fill | [Sketch-Retopo](https://kenshi84.github.io/sketch-retopo/sketch-retopo-techreport.pdf), [Grid Fill source](https://raw.githubusercontent.com/blender/blender/main/source/blender/bmesh/operators/bmo_fill_grid.cc) |
| 5. Snap + relax | Project to the source, relax tangentially with borders sliding on their curves, then re-project. Repeat. | Script / RetopoFlow Relax | Boundary "Slide" ([Orange Turbine](https://www.youtube.com/watch?v=4k3E6feVfoI)) |
| 6. Check | Run the metrics plus the visual checks (matcap/zebra for hard surface, pose tests for deforming meshes). Fix or re-plan the network. | Agent | See the quality-gates section |

### Patch and pole rules (sourced core)

The rules below hold for every asset type and should be the skill's non-negotiables.

**Parity.** "It is impossible to quadrangulate the input if the sum of the provided numbers of edge subdivisions is odd": 4F = E_b + 2E_i, so E_b must be even ([Takayama 2014](https://cims.nyu.edu/gcl/papers/pattern-based-quadrangulation.pdf)).

**N-sided patches.** Any counts are fillable for 2 ≤ N ≤ 6 with the minimum number of irregular vertices, and the pole count is fixed per pattern ([Takayama 2014](https://cims.nyu.edu/gcl/papers/pattern-based-quadrangulation.pdf); [Sketch-Retopo](https://kenshi84.github.io/sketch-retopo/sketch-retopo-techreport.pdf)). Padding, meaning extra loops parallel to a side, moves the poles without changing how many there are. This is how an agent pushes a pole off a highlight line.

**Grid Fill** needs matching opposite counts: "results are most predictable when each pair of opposing sides has the same number of vertices" ([Blender manual 4.1](https://docs.blender.org/manual/en/4.1/modeling/meshes/editing/face/grid_fill.html)). Count before filling, select from one corner and finish on another, and if it errors, end on a different vertex or fill a separated duplicate ([designersoup](https://www.youtube.com/watch?v=cbRXVt1ZWPE)).

**Where flow can end.** "Only triangles can end an edge flow; four-sided faces can only redirect" ([Noggi](https://www.youtube.com/watch?v=sCdhkLUCV8A)). In an all-quad mesh, flow ends at a 3/5-pole pair.

**Poles** are fine at valence 3 and 5. Avoid valence 6 and above. "Hide poles in flat or low-curvature areas" and "never put a pole on a deformation line" ([michael-vl wiki](https://michael-vl.github.io/learning-wiki/blender/topology/)). On car bodies, "keep poles sparse and parked in flat or hidden areas, not mid-panel" ([Sunstrike Studios](https://sunstrikestudios.com/en/blog/car_modeling_for_games/), vendor). Poles are routing tools: "using a valence 5 vertex to expand 3 edge loops into 5" ([Pixar OpenSubdiv notes, snippet](https://graphics.pixar.com/opensubdiv/docs/mod_notes.html)). A 5+ pole under smooth shading causes dark spots and pinching, and a ring of support loops fixes it ([Polycount snippet](https://polycount.com/discussion/comment/2807990)).

**Spacing.** "Evenly space edge loops and try to keep every quad the same size" ([3D Artist's Handbook](https://sidney-eliot.github.io/3d-artists-handbook/theory/topology-and-retopology)). "Abrupt changes in segment spacing will often produce pinching and stretching artifacts" ([Polycount snippet](https://polycount.com/discussion/comment/2807767)).

**Intersections.** "Matching the number of segments in the intersecting shapes helps provide a relatively consistent path for the adjacent edge loops" ([Polycount snippet](https://polycount.com/discussion/comment/2779584)).

**Containment.** Localise detail by splitting faces instead of running full loops ([On Mars 3D](https://www.youtube.com/watch?v=wRPtxydqDuE)), and contain detail loops so a feature's density "stays in this area" ([CG Cookie](https://www.youtube.com/watch?v=YGP1V9Z4Wv0)).

**Reduction patterns.** Even circle counts (6, 8, 10) keep loop cuts possible. The 4-to-2 reduction joins islands, for example 4 fingers × 8 = 32 edges into an 18-edge hand cylinder ([in2vert](https://www.youtube.com/watch?v=ZycsVBejZN4)). 2 → 4 inset-style splits double density locally ([Thomas Potter](https://www.youtube.com/watch?v=VwNUMIrFCEA)).

**Economy.** "Make sure it has a purpose, otherwise you don't need it" ([80.lv, 1316 Digital](https://80.lv/articles/modeling-vehicles-for-aaa-games)). "Start with as little quads as possible" ([in2vert](https://www.youtube.com/watch?v=ZycsVBejZN4)).

### Density versus curvature (proposal)

No fetched source gives a numeric curvature-to-density rule, so the following rules are **[I]** starting points. Set a target edge length h per asset from the budget: total surface area ÷ target quad count, then take the square root. Then scale h locally. Use **h × 0.5–0.7** where the radius of curvature is under about 3h (arches, lamp surrounds, tight fillets). Use **h × 1.5–2** on near-flat panels (door skin, roof centre). On a curve, use **at least 4 segments per 90° of arc** for a silhouette edge seen up close and 2–3 per 90° for interior soft transitions. Adjacent edge-length ratios inside a patch stay **≤ 1.5–2×** ([creative note heuristic H11, unsourced]). Every density change goes through an explicit 2→1 / 3→1 transition or a 3/5-pole pair placed in a flat, low-visibility area, never at a shut line or on a highlight ridge.

## Cars: a 25–40k-tri body carried by two or three identity lines

### Budgets put a 25–40k body at GTA V's L0 low end

The only official per-LOD vehicle triangle counts found come from the GTA V modding community.

| Source | L0 / LOD0 | Lower LODs | Notes |
|---|---|---|---|
| GTA V stock R* cars ([Modding Forum](https://www.modding-forum.com/guide/1-lod-models/)) | 60–120k | L1 20–30k @15 m, L2 10–15k @30 m, L3 5–10k @60–70 m, L4 0.5–1k @120–140 m | Mods: L0 100–150k, L1 30–40k; build L4 fresh |
| Forza Motorsport 3 ([Polycount snippet](https://polycount.com/discussion/comment/2812281), unverified) | ~172.8k | LOD1 ~45k, LOD2 ~21.8k … LOD5 ~2.6k; cockpit ~80k | Community figures |
| Forza Motorsport 4 ([Guinness](https://www.guinnessworldrecords.com/world-records/99099-most-polygons-per-car-in-a-racing-videogame)) | 800k polygons | — | Photo/showroom class |
| BeamNG ([docs](https://documentation.beamng.com/modding/vehicle/vehicle_modeling/)) | Vivace = reference, Scintilla = upper limit | Each LOD ≈ half the polys and materials | Underbody ≈ half the body texel density |
| Vendor ranges ([Sunstrike](https://sunstrikestudios.com/en/blog/car_modeling_for_games/)) | Open-world hero 40–80k; sim hero 80–200k; traffic 5–25k | — | Weak source |

**[I]** A 25–40k-tri body plus wheels (~1.5–2k tris per wheel per a [commercial pack](https://ryanreid.artstation.com/store/A8ab/car-wheel-pack-01-ar-vr-highpoly-low-poly-3d-model)) and an interior gives roughly 50–70k total. That is GTA-L0-low to mid, a sound UE5 indie hero budget. Use a 3–4 step LOD chain at about 50% per step (the BeamNG rule) plus a single-material proxy at the end, the approach Turn 10 uses with Simplygon ([Microsoft Developer](https://developer.microsoft.com/en-us/games/articles/2025/12/level-of-detail-vehicle-models-simplygon/)). Turn 10 also weights LOD detail toward the rear of the car, raises shading importance on glossy paint and chrome, and switches LODs sooner for fast cars ([same](https://developer.microsoft.com/en-us/games/articles/2025/12/level-of-detail-vehicle-models-simplygon/)). Big triangle jumps between LODs cause popping ([Modding Forum](https://www.modding-forum.com/guide/11-common-issues-with-vehicle-mods-and-their-solutions/)). The user's own standard of a **door around 500 quads** (project memory) fits this budget.

### Work order for a car body

Pros start from proportion. 1316 Digital works from vehicle dimensions to a proxy box, then wheel cylinders, then a camera match. When building over CAD they "start at the wheel arch area, block in a basic shape covering the reference, refine, then make the body cuts" ([80.lv](https://80.lv/articles/modeling-vehicles-for-aaa-games)). Miklas starts "with an edge outline that works as a 3D blueprint" and plans topology "before moving to surfaces creation" ([80.lv](https://80.lv/articles/vehicle-production-for-games)). A Polycount reply says to build the body as one piece, then cut panel gaps and add support so reflections flow from panel to panel ([snippet](https://polycount.com/discussion/222893/car-modelling-workflow)). On Mars 3D: "The last thing you want to do is start paneling when your form still needs work" ([h8E61oq6CGU](https://www.youtube.com/watch?v=h8E61oq6CGU)).

**Recipe C1: car body retopo over a clean sculpt or reference mesh [I, assembled from the sources above].**

1. Lock scale, wheelbase, track and wheel centres. Put wheels in as cylinders. Run a silhouette check against the blueprint and photos before any loop goes down. A proportion error cannot be fixed with good edge flow.
2. Draw the **Tier-1 and Tier-2 lines** as curves on the sculpt: silhouette, wheel arches, shoulder/character line, beltline/DLO, and the main shut lines (door, bonnet, boot, bumper splits). Lamp outlines are Tier 3.
3. Solo each line and check it in side, top and front views. Compare "three to five vertices in the locality" for any vertex that is "wildly out of place" ([AFL Auto Blendz](https://www.youtube.com/watch?v=YMRmhUC4JKY)). Solo with Ctrl+Shift-select, then Shift+H ([designersoup](https://www.youtube.com/watch?v=cbRXVt1ZWPE)).
4. Build each wheel arch as its own concentric ring of loops ([BlenderArtists snippet](https://blenderartists.org/t/focus-on-my-topology-and-reflections-as-this-is-my-first-time/697572)). Use a guide circle (Monarco uses **18 verts** for a subD cage, [wh7LV-f8d3I](https://www.youtube.com/watch?v=wh7LV-f8d3I)) or an inset with Boundary off ([Imphenzia](https://www.youtube.com/watch?v=AL_CQNHoWe0)). Accept and minimise the stretched quads where the arch meets the grid ([Kevin Gallant](https://www.youtube.com/watch?v=A1W6jFOhOrQ)).
5. Assign edge counts to the network. Shut lines run along existing loops, so the door, fender and quarter edges line up across the gap **[I]**.
6. Fill patches, starting at the arches and working outward. Bodyside loops run **parallel to the dominant highlight**, which is mostly lengthwise because the horizon reflection runs along the car **[I]**.
7. Relax, then run a reflection check on the **joined shell** with a stripe/chrome matcap from at least three angles.
8. Only now split into panels, add turn-ins, and add support loops or hard edges (recipes G1–G3).
9. Check in ortho as well as perspective: "it can look fine in perspective but be a mess in ortho" ([80.lv](https://80.lv/articles/modeling-vehicles-for-aaa-games)).

### Pole placement on a car body

Sourced: poles go in flat or hidden areas, not mid-panel ([Sunstrike](https://sunstrikestudios.com/en/blog/car_modeling_for_games/)), and not "right on the edge", where they "don't subdivide well" ([AI Art Pipeline](https://www.youtube.com/watch?v=kn1PiUA360k)). Five-sided n-gons "can be useful… when used properly" to converge flow near arches ([BlenderArtists snippet](https://blenderartists.org/t/focus-on-my-topology-and-reflections-as-this-is-my-first-time/697572)). Kroma's studies keep a strip of edges around lights and arches to hold flow ([Polycount snippet](https://polycount.com/discussion/184375/)).

**[I]** Allowed pole sites: panel corners, inside shut-line turn-ins, under bumpers and sills, flat door centres away from the shoulder highlight, and where a Tier-2 line dies out. Forbidden sites: bonnet and roof crowns, fender shoulders, on any Tier-1/2 loop, and inside the arch ring.

### Panel gaps: three recipes, by pipeline

The sources agree that hero cars have real gaps: separate panels, a turn-in, and a chamfered lip "to catch a stamped-panel highlight" ([Sunstrike](https://sunstrikestudios.com/en/blog/car_modeling_for_games/)). Gap interiors are painted matte black or body colour rather than modelled densely (same source). For a mid-poly game mesh, 1316 Digital says: "for exterior body cuts, remove supporting edges, then use smoothing groups to get the same result" ([80.lv](https://80.lv/articles/modeling-vehicles-for-aaa-games)).

**G1: subD / high-poly gap (On Mars 3D, Maya cm, his own habit) ([h8E61oq6CGU](https://www.youtube.com/watch?v=h8E61oq6CGU)).**
1. Get the form "nearly final" first.
2. Route the line along existing edges and keep body lines undisturbed.
3. Duplicate the mesh before bevelling.
4. Holding bevel about **1 cm, 2 segments**, then clean the T-junctions.
5. Bevel the centre edge about **0.18 cm, 2 segments**, extrude it inward about 0.5, and extract.
6. Real gap widths: about **0.18 cm** for tight gaps and **0.45 cm** for large ones.
7. Pass when the highlight "carries over smoothly on the body lines and over the body gaps".

**G2: modifier, non-destructive gap.** Mark gap edges sharp (or bevel weight 1.0), then Edge Split (Edge Angle off), Solidify with Only Rim / Fill Rim, then Bevel (angle limit), plus Smooth by Angle around 30° ([Jason Clarke](https://www.youtube.com/watch?v=dzlRNjsJS6g); [David M. Kelly](https://davidmkelly.com/blender-non-destructive-panel-lines/)). Only Rim cut a test from about 8.5k to about 4k tris ([Jason Clarke](https://www.youtube.com/watch?v=dzlRNjsJS6g)). A Smooth modifier after Edge Split sets the gap width through its Factor ([David M. Kelly](https://davidmkelly.com/blender-non-destructive-panel-lines/)). The Panel Cutter add-on warns that cuts one polygon apart misbehave, so **keep at least two face rows between neighbouring cuts** (search result).

**G3: mid-poly with normal transfer (Brickolo_, on-screen text) ([eK68IsvDL3c](https://www.youtube.com/watch?v=eK68IsvDL3c)).** Use Solidify + Bevel for the gaps on a backup copy, then Weighted Normal. To fix harsh shading next to the gap, transfer normals from the **original un-gapped smooth shell** with Data Transfer limited to a vertex group of the gap-adjacent verts. The result has "no added topo". **[I]** This is the best fit for a 25–40k body. Keep the joined shell as the normal source, since it already passed the reflection check.

**Gap numbers.** BeamNG spaces detached panel verts about **6.35 mm** apart ([BeamNG docs](https://documentation.beamng.com/modding/vehicle/vehicle_modeling/), search summary). On Mars gives real-car gaps of 1.8–4.5 mm. **[I]** Default to 3–5 mm gaps at real scale and a turn-in depth of 5–10 mm (unsourced). Each panel edge adds about 2–3 edge rows: lip chamfer, turn-in face, and optional flange. Inner and outer panels that sit close together need matching topology, or inner polygons poke through on deformation ([BeamNG wiki](https://wiki.beamng.com/Modeling_and_Texturing_Guide)). Keep **normal maps off large paint panels** because they cause reflection artifacts, and use them only for small details ([BeamNG docs](https://documentation.beamng.com/modding/vehicle/vehicle_modeling/)). The alternative is to skip modelled gaps on subD concept cars and use a displacement or normal map ([AI Art Pipeline](https://www.youtube.com/watch?v=kn1PiUA360k)).

### Separate parts

| Part | Sourced rule | Proposal [I] |
|---|---|---|
| Wheels | Rim, tyre, disc, caliper and cap as separate meshes, pivots on the axle; lower wheel tris per LOD; collapse tread to normal map at distance ([Sunstrike](https://sunstrikestudios.com/en/blog/car_modeling_for_games/); [BeamNG](https://documentation.beamng.com/modding/vehicle/vehicle_modeling/)). Side counts in multiples of 4 ([Steam guide](https://steamcommunity.com/sharedfiles/filedetails/?id=845702749)). Model one spoke segment and instance it radially; use a plain circle for the back of the disc ([AI Art Pipeline](https://www.youtube.com/watch?v=kn1PiUA360k)) | 24–32 sides for a hero tyre/rim, about 1.5–2k tris per wheel; wheels as instances sharing UVs (project memory) |
| Lamps | Split by material ([BeamNG](https://documentation.beamng.com/modding/vehicle/vehicle_modeling/)); ring: extrude, scale in, extrude back ([Monarco](https://www.youtube.com/watch?v=wh7LV-f8d3I)); black "light blocker" boxes behind openings; leave "a little tiny gap" between lamp and body ([AI Art Pipeline](https://www.youtube.com/watch?v=kn1PiUA360k)) | Lamp-opening ring count matched to the surrounding body loops |
| Glass | Has thickness; "most glass can be opaque with fresnel" ([Sunstrike](https://sunstrikestudios.com/en/blog/car_modeling_for_games/)) | DLO outline as one closed loop on the body |
| Grilles | Arrays with constant offset ([AI Art Pipeline](https://www.youtube.com/watch?v=kn1PiUA360k)) | Frame in mesh, fine mesh as alpha/normal |
| Small items | Wipers, washers and bolts suggested "with a few polygons rather than omitted" ([80.lv Miklas](https://80.lv/articles/vehicle-production-for-games)); badges as vectors ([80.lv 1316](https://80.lv/articles/modeling-vehicles-for-aaa-games)) | Handles and mirrors as separate floaters, added after the body (On Mars mistake #5, [wRPtxydqDuE](https://www.youtube.com/watch?v=wRPtxydqDuE)) |
| Interior | Detail only what cameras, including replay cameras, see ([80.lv 1316](https://80.lv/articles/modeling-vehicles-for-aaa-games)) | — |

For shading after export, auto-smooth at roughly 45–60° fixes most problems on car meshes ([BeamNG](https://documentation.beamng.com/modding/vehicle/vehicle_modeling/)). Miklas stresses surface continuity "in smoothed normals workflow (mid poly)" ([80.lv](https://80.lv/articles/vehicle-production-for-games)). **[I]** In Blender that means a Weighted Normal modifier (Face Area, Keep Sharp), so the big flat panels keep flat normals and the small chamfer faces take the bend.

## Blender 5.1: Face Project snapping, a Shrinkwrap safety net, and few add-ons

### Native setup

| Setting | Value | Source / status |
|---|---|---|
| Objects | Retopo mesh and reference as **separate objects**; reference unselectable; snapping "Exclude Non-Selectable" | [Orange Turbine RF4 setup](https://www.youtube.com/watch?v=Ds5Soybs610) |
| Snap Target for Individual Elements | **Face Project** for visible surfaces; **Face Nearest** for occluded or inner surfaces (arch liners, door shuts) | [Manual 5.3 Snapping (snippet)](https://docs.blender.org/manual/en/5.3/editors/3dview/controls/snapping.html); the 4.0 rename replaced "Project Individual Elements" ([4.0 notes, snippet](https://developer.blender.org/docs/release_notes/4.0/modeling/)) |
| Snap Base | Closest; snapping popover has Base / Target / Target for Individual Elements since 4.2 | [salivity (secondary)](https://salivity.github.io/blender/article/manual-retopology-and-snapping-settings-in-blender) |
| Snap to Same Target | ON (stops jumping to other overlapping meshes) | [Manual 5.3 (snippet)](https://docs.blender.org/manual/en/5.3/editors/3dview/controls/snapping.html) |
| Backface Culling | ON, so nothing snaps to the far side of a thin panel | [I] |
| Overlay | **Retopology** ON (since 3.5), small Offset; avoid X-Ray clutter | [PR #104599](https://projects.blender.org/blender/blender/pulls/104599) |
| Modifier stack | Mirror (Clipping + Merge ON) → Shrinkwrap (Above Surface or Nearest Surface Point, small offset, **On Cage + Edit Mode** ON) → optional Subdivision last for preview | Shrinkwrap safety net ([SavedPixel](https://savedpixel.com/blog/blender-retopology-complete-guide/)); Above Surface + On Cage ([Ryan King Art](https://www.youtube.com/watch?v=1myOZaxtHes)); offset value is [I]: ~0.5–2 mm at car scale |
| Mirror care | Hide the Mirror modifier when working away from the centre; all centre verts exactly at X = 0 | [Ryan King Art](https://www.youtube.com/watch?v=1myOZaxtHes); [Steam guide](https://steamcommunity.com/sharedfiles/filedetails/?id=845702749) |
| Relax | 5.1: Smooth Vertices or the **LoopTools extension** (Space first, then Relax, sparingly). 5.2 has native To Circle / Space / Flatten; 5.3 has native Relax / Curve / Gstretch; `hasattr(bpy.ops.mesh,"circularize")` is False on 5.1 | [designersoup](https://www.youtube.com/watch?v=cbRXVt1ZWPE); [5.2 notes](https://developer.blender.org/docs/release_notes/5.2/modeling/); user skill note `.claude/skills/blender/references/modeling.md` |
| Smoothing gotcha | Smoothing operators act *before* the modifier, so **apply and re-add the Shrinkwrap before Space/Smooth** | [in2vert](https://www.youtube.com/watch?v=ZycsVBejZN4) |
| Face creation | Use J (connect vertex path), not F, to split a face; keep the Face Orientation overlay on | [designersoup](https://www.youtube.com/watch?v=cbRXVt1ZWPE) |
| Backup | Hidden backup collection; apply Mirror + Shrinkwrap at the end | [Ryan King Art](https://www.youtube.com/watch?v=1myOZaxtHes) |

**[I]** If Subdivision is used as a preview, add a second Shrinkwrap after it to see the smoothed result on the surface. Snapping-proxy targets are 200–500k tris for 0.5–2M references (common practice, not benchmarked).

### Add-on landscape (December 2026)

| Tool | Role | Status / price | Verdict [I] |
|---|---|---|---|
| **RetopoFlow 4** | Full manual suite: Contours, PolyStrips, Strokes, **Patches** (restored in 4.2.0, Sep 2026), Relax/Tweak with boundary Slide, Straighten-only relax, experimental CAD snapping | v4.2.2 (Nov 2026), Blender 4.2–5.2, **$59.99** on [Superhive](https://superhivemarket.com/products/retopoflow/versions) ($86 reported at launch by [CG Channel](https://www.cgchannel.com/2026/04/orange-turbine-releases-retopoflow-4-for-blender/)) | Main paid manual tool. For long car panels use Relax with Boundary = Slide ([Thura Thein Tin](https://www.youtube.com/watch?v=QBUz4bFk-a8)) and Straighten Edges only ([Orange Turbine](https://www.youtube.com/watch?v=4k3E6feVfoI)) |
| SpeedRetopo | Setup and pie-menu helper, "still fully manual" | ~$10; builds for 5.0–5.2 ([Blender Market](https://blendermarket.com/products/speedretopo); [ArtStation](https://www.artstation.com/marketplace/p/zdoaL/speedretopo)) | Convenience only |
| PolyQuilt (fork) | Free quad-drawing tool | v1.45.6, 4.2+ ([extensions](https://extensions.blender.org/add-ons/polyquilt-fork/)); no explicit 5.x statement | Free fallback |
| QRemeshify | Auto (QuadWild + Bi-MDF), guided by seams/sharps/material/face-set boundaries | Free / $7, 4.2+ ([GitHub](https://github.com/ksami/QRemeshify)); guide tracking reported broken in some versions ([BlenderArtists](https://blenderartists.org/t/qremeshify-auto-retopologizer/1554819)) | **Flow guide only**: read its loops, then rebuild by hand |
| Quad Remesher | Auto (ZRemesher engine) | $109.90 ([Gachoki](https://gachoki.com/best-blender-addons-for-retopology/)) | Flow guide; CAD → SubD route |
| QuadGuide | Paid, draw loops/curves the remesher follows | Closed source ([BlenderArtists](https://blenderartists.org/t/quadguide-quad-remesher-where-you-draw-the-edge-loops/1656365.md)) | Closest commercial match to the network idea; untested |
| Hardcraft / PatchGAP | CAD/Plasticity faces → patch meshes | Hardcraft free alpha, Blender 5.0+; PatchGAP Gumroad, Blender 5.2 ([80.lv](https://80.lv/articles/try-this-free-cad-data-retopology-tool-for-blender)) | Use for the Plasticity route |

Out of date: RetopoFlow 3.x, tutorials that mention the "Project Individual Elements" checkbox (pre-4.0 UI), and "Auto Smooth" (Smooth by Angle modifier since 4.1, per the [manual](https://docs.blender.org/manual/en/latest/modeling/modifiers/normals/smooth_by_angle.html)). The user's memory note applies to auto-remeshers: **remesh connected meshes whole, with material or face-set guides**, because per-patch remeshes leave seams.

### The Plasticity route: clean quads only from untrimmed four-sided patches

Plasticity's OBJ export offers **Tris / Quads (quads and triangles) / Ngons**. Density is the one setting that drives the others. Raise **Min Width** to stop tiny polygons crowding small fillets, and lower **Max Width** for more uniform sizes. Face Plane Tolerance is 0.01 for low poly and 0.0001 for high poly. Angle tolerance is 0.35 rad for low and 0.15 for high. **Plane Angle** is "useful for getting more quadrangles", and **Simplify Radial Surfaces** aligns cylinders for predictable flow ([Plasticity manual](https://doc.plasticity.xyz/plasticity-essentials/export-obj)). The output is per-face tessellation, "quads though with some triangles". CAD topology "is not a game low" ([Polycount AAA breakdown, via user skill note](https://polycount.com/discussion/237029/breakdown-of-the-aaa-pipeline-for-game-ready-realistic-hero-props)).

Project measurements from the user's plasticity skill notes (`bridge-protocol.md`): bridge Refacet NGON 0.01/0.35 gave about **80% quads** (371k bridge tris → 49k faces). BEAUTY triangulation of ngons created edges with more than two faces on thin parts, and **EAR_CLIP fixed it**. Refacet and Live Link overwrite UVs, seams, sharps and custom normals, so **stop Live Link and duplicate before UV work**. Community notes collected in the same skill: use Ngons for hard surface about 98% of the time and triangulate before export. The editable-quads preset is Quads, tolerance 0.04–0.07, Max Width ~0.15, density 1. Ngon OBJ can leave T-junctions along shared cylinder edges. CAD → SubD goes through Quad Remesher with adaptive size high, target ≈ original face count, and normal splitting on.

**Recipe P1 [I].**
1. Model the car body in Plasticity as **untrimmed four-sided patches** (xNURBS quad-sided, lofts) whose boundaries *are* the curve network. Untrimmed quad patches tessellate into near-regular grids, while trims make fans and triangles.
2. Export Quads with Plane Angle and Simplify Radial on.
3. In Blender, use Hardcraft or PatchGAP, or treat each CAD face as a patch boundary and re-fill it with the fill script at the solved edge counts.
4. Treat trimmed areas (fillet ends, three-way fillet corners) as manual-retopo zones.

**When Plasticity output beats manual retopo:** static props and crisp car sub-parts. Bake the high from a Tris export and build the low from a coarse Ngon export + Limited Dissolve + hand fixes. **When it does not:** deforming parts, SubD-ready cages, or any surface held to the patch-network look standard. Then use the Plasticity mesh as the reference and retopo by hand over it. PolySplines (26.1) goes the other way, from a quad SubD cage to G2 NURBS. It needs a quad-only mesh with the SubD modifier last (user skill notes).

## Scripting the mechanical half: seven algorithms in bmesh and numpy

The scripts must never decide the layout. They suggest lines, solve counts, fill, snap, relax and score. Hand candidate lines to the agent as curve objects or edge attributes, never as final boundaries **[I]**.

### A1. Feature-line extraction

True ridge/valley lines use "first- and second-order curvature derivatives" ([Ohtake et al. 2004](https://pure.mpg.de/pubman/item/item_1329814_3/component/file_3583968/sig04obs.pdf)). That makes them third-order and "very susceptible to noise" ([survey, arXiv 1501.03605](https://arxiv.org/pdf/1501.03605)), so they are a poor first tool for sculpts. libigl gives `v1, v2, k1, k2 = igl.principal_curvature(v, f)` by quadric fitting ([libigl tutorial](https://libigl.github.io/libigl-python-bindings/tut-chapter1)) but has no ridge extractor ([Bushite repo](https://github.com/Bushite/Smooth-Feature-Lines-Extraction)). QuadWild's feature input is a plain dihedral-angle threshold plus border edges ([QuadWild README](https://www.github.com/nicopietroni/quadwild)).

**[I] Pipeline:**
1. Smooth or decimate a copy, with the smoothing scale about half the narrowest groove width, or the groove disappears.
2. Compute per-vertex k1/k2 with libigl, or a numpy 2-ring quadric fit.
3. Mark valleys where k_min < −T and ridges where k_max > T.
4. Thin each band to a centre line with non-maximum suppression along the k1 direction (Canny-like).
5. Drop fragments by length or integrated curvature.
6. Add dihedral creases (`e.calc_face_angle()` > 25–40°) where the sculpt has real hard edges.

A shut-line groove shows up as a valley flanked by two ridges. The valley centre is the patch boundary and the two ridges are the lip/support loops. libigl installing into Blender 5.1's Python is untested.

### A2. Patch extraction from the approved network [I]

1. Split curves at intersections to get graph nodes.
2. Trace faces by taking "next edge counter-clockwise around the node", using the surface normal at the node as up (half-edge face tracing).
3. A node is a patch corner where the turn angle is over about 30°. A smooth through-curve makes a T-junction, not a corner.
4. Each face is a patch. Record its sides as lists of segments, since a side can hold several segments at T-junctions.

### A3. Edge-count solving

Research systems pose this as T-mesh quantization ([Lyon, Campen, Kobbelt 2021](https://graphics.rwth-aachen.de/publication/03330)). Bi-MDF solves it exactly in about 0.49% of the old IQP time ([Heistermann et al. 2023](https://cgg.unibe.ch/publication/011282/); code in [quadwild-bimdf](https://github.com/cgg-bern/quadwild-bimdf)).

**[I] Formulation for a car network (a few hundred segments):**
- One integer variable n_s ≥ 1 per segment.
- Minimise Σ w_s·|n_s − L_s/h|.
- Hard constraints: Σ_{s∈∂p} n_s = 2k_p for every patch. For regular 4-sided patches, Σbottom = Σtop and Σleft = Σright.
- Optional constraints: agent-pinned counts (for example the arch ring) and mirror pairing n_s = n_mirror(s).
- Solver: `scipy.optimize.milp` (HiGHS) if SciPy installs into Blender. Otherwise use a fallback: union-find over opposite-side equality classes (each class is a **quad strip, or chord**, with one count to round), then fix parity greedily by bumping the cheapest segment of each odd patch. Each bump flips parity on both adjacent patches, which makes this a T-join problem.

The chord model is the mental model to teach. Changing one count runs all the way round the strip until a pole or a non-regular patch absorbs it.

### A4. Patch filling

**Coons (Boolean sum)** for 4-sided patches, from [Wikipedia: Coons patch](https://en.wikipedia.org/wiki/Coons_patch):

`P(u,v) = (1−v)B(u) + vT(u) + (1−u)L(v) + uR(v) − [(1−u)(1−v)P00 + u(1−v)P10 + (1−u)vP01 + uvP11]`

Resample each side by arc length first. Use per-side arc-length parameters, not uniform i/n, or the interior lines kink **[I]**. Bilinear Coons is only G0 across borders, which shows as creases. Bicubic blending or the later relax step fixes that ([arXiv 2002.11212](https://arxiv.org/pdf/2002.11212)).

**Blender Grid Fill** (`bmesh.ops.grid_fill`) does a curvature-aware version. By default it maps boundary points through local triangle frames built from rail-edge normals. `use_interp_simple=True` falls back to a plain four-point blend that ignores bending ([bmo_fill_grid.cc](https://raw.githubusercontent.com/blender/blender/main/source/blender/bmesh/operators/bmo_fill_grid.cc)). Use Grid Fill whenever opposite counts match.

**Sketch-Retopo patterns** for 4-sided patches with sides B, T, R, L, ordered so that dX = B−T ≥ dY = R−L ([tech report](https://kenshi84.github.io/sketch-retopo/sketch-retopo-techreport.pdf)):

| Case | Pattern | Parameters |
|---|---|---|
| dX = dY = 0 | Regular grid | — |
| dX = dY > 0 | 1 | α = R−L−1, pX = T−1, pY = L−1 |
| dX > dY, not extreme (not B > R+T+L) | 2 | α = (B−T+R−L−2)/2, β = (B−T−R+L−2)/2, pX = T−1, pY = R−1−α |
| Extreme, dY = 0 | 3 | α = (B−T−2)/2 |
| Extreme, dY > 0 | 4 | α = R−L−1, β = (B−T−3−α)/2 |

For 3-sided patches with B ≥ R ≥ L: use pattern 1 if not extreme (B ≤ R+L). Otherwise use pattern 2 if R = L and pattern 3 if R > L. "Any variation of these parameters does not change the number of irregular vertices". Every pattern allows a single-edge side, so low game budgets still work (same source). For N = 5 or 6 (A-pillar/cowl junctions, arch-sill-bumper meets), use Takayama 2014 via ILP, or the simple **midpoint split**: N quads around one valence-N centre, with side counts made even by padding ([Takayama 2014](https://cims.nyu.edu/gcl/papers/pattern-based-quadrangulation.pdf); split method [I]). There is also a closed-form N-sided alternative ([arXiv 2101.11569](https://arxiv.org/pdf/2101.11569), not read). **[I]** A Python port of the 3/4-sided patterns plus padding is about 300–500 lines.

Interior positions come from uniform Laplacian with the boundary fixed, argmin Σ‖v_i − v_j‖² ([Takayama 2014](https://cims.nyu.edu/gcl/papers/pattern-based-quadrangulation.pdf)). At about 500 quads per door, a few hundred Jacobi iterations in numpy are enough **[I]**.

### A5. Snap and relax loop [I, BVHTree API unverified on 5.1]

1. Build `BVHTree.FromObject(src, depsgraph)` in the source's local space.
2. For each free vertex: L = centroid(neighbours) − v; L_t = L − (L·n)n; v += 0.5·L_t. Use edge-length-weighted centroids. Cotangent weights do not apply to quads.
3. Project with `tree.find_nearest(co, 2h)`. Reject hits where the hit normal · vertex normal < 0.5, which stops jumps across a shut line or through a thin panel. Ray-cast along ±n first and fall back to nearest.
4. Boundary and feature vertices keep a parameter t on their curve. Re-sample them by arc length (cumulative lengths → `np.interp`), then project. Corners stay fixed.
5. Repeat 5–20 times.

Native stand-ins: Shrinkwrap with a vertex group excluding pinned vertices, `vertices_smooth`, and LoopTools Space/Relax.

### A6. Metrics

Verdict (Sandia SAND2007-1751) is the reference for quad metric definitions ([Verdict report](https://core.ac.uk/download/71305655.pdf)). Formulas below are **[I]**, to be checked against Verdict.

| Metric | Computation | Proposed flag |
|---|---|---|
| Scaled Jacobian | min over corners of (e_prev × e_next)·n / (\|e_prev\|\|e_next\|) | ≤ 0 = inverted (fail); < 0.5 on paint = review |
| Corner-angle deviation | max \|θ − 90°\| per quad; report mean and p95 | p95 > 35° on body panels |
| Edge ratio | longest / shortest edge | > 3 on curved panels; slivers > 10–20 anywhere smooth-shaded |
| Adjacent spacing | ratio of neighbouring parallel edge lengths | > 1.5–2× inside a patch |
| Valence | interior verts with valence ≠ 4, with positions | any on a Tier-1/2 loop or highlight ridge; any valence ≥ 6 |
| Fidelity | BVHTree distance retopo → source (max = one-sided Hausdorff, RMS); two-sided needs reverse samples; measure after SubD if it ships as SubD | max relative to bbox diagonal; feeds cage distance |
| Flow alignment | angle between edge and nearer principal direction, weighted by \|k1 − k2\| | high weighted mean on curved regions |
| Normal deviation | per-loop angle between split normal and face normal on large faces | > 2–5° on large flats predicts gradients |
| Cylinder roundness | radial deviation of ring verts from best-fit circle | visible wobble |
| Seam/sharp | set(sharp edges) − set(UV seams) | must be empty |
| Texel density | sqrt(UV area × res² / 3D area) per face; max/min spread per material | underbody ~0.5× body ([BeamNG](https://documentation.beamng.com/modding/vehicle/vehicle_modeling/)) |
| Hygiene | non-manifold, loose, zero-area, doubles, n-gons in export, tri count vs budget | 0 / 0 / 0 / 0 / 0 / within budget |

None of these thresholds is published. Calibrate them against reference meshes such as the user's Kapustin/Kuechmeister bar ([hard-surface QA note](https://sidney-eliot.github.io/3d-artists-handbook/texturing/baking-and-texturing-prep) and the algorithms note record the same gap).

### A7. Why not just use an auto-remesher with guides

None of the open-source field-aligned remeshers treats an arbitrary curve network as a hard constraint. QuadWild and QRemeshify take sharp, seam and border edges as features ([QRemeshify](https://github.com/ksami/QRemeshify)). Houdini Quad Remesh guides "currently act as a soft constraint" ([SideFX forum](https://www.sidefx.com/forum/post/406891)). Rhino QuadRemesh guide curves only "try to" place loops ([Rhino 8 docs](https://docs.mcneel.com/rhino/8/help/en-us/commands/quadremesh.htm)). pyQuadriFlow pip-installs with sharp and boundary flags ([PyPI](https://pypi.org/project/pyquadriflow/)). **[I]** To make a remesher respect the network, cut the source along the network and mark those edges sharp or seam on the **whole** mesh, accepting that its counts will not match the A3 solution. Houdini adds no hard-constraint capability over Blender.

## Props, characters and garments reuse the method with different checks

### Hard-surface props: a geometry-or-bake decision for every edge

Two pipelines coexist. **Mid-poly** puts real bevels in the geometry plus face-weighted or weighted normals. Angelic calls FWN "necessary" in their UE5 mid-poly pipeline, prefers "simple bevels with more loops over supporting edges", sets bevel density by screen size, and splits UVs less ([80.lv Angelic](https://80.lv/articles/creating-assets-within-the-mid-poly-workflow-in-ue5/)). Small bevels are one segment and weighted, while "bigger, structural, silhouette-affecting bevels will not be weighted" ([Polycount snippet](https://polycount.com/discussion/238054/weighted-normals-mid-poly-workflow-clarification)). **Low + bake** puts hard edges on UV seams: "a smoothing split always needs a UV split" ([3D Artist's Handbook](https://sidney-eliot.github.io/3d-artists-handbook/texturing/baking-and-texturing-prep)). Triangulate the low yourself before baking or export ([Polycount snippet](https://polycount.com/discussion/comment/2780536)), keep floaters flush, and delete unseen faces (Handbook).

For Nanite, an Epic forum answer recommends either classic hard edges on UV seams or geometry-driven soft edges with support geometry. The latter has "the least amount of artifacting in Nanite even during LOD shifts" ([UE forum](https://forums.unrealengine.com/t/best-game-mesh-approach-for-fp-weapon-nanite-meshes/2723107)). Nanite derives tangents in the pixel shader ([Epic docs](https://dev.epicgames.com/documentation/en-us/unreal-engine/nanite-virtualized-geometry-in-unreal-engine)).

Cylinder sides are "exactly as high as it needs to be in order to eliminate a jagged look in the silhouette at the closest distance" ([Polycount snippet](https://polycount.com/discussion/comment/2698082)). Some artists double sides when diameter doubles ([snippet](https://polycount.com/discussion/comment/1986790/)). **[I]** Use multiples of 4: fasteners 6–8, medium 12–16, hero/first-person 24–32. A hole in a flat face is a multiple of 4 routed into a square border. A hole in a curved surface matches the tube's segment spacing.

Budgets: first-person weapons 5–15k up to 20–30k tris, third-person under 5k (Polycount snippets [2770354](https://polycount.com/discussion/comment/2770354), [1961628](https://polycount.com/discussion/comment/1961628)).

**Recipe H1 [I]:**
1. Silhouette pass from 3–4 ortho views and the main 3/4 view.
2. Big planes and primary curvature at the chosen side counts.
3. Decide each edge: real bevel, one-segment chamfer, or bake.
4. Route holes with matched counts.
5. Cut unseen faces.
6. Sharp/seam pass.
7. Triangulate.
8. Test bake and QA.

Put a feature in geometry if it changes the silhouette at the closest camera distance, or if its normal deviation exceeds about 45°.

### Characters and creatures: anatomy is the network, the test is a pose

For the face, use concentric eye and mouth rings, a nasolabial diagonal from nose wing to mouth corner, and a cheek loop along the zygomatic, since "its absence causes smile pinching". Poles go above and below the eye and above the mouth corners ([michael-vl wiki](https://michael-vl.github.io/learning-wiki/blender/topology/)). Blender Studio's minimum is **"at least three loops + 2 proximity loops"** for brows, eyes and mouth ([Stylized Character Workflow, snippet](https://studio.blender.org/training/stylized-character-workflow/5e5408688faf011a381510e2)). Build mouth and eyes first, then connect ([Packt](https://packtpub.com/en-bg/product/squeaky-clean-topology-in-blender-9781803244082/chapter/chapter-5-topology-on-a-humanoid-head-7/section/retopology-of-the-face-ch07lvl1sec31)).

**MetaHuman** is the AAA benchmark. Head vertices from LOD0 to LOD7: 24,000 / 12,000 / 6,000 / 2,500 / 1,300 / 560 / 270 / 130. LOD0 has 669 blendshapes and 713 joints. Body LOD0–3: 30,500 / 7,600 / 3,350 / 1,507 verts ([Epic LOD spec](https://dev.epicgames.com/documentation/en-us/metahuman/platform-support-and-lod-specifications-for-metahumans)). MetaHuman topology is shared and fixed, meant to be conformed to ([UE forum](https://forums.unrealengine.com/t/meta-humans-topology/225304)). **[I]** For a realistic human that needs facial animation, wrap the conform mesh rather than hand-lay the face. Hand-lay stylised and creature heads.

Body joints:
- Elbows and knees: at least 3 loops across the bend.
- Shoulder: a continuous deltoid loop where sleeves cut, plus a 3-pole in the armpit.
- Hip: the waist loop splits into two legs through a Y-shaped pole pair.
- Wrist and ankle: a loop where gloves or shoes separate.
(All from [michael-vl wiki](https://michael-vl.github.io/learning-wiki/blender/topology/).)
- Shoulder needs an extra loop between armpit and bicep ([Polycount snippet](https://polycount.com/discussion/comment/1210451)).
- Model in A-pose over T-pose; one extra hip loop keeps leg volume ([Thomas Potter](https://www.youtube.com/watch?v=VwNUMIrFCEA)).

The candy-wrapper twist is a linear-blend skinning artifact. Fix it in the rig, typically with two forearm twist joints ([UE forum](https://forums.unrealengine.com/t/wrist-twist-collapse-in-editor/430689.md); [Disney/phys.org](https://phys.org/news/2016-07-character-animation-technique-realistic-joints.pdf)). Topology only needs to supply evenly spaced, untwisted rings **[I]**. Creatures need scapula slide, digitigrade bend logic, and separate wing and tail chains, and should be tested with a low-angle locomotion cycle ([Tripo3d, vendor](https://www.tripo3d.ai/blog/rig-quadruped-or-non-humanoid-3d-characters-for-games)). Keep a symmetrical copy of the retopo before shrinkwrapping it to an asymmetric sculpt. Rushed retopo was the Einar project's "first big mistake" ([Blender Studio](https://studio.blender.org/training/realistic-human-research/chapter/retopology-layering); [Einar blog](https://studio.blender.org/blog/layered-sculpting-for-einar)). Aim for over 98% quads on deforming meshes ([michael-vl](https://michael-vl.github.io/learning-wiki/blender/topology/)).

**[I] Pose-test set:** arms up 180°, arms forward, arms crossed, deep squat, leg kick to 90°, wrist ±90° twist, neck ±70°, plus blink, smile and mouth open if the face is rigged. Run it in UE with linear skinning.

### Garments: seam-and-tension flow, uniform quads for simulation

Marvelous Designer exports are "densely packed, triangulated meshes with no usable edge flow" ([3D World](https://www.pressreader.com/australia/3d-world/20200908/282720524356318)). Loops follow tension, compression and pattern seams, and big size jumps between adjacent quads destabilise simulation ([Tripo3d, vendor](https://www.tripo3d.ai/blog/explore/smart-mesh-topology-for-cloth-like-surfaces)). Give low-poly clothing thickness only at the collar, cuffs and hem, and close off interiors ([Futureverse, snippet](https://docs.futureverse.com/build-an-asset/asset-creation/resource-creation/resource-creation-guidelines/modeling/topology/layered-assets-clothing-and-accessories)). Add two proximity loops where body meets clothing ([Blender Studio](https://studio.blender.org/training/realistic-human-research/chapter/retopology-layering)). In Chaos Cloth, a low-res sim mesh drives the render mesh through the proxy deformer ([Epic API](https://dev.epicgames.com/documentation/unreal-engine/API/Plugins/ChaosClothAsset/FClothGeometryTools/ApplyProxyDeformer); [UE forum](https://forums.unrealengine.com/t/cloth-asset-in-5-7/2708362.md)).

**[I]** Skinned garments copy the body's joint loops at a constant offset so weights transfer. Sim meshes are single-layer near-uniform grids, and the thick visual mesh follows the seams. Hide body faces under opaque cloth.

## The design eye: rank the lines, protect the highlight, delete the rest

Car designers work in a fixed order: proportion, then surfacing, then graphics. "Maybe just two or three lines structure the whole body, and the rest is sculpture, highlighting" (Max Missoni, Volvo; [Car Design News](https://www.cardesignnews.com/cars/car-design-essentials-part-2-muscles/499812)). "Stance and proportion are key" (Ploué, same source). Modern surfacing is "more about tension than hard crease lines" (Derek Jenkins, Lucid; [CDN](https://www.cardesignnews.com/designers/derek-jenkins-on-the-art-of-automotive-surfacingnbsp/2707455)). Shut lines are design: "door shutlines running down a bodyside are a key device that allow us to 'read' the surfacing", and "the desire to delete parting lines is natural but mistaken" ([CDN Part 3](https://www.cardesignnews.com/cars/car-design-essentials-part-3-graphics/482905)). "A lot of the power and muscularity of the car can be expressed via the wheelarches", and the arch-lip section reads as convex, blown or concave ([CDN Part 2](https://www.cardesignnews.com/cars/car-design-essentials-part-2-muscles/499812)). "The overall outline shape is still the dominant graphic element" ([CDN Part 3](https://www.cardesignnews.com/cars/car-design-essentials-part-3-graphics/482905)). Frank Stephenson's glossary supplies the working vocabulary: character line, swage, shoulder, beltline, DLO, tumblehome, haunches, light catcher, horizon line, cut line ([glossary PDF](https://swf.frankstephenson.com/video/Glossary%20of%20automotive%20terms.pdf)).

Converted into topology rules **[I]**, these become the skill's creative core:

| Rule | Statement |
|---|---|
| Line tiers | Tier 1: silhouette and wheel arches. Tier 2: the 2–3 structuring lines (shoulder/character, beltline/DLO, main shut lines). Tier 3: lamps, vents, badges. Tier 1–2 each sit on **one continuous, unbroken loop**. Tier 3 may be inset, floated, baked or textured. |
| Identity test | Delete the line. If silhouette and highlight still read, it is not identity and gets no loops or poles. |
| Crease vs tension | A crease (swage, undercut) gets a support pair or hard edge. A tension line gets **one loop on the ridge with even spacing around it**. Tight holding loops on a tension line turn it into a crease and break the design. |
| Arch first | Radial arch structure; the lip section (convex/blown/concave) must survive LODs. |
| DLO is one graphic | One closed loop, including the C-pillar kink, with enough segments to hold its subtle corner radii. |
| Highlight direction | Bodyside loops run with the horizon highlight. Poles and density changes stay off highlight ridges. |
| Readability | With shading hidden, the wireframe alone should name the shoulder, beltline, arches and DLO. |
| Economy | Fewest loops that hold silhouette and Tier 1–2; the rest goes to bake or texture. Every edge has a purpose ([80.lv 1316](https://80.lv/articles/modeling-vehicles-for-aaa-games)). |

Craft voices on camera back this up. "Think like low poly… as soon as we add a subdivision surface it relaxes everything" ([Monarco](https://www.youtube.com/watch?v=wh7LV-f8d3I)). "Grid-squarey" ([Kevin Gallant](https://www.youtube.com/watch?v=A1W6jFOhOrQ)). Edge flow "matters for the way that the light catches things", even on low poly ([designersoup](https://www.youtube.com/watch?v=cbRXVt1ZWPE)). "Since the mesh is so simple it's really easy to modify… without having too many bumps" ([AI Art Pipeline](https://www.youtube.com/watch?v=kn1PiUA360k)). Blueprints often disagree, so "decide which blueprint you want to prioritize" ([Monarco](https://www.youtube.com/watch?v=O3Bi-ObFUN8)). The user's own rule fits here: a part that disagrees with its drawing is dropped and rebuilt, not patched.

**Stylisation.** Overwatch put readability first, with "exaggerated silhouettes" ([80.lv](https://80.lv/articles/comparing-team-fortress-2-and-overwatch-art-direction); [Game Developer](https://gamedeveloper.com/art/video-defining-and-evolving-the-art-direction-of-i-overwatch-i-)). A WoW-style hand-painted car skipped high-detail work entirely ([80.lv](https://80.lv/articles/transforming-simple-cube-into-world-of-warcraft-inspired-hand-painted-car-in-blender-substance-3d)). Pixar's *Cars* treat the windshield as eyes and the front as a face whose "eyes and mouth have to work together" ([AWN](https://awn.com/animationworld/breaking-down-cars-3), summary level). **[I]** Exaggerate Tier 1–2 (bigger wheels, wider track, one bold shoulder) and delete Tier 3. Use wide bevels with few segments (2–3 segments, or 1 with weighted normals) to catch broad highlight bands. Flat panels can be single spans. Hand-painted styles need the big bevels in geometry because little gets baked. A character car's front becomes a deformation zone with face-style loops.

## Quality gates and failure modes

### Pre-flight and final checklists

**Before laying quads:**
1. Proportion and silhouette match the reference in side, front and top views.
2. The network is approved, with every line tiered.
3. Every pole site is chosen and justified ("arch flow meets sill flow").
4. Edge counts are solved: all patch sums even, chords consistent, mirror pairs equal.
5. Budget is split per part: body, wheels, glass, interior.

**Before calling a stage done** (the user's self-review rule applies: spec the stage, then measure it before presenting):
1. **Silhouette:** flat-black renders at game distance, overlaid on the reference, with deviation measured.
2. **Matcap / zebra rotation:** a glossy "Check" or stripe matcap turned through 360°, and Studio light with World Space Lighting sweeping rotation ([Blender manual: Shading](https://docs.blender.org/manual/en/latest/editors/3dview/display/shading.html); [MatCap dev docs](https://developer.blender.org/docs/features/interface/matcaps/)). The horizon and shoulder highlights must be one smooth band. "The highlight must cross gaps and body lines undisturbed" ([On Mars 3D](https://www.youtube.com/watch?v=h8E61oq6CGU)). Workbench grey shading is sometimes more trustworthy than reflections ([AI Art Pipeline](https://www.youtube.com/watch?v=kn1PiUA360k)).
3. **Solo-loop test:** each Tier 1–2 loop reads as a smooth curve in every view.
4. **Wireframe-only read** of the identity lines.
5. **Metrics table (A6)** within its thresholds.
6. **Hygiene:** Face Orientation all blue, no non-manifold edges, every sharp edge also a seam, triangulated export, tri count within budget.
7. **Deforming assets:** the pose-test set run in UE.
8. **Bake assets:** a test bake viewed under a rotating HDRI.

### Failure-mode table

| Symptom | Likely cause | Fix | Source |
|---|---|---|---|
| Wavy or wobbly reflection on a panel | Uneven spacing, stray pole, bumpy loop | Even spacing; move pole to a flat/hidden site; solo and straighten the loop; Space then Relax | [Sunstrike](https://sunstrikestudios.com/en/blog/car_modeling_for_games/); [designersoup](https://www.youtube.com/watch?v=cbRXVt1ZWPE) |
| Highlight breaks at a hole or extrusion | Edges run into the hole's corner | Add a supporting face loop around it | [On Mars 3D](https://www.youtube.com/watch?v=wRPtxydqDuE) |
| Pinch at a crease | Surfaces pinched instead of supported | A pair of support loops; no crease weights on bodywork | [Sunstrike](https://sunstrikestudios.com/en/blog/car_modeling_for_games/); [BlenderArtists](https://blenderartists.org/t/focus-on-my-topology-and-reflections-as-this-is-my-first-time/697572) |
| Over-sharp crease | Crease value too high | Reduce it or replace with real support loops | [AI Art Pipeline](https://www.youtube.com/watch?v=kn1PiUA360k) |
| Dark spot at a 5+ pole | Normal averaging across differing angles | Ring of support loops, or move the pole | [Polycount snippet](https://polycount.com/discussion/comment/2807990) |
| Gradient smear on a large flat | Fan triangles; vertex normal averaged with a 90° neighbour | Chamfer + Weighted Normal (Face Area, Keep Sharp) or Harden Normals; or sharp + UV split | [Blender manual WN](https://docs.blender.org/manual/en/latest/modeling/modifiers/normals/weighted_normal.html); table [I] |
| Harsh shading beside a panel gap | Gap split broke the smooth normals | Data Transfer normals from the un-gapped shell, limited to a vertex group | [Brickolo_](https://www.youtube.com/watch?v=eK68IsvDL3c) |
| Reflection artifacts on paint | Normal map on large body panels | Keep normal maps to small details | [BeamNG](https://documentation.beamng.com/modding/vehicle/vehicle_modeling/) |
| Inner panel pokes through | Inner and outer topology mismatched | Match topology | [BeamNG wiki](https://wiki.beamng.com/Modeling_and_Texturing_Guide) |
| Grid Fill fails or twists | Odd total count, unequal opposite sides, wrong start vertex | Fix counts (parity); start and end on corners; fill a separated duplicate | [designersoup](https://www.youtube.com/watch?v=cbRXVt1ZWPE); [Takayama](https://cims.nyu.edu/gcl/papers/pattern-based-quadrangulation.pdf) |
| Smoothing pulls verts off the surface | Smooth acts before the Shrinkwrap modifier | Apply and re-add the Shrinkwrap; or script snap → relax → re-project | [in2vert](https://www.youtube.com/watch?v=ZycsVBejZN4) |
| Verts snap to the far side of a panel or shut lip | Nearest-point snapping across thin geometry | Backface culling; Snap to Same Target; normal-dot guard in script | [Manual snippet](https://docs.blender.org/manual/en/5.3/editors/3dview/controls/snapping.html); [I] |
| Seam line in bake | Sharp edge without a UV split | Split UVs on every sharp edge | [Handbook](https://sidney-eliot.github.io/3d-artists-handbook/texturing/baking-and-texturing-prep) |
| Edges with more than two faces after triangulating Plasticity ngons | BEAUTY triangulation on thin parts | EAR_CLIP | user plasticity skill `bridge-protocol.md` |
| UVs and sharps lost after a Plasticity update | Refacet / Live Link overwrites them | Stop Live Link and duplicate before UV work | user plasticity skill `gotchas.md` |
| LOD popping | Large tri jumps; materials differ across LODs | About 50% per step; consistent materials | [Modding Forum](https://www.modding-forum.com/guide/11-common-issues-with-vehicle-mods-and-their-solutions/) |
| Smile pinch / shoulder collapse | Missing cheek loop; shoulder starved of loops | Add a zygomatic loop; add a loop between armpit and bicep | [michael-vl](https://michael-vl.github.io/learning-wiki/blender/topology/); [Polycount snippet](https://polycount.com/discussion/comment/1210451) |
| Candy-wrapper wrist | LBS volume loss | Twist joints (rig), even rings (mesh) | [UE forum](https://forums.unrealengine.com/t/wrist-twist-collapse-in-editor/430689.md) |
| Cloth jitter | Non-uniform quad sizes | Uniform sim grid; proxy deformer | [Tripo3d](https://www.tripo3d.ai/blog/explore/smart-mesh-topology-for-cloth-like-surfaces) |
| Looks fine in perspective, wrong in ortho | Perspective hides misalignment | Check every region in ortho side, top and front views | [80.lv 1316](https://80.lv/articles/modeling-vehicles-for-aaa-games); [Monarco](https://www.youtube.com/watch?v=O3Bi-ObFUN8) |

### Known gaps the skill should state plainly

No fetched source gives a numeric curvature-to-density rule, a shipped-game turn-in or flange depth in mm, a per-part triangle split (body, wheels, interior) for any shipped car, a hero tyre segment count, or published thresholds for quad metrics. Polycount wiki pages (The Pole, Face/Shoulder Topology, Face Weighted Normals) and the Kapustin and Kuechmeister threads were unreachable. The Blender 5.0–5.2 snapping and overlay UI, the BVHTree signatures on 5.1, and whether SciPy and libigl install into Blender 5.1's Python all need checking in the live install. QRemeshify's Python operator name is unknown. Check it with `dir(bpy.ops)`.

## Conclusion

The research changes what "manual" retopology should mean for this project. The hand-made part is narrower than it looks, and it matters more. Only the curve network, its tiering and the placement of each pole need taste. Everything downstream follows from that network: the parity law, chord-consistent edge counts, pattern fills with a fixed number of poles, and snap-and-relax loops. That makes an agent-plus-scripts pipeline realistic. The design-eye rules (two or three identity lines, tension versus crease, the arch first, the highlight never broken) are what decide whether the result reaches the Kapustin/Kuechmeister bar. Topology rules alone do not. The skill should therefore force a network-approval gate before any fill, and it should treat a failed reflection check as a reason to re-plan the network, not to patch vertices. This matches the user's own discard-and-rebuild rule.

Two implications are less obvious. First, Plasticity only becomes a clean quad source if the car is *modelled* as untrimmed four-sided patches whose edges are the network. The decision belongs upstream, at the CAD stage, not at export. Second, for a 25–40k-tri body the strongest gap technique is not subdivision support loops. It is the joined, reflection-approved shell kept as a normal source, with gaps cut afterwards and normals transferred back. The shell therefore stays useful after panelling as the reference for shading. The largest remaining risk is calibration: every metric threshold here is a proposal. The first job of the finished skill should be to measure a few reference-quality wireframes and replace the [I] numbers with measured ones.
