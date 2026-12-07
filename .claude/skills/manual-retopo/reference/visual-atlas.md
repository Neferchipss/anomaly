# Visual atlas: what good topology looks like, by stage

Images are NOT in this repo: they were collected for a separate car project. The written observations
below still hold; to look at examples, find the named artists' public posts (Polycount, ArtStation).
Observations were made by looking at each image (2026-12-04); [I] = my reading, not the artist's statement. Add new entries with: file, source, stage, what to notice, rule it illustrates.

## The big calibration: two legitimate "clean" styles

| Style | Looks like | Examples | Use for |
|---|---|---|---|
| **Quad cage (subD / showcase)** | All quads, even grid, loops ride every design line, poles parked, support loops at every edge | `final/subd_isetta_wire__gosselin.jpg`, `final/game_wolfenstein_hatch_*` | The bar for hero assets seen up close; meshes that may be subdivided or reused |
| **Shipped game mesh (shading-clean)** | Quad-dominant but triangles and fans where flat (door handles, splitters, bonnet tips); long stretched quads on flat sides; density only where curvature is | `final/shipped_pcars2_bmw320_*` (Project CARS 2), `final/game_ue_wagon_wire__larrieu.jpg`, `final/game_ue_van_wire_*` | Budget-driven game LOD0; what actually ships |

[I] For hero assets the target is the **quad cage**. The shipped examples set the tolerance floor: triangles on a *flat* area are a shading-neutral
budget tool, never on a curved highlight. Ask the orchestrator before relaxing a hero asset to shipped style.

## final/ (target results)

| File | Source | What to notice |
|---|---|---|
| `game_wolfenstein_hatch_front34__develtere.jpg`, `_rear34` | Matthias Develtere, Wolfenstein: Youngblood (shipped AAA), 3ds Max | Closest match to the Alto (boxy 80s hatchback). Near-uniform quad grid over the whole body: door skins are **not** sparse. Loops run lengthwise along beltline, rub strip and sill. Every shut line is a real gap with a tight double line (lip chamfers). Wheel-arch flares carry their own dense concentric band (~5-6 loops). Bumpers, rub strips, lamps, grille slats, mirrors, handles are separate pieces. Tail lamps modelled as segmented insets. C-pillar loops flow from roof into quarter without poles on the curve. |
| `game_ue_wagon_wire__larrieu.jpg` | François Larrieu, Eagle Summit wagon, UE5 personal game-car | Long lengthwise loops on the body side with elongated quads (~3-5:1) on flat areas; **triangle fans around door handles and the fuel flap**; dense arches; roof rails, antenna separate. Weighted-normal mid-poly, no bake (see 7_finish breakdown). |
| `game_ue_van_wire_front/rear__larrieu.jpg` | François Larrieu, Renault Express, UE | Big flat van sides kept sparse with long quads; density at the cab curves and arches. |
| `shipped_pcars2_bmw320_front/rear__acree.jpg` | Brandon Acree, Project CARS 2 (shipped) | Real shipped racing-sim mesh: quads + triangles mixed; triangle fans on the front splitter and bonnet; poles on flat zones; dense arch flares; panel turn-ins visible at the door gaps; grille as modelled slats. Proof that "shipped" ≠ quad-perfect. |
| `realtime_lexus_is200_front/rear__winkelmann.jpg` | Tim Winkelmann, Lexus IS200 | Clean even grid, loops follow the bonnet shut line and wing crease; mesh grilles separate; a few triangles at the bonnet nose. |
| `gt_r34_wire__bhakti.jpg` | Dimas Bhakti, R34 Pennzoil (GT style) | Livery over wire; dense, even quads; aero parts separate. |
| `subd_isetta_wire__gosselin.jpg` | Samuel Gosselin, BMW Isetta clay | Showcase subD: perfectly even quads, every opening ringed by support loops, rounded forms with no visible poles on curvature. |
| `stylised_fiat_uno_13k__farah.webp` | Thales Farah, stylised Fiat Uno | **Whole small hatch at ~13k tris** (on-image counter): stylised budget data point. Big bevels, simple panels, chunky wheels. |
| `stylised_rocketleague_01-03.jpg` | Trevor Pasela, Rocket League Dominus | Stylised game car: wide bevels, few segments, exaggerated arches. |
| `imphenzia_boxmodel_car_wire__*`, `gallant_grid_squarey__*` | Tutorial frames | Low/box-modelled all-quad cars; "grid-squarey". |

## parts/

| File | What to notice |
|---|---|
| `door_with_inner_trim__develtere.jpg` | Shipped door: outer skin, frame and inner trim panel as one opening part; inner trim has its own even grid; window regulator, speaker grille, pull handle as separate/inset detail. |
| `interior_dash__develtere.jpg`, `underbody__develtere.jpg` | Interior and underbody density is lower and blockier than the paint; underbody parts are simple separate pieces. |
| `monarco_round_headlamp_ring__*` | Round lamp = ring extruded forward, scaled in, extruded back. |

## 7_finish/

| File | What to notice |
|---|---|
| `ue_car_breakdown_sheet__larrieu.jpg` | **Floating-decal detail workflow** (Larrieu, UE): car modelled in weighted normals with *no bake at all*; all small details (vents, badges, switches, chassis holes, tyre tread) are modelled once in Blender, baked to a shared normal + alpha sheet in Marmoset, and applied as **floating planes slightly off the surface** with a UE Deferred Decal / Translucent material. For many vehicles, bake one generic detail pack and reuse it. → This is the Tier 3 answer: details never enter body topology. |
| `inner_structure_panel_thickness__winkelmann.jpg` | Body shell with inner structure: panels have real thickness and turn-ins; the opening frames are modelled. |

## Stage frames from tutorials (file suffix = YouTube id + timestamp; transcript quotes in research-report.md)

| Stage folder | Files | What to notice |
|---|---|---|
| 0_blockout | `monarco_blueprint_setup` | Mirror + Subdivision cage over a blueprint, guide circles for arches/lamps before any panel. |
| 1_design_lines | `afl_soloed_fender_line`, `afl_line_checked_top_view` | **What a design line looks like at stage 1:** a single sparse vertex polyline traced on the blueprint (~8-15 verts along the whole fender), checked in side *and* top views before any faces exist. |
| 2_patch_layout | `designersoup_guide_outline_jigsaw`, `gallant_sections_by_panel_lines`, `monarco_arch_guide_circle`, `monarco_panel_grown_from_two_verts`, `cgcookie_poles_route_loops`, `aiart_pole_not_on_edge` | Outline of key lines first, then patches filled "like a jigsaw"; car split into sections along panel lines; arch as a guide circle the panel grows around; poles routing face loops (head example). |
| 3_fill_relax | `afl_arch_knife_cut`, `afl_arch_done_subsurf`, `gallant_arch_grid_stretch`, `designersoup_gridfill_counting`, `designersoup_avoid_90_turns`, `designersoup_looptools_space_relax`, `imphenzia_arch_ring_flare`, `monarco_loops_adjusted_subd` | Arch cut into an existing grid; the stretched quads where arch meets grid (keep them few); grid-fill after counting sides; soloed strip relaxed with Space then Relax. |
| 6_checks | `designersoup_solo_loop_bumps`, `monarco_top_view_check`, `aiart_workbench_grey_check`, `aiart_reflection_bumpy_panel`, `onmars_highlight_across_gaps` | Solo one loop to see lumps; top-view check of a side line; grey Workbench check; the pass condition: highlight runs across body lines and gaps unbroken. |
| 7_finish | `onmars_panel_line_routing`, `onmars_holding_bevel`, `onmars_gap_widths`, `onmars_gap_extrude_inward`, `brickolo_solidify_bevel_gaps`, `brickolo_weighted_normal`, `brickolo_normal_transfer_result`, `jclarke_modifier_panel_gaps` | SubD gap recipe in steps (G1); low-poly gap recipe with on-screen settings (G3): Solidify thickness = panel thickness, Bevel size any value larger than that thickness; Weighted Normal Keep Sharp + Face Influence, threshold 0.01; Data Transfer custom normals, Mix Mode Replace, factor 1.0, vertex group of the gap-transition verts. |
| parts | `monarco_round_headlamp_ring`, `aiart_lamp_blocker`, `aiart_wheel_one_segment_instanced` | Lamp ring extrusions; black blocker behind lamp openings; one wheel spoke modelled then instanced radially. |
| bad | `monarco_too_dense_side_panel`, `onmars_highlight_disrupted_hole`, `alto_autoremesh_*__ours` (+ `_SOURCE` pairs) | Over-dense cage before simplification; a hole without a support loop breaking the highlight; **our Alto Quad Remesher result vs its clean sculpt** (roof spikes, melted grille, torn cowl): the canonical "traced Tier 3 at body density" failure. |

## Rules these images changed or confirmed

1. **Uniform density is normal on game cars** (Wolfenstein, Lexus). The skill's "flats at h × 1.5-2" is a
   budget lever, not a quality rule; for the quad-cage bar keep door skins near h.
2. **Elongated quads along the body length are accepted** on flat sides (Larrieu, ~3-5:1). Edge-ratio
   flags on flat panels: raise to ~5; keep ~3 on curved panels.
3. **Triangles/fans only on flat, low-highlight zones** (handles, splitter, flat bonnet tips). Never on a
   curved highlight.
4. **Arch flares get a dedicated dense band** of ~5-6 concentric loops in every reference.
5. **Shut lines are visible double lines** (real gap + lip chamfer) in every hero reference.
6. **Tier 3 details as floating decal planes** (Larrieu) or separate floaters (all references).

## Still missing (collect next)

- Stage images from real artists for 1_design_lines and 2_patch_layout (WIP progressions). Polycount
  search is weak; look for Kapustin's 911 and Kuechmeister's Mini threads.
- Close-ups of panel-gap cross-sections and arch-to-sill junctions on game cars.
- Bad examples with critique (Polycount critique threads).
