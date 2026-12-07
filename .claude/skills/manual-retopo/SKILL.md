---
name: manual-retopo
description: Use when a game asset needs hand-quality, designed topology rather than an auto-remesh - hero cars and vehicles (panel layout, shut lines, wheel arches, panel gaps, mid-poly bodies), hard-surface props, stylised or realistic characters, creatures and garments - laid over a clean sculpt, scan or CAD mesh in Blender (snapping, Shrinkwrap, Grid Fill, RetopoFlow 4, scripted patch fills) or rebuilt as quad patches from Plasticity. Also use when an auto-retopo (Quad Remesher, QRemeshify, Houdini Quad Remesh) came out wavy, spiky or melted details, when the user shows reference wireframes and asks for "clean topology", "edge flow", "like this topo", "GTA-style car topology", or asks where loops and poles should go.
---

# Manual retopo

Clean topology is **designed, not computed**. A curve network decides it: the lines that carry the
object's look, split into patches with planned poles and solved edge counts. Everything after the
network is mechanical and scriptable (fill, snap, relax, measure). An auto-remesher cannot make the
design decisions, so it is only ever a flow guide here.

This skill owns stage 2 (the retopo itself) for hand work. **game-retopo** still owns routing
(route `manual` points here), UVs, bake, LODs, collision, export and the grader. The **blender**
skill owns how to drive Blender (MCP, headless, mlib). Research behind every rule, with citations:
`reference/research-report.md` (claims marked [I] there are proposals, not sourced facts).

## The non-negotiables

1. **Compare to the source first.** Before diagnosing any flaw, render the source and the retopo
   from the same cameras (`mlib.render_views` or matched Workbench cameras). Never call a source
   "lumpy" without looking at it.
2. **No quads before the network is approved.** The network (lines + tiers + pole sites + edge
   counts) is shown to the user and signed off before any fill.
3. **Parity law.** A patch can only be all quads if the sum of its boundary edge counts is even
   (4F = Eb + 2Ei). Grid Fill also wants equal opposite sides. Count before you fill.
4. **Poles are design decisions.** Valence 3 and 5 only, placed on purpose in flat or hidden areas.
   Never on a Tier 1-2 line, a highlight ridge, a shut-line lip, an arch ring or a deformation
   line. Valence 6+ never.
5. **Small features are not traced.** Anything below roughly 3 target edge lengths across (badges,
   washers, rails, vents, grille bars, handles) is a separate floater, an inset, or bake detail.
   Tracing it at the body's density is what melts and spikes.
6. **A passing grade is not a pass.** Numbers gate; eyes decide. Every stage ends with renders the
   agent has looked at (matcap rotation, ortho views, solo loops) before it is presented.
7. **Failed reflection check = re-plan the network**, not vertex patching. Discard and rebuild a
   region that disagrees with its source or drawing.

## Workflow (every asset type)

| Step | Output | Gate |
|---|---|---|
| 0. Prep | Scale/proportions locked; snapping proxy only if the source is over ~500k tris (decimate to 200-500k), otherwise snap to the source itself; full-res source kept for bake | Silhouette overlay vs reference in side/front/top |
| 1. Design lines | Candidate curves (scripted curvature extraction or drawn), each tiered | **User sign-off** on lines + tiers |
| 2. Patch layout | Network split at nodes into patches (prefer 4-sided), pole sites marked with a reason | **User sign-off** on layout |
| 3. Edge counts | One integer per boundary segment: even patch sums, equal opposite sides, mirror pairs equal, ≈ length ÷ target edge | Solver/check passes |
| 4. Fill | Grid Fill / Coons for matched 4-sided; pattern fill for mismatched or 3/5/6-sided | Hygiene: 0 n-gons, 0 non-manifold |
| 5. Snap + relax | Project to proxy, tangential relax, borders slide on their curves, re-project; 5-20 rounds | Fidelity vs source |
| 6. Check | Metrics + visual checks (`reference/checks.md`) | Agent looks first, then **user sign-off** |
| 7. Finish | Panels split, gaps/turn-ins, support loops or hard edges, separate parts; hand off to game-retopo stage 3 | Same checks again on the finished mesh |

First proof on any new asset class: **one part end to end** (a door, a weapon receiver, a head)
before committing to the whole asset. The network is never drawn for that part alone: draw and
approve it for the whole connected region the part touches (for a door, the whole body side, so
its shut-line counts are shared with the wing and quarter), then fill, check and finish only the
proof part. Separate source objects (a door split from the body) are still one network.

## Design eye (the creative core)

Read `reference/design-eye.md` before step 1. The short version:
- **Tier the lines.** Tier 1 silhouette + wheel arches (or the creature's silhouette and main
  masses). Tier 2: the 2-3 lines that structure the form (car: shoulder/character line, beltline/DLO,
  main shut lines). Tier 3: lamps, vents, badges, detail. Tier 1-2 each ride **one continuous loop**;
  Tier 3 may be inset, floated, baked or textured.
- **Identity test.** Delete the line in your head: if silhouette and highlight still read, it gets
  no loops and no poles.
- **Crease vs tension.** A crease gets a support pair or hard edge. A tension line gets one loop on
  the ridge with even spacing around it; tight holding loops turn tension into a crease.
- **Protect the highlight.** Loops run with the dominant highlight (on a car body: lengthwise with
  the horizon reflection); poles and density changes stay off highlight ridges.
- **Economy.** Fewest loops that hold the silhouette and Tier 1-2; every edge has a job.
- **Readable wireframe.** With shading off, the wireframe alone should name the main lines.

## Visual references

`reference/visual-atlas.md` indexes real wireframes by stage (shipped game cars, UE game cars,
subD showcase, stylised) with what to notice in each. Before proposing a network or judging a
result, read the atlas entries for the same asset class (the images themselves are not in this
repo). Two legitimate "clean" styles exist (quad cage vs shipped game mesh); for hero assets the
bar is the quad cage.

## Density

Target edge length h = sqrt(surface area ÷ target quad count). Scale locally [I]: h × 0.5-0.7 where
radius of curvature < ~3h (arches, lamp surrounds, tight fillets); h × 1.5-2 on near-flat panels.
At least 4 segments per 90° on close-up silhouette curves, 2-3 on soft interior transitions.
Adjacent edge lengths within a patch ≤ 1.5-2×. Every density change goes through a deliberate
2→1 / 3→1 transition or a 3/5 pole pair in a flat, low-visibility spot.

## Asset recipes

| Asset | Read | Key numbers |
|---|---|---|
| Car / vehicle | `reference/vehicles.md` | Mid-poly hero body 25-40k tris; GTA V stock L0 60-120k; arch = own ring; gaps 3-5 mm; ~50% tris per LOD |
| Hard-surface prop | `reference/props.md` | Cylinders in multiples of 4 (6-8 / 12-16 / 24-32); FP weapon 5-30k |
| Character / creature / garment | `reference/characters.md` | Eye/mouth 3 loops + 2 proximity; elbows/knees ≥ 3 loops; ≥ 98% quads; MetaHuman → wrap, don't hand-lay |

## Tools

`reference/blender-tools.md` has settings, add-ons and the Plasticity route.
The add-ons it mentions were installed on the machine it was written on; on this team, check `swarm/tools.json` for what every worker actually has.
**LoopTools is not installed** (5.1 has no native Relax/Space; install the free extension or use
the scripted relax). Core setup: separate retopo object; reference unselectable; snapping Face
Project + Snap to Same Target + Backface Culling; Retopology overlay; Mirror (clipping) →
Shrinkwrap (On Cage) stack; smoothing operators act before modifiers, so apply and re-add the
Shrinkwrap before Smooth/Space.

Scripting the mechanical half (feature lines, patch tracing, edge-count solver, Coons and
Sketch-Retopo pattern fills, BVHTree snap + relax, metrics): `reference/algorithms.md`. Scripts land
in `scripts/` as they are built and proven on a real asset; until a script exists, the recipe in
algorithms.md is the spec for writing it.

## Red flags: stop and re-route

| Thought | Reality |
|---|---|
| "Quad Remesher with guides will get close enough" | Guides are soft constraints. It traces small features at body density and melts them. Use it to *read* flow, then build by hand. |
| "The source is lumpy, that's why" | Render the source from the same camera first. It was clean last time. |
| "It passes the grade, ship it" | The hardsurface grade passed a body with roof spikes. Look at matcap + ortho renders before presenting. |
| "I'll pick the loop layout myself and show the result" | Layout is the user's craft call. Show the network first. |
| "Just remesh at a lower count to hit budget" | Budget comes from removing Tier 3 from topology, not from lowering density everywhere. |
| "Fix this wobble by nudging vertices" | Wobble means spacing, a stray pole, or a bad network line. Re-plan the region. |
| "Split by material and retopo each piece" | Independent borders never line up. One connected surface, one network. |

## Checks

`reference/checks.md`: pre-flight checklist, the stage-done checklist, the metric table with
proposed thresholds (scaled Jacobian, corner angle p95, edge ratio, adjacent spacing, valence
positions, fidelity, flow alignment, normal deviation, cylinder roundness, seam/sharp), and the
symptom → cause → fix table. Thresholds are proposals until calibrated against reference-quality
wireframes; record calibrated values there with the asset they came from.
