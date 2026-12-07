# Design eye: which lines get loops

Contents: 1 Car design order · 2 Line tiers · 3 Topology rules from design · 4 Craft voices · 5 Stylisation · 6 Does-it-look-right checks.
Sources and full quotes: `research-report.md` § "The design eye". [I] = proposal.

## 1. How car designers rank lines

- Order of work: **proportion → surfacing → graphics**. "Stance and proportion are key" (Ploué, Car Design News).
- "Maybe just two or three lines structure the whole body, and the rest is sculpture, highlighting" (Max Missoni, Volvo, CDN).
- Modern surfacing is "more about tension than hard crease lines" (Derek Jenkins, Lucid, CDN).
- Shut lines are design: door shutlines "allow us to 'read' the surfacing"; "the desire to delete parting lines is natural but mistaken" (CDN Part 3).
- "A lot of the power and muscularity of the car can be expressed via the wheelarches"; the arch-lip section reads as convex (confident), blown (power underneath) or concave (classical) (CDN Part 2).
- "The overall outline shape is still the dominant graphic element" (CDN Part 3).
- Vocabulary (Frank Stephenson glossary): character line, swage line, shoulder line, beltline, DLO (daylight opening), tumblehome, haunches, dash-to-axle, light catcher, horizon line, cut line.

## 2. Line tiers [I]

| Tier | Car | Character / creature | Prop | Topology treatment |
|---|---|---|---|---|
| 1 | Silhouette, wheel arches | Silhouette, main masses, joint rings | Silhouette, primary planes | One continuous loop each, never broken by a pole |
| 2 | Shoulder/character line, beltline/DLO, main shut lines (door, bonnet, boot, bumper splits) | Eye/mouth rings, nasolabial, deltoid, hip Y | Major bevels, panel splits | One continuous loop each; pole sites at their ends only |
| 3 | Lamps, vents, badges, washers, rails, grille bars, handles | Wrinkles, pores, small accessories | Screws, vents, text | Inset, separate floater, bake or texture. Not traced. |

Write the tier list down at step 1 and show it with the network.

## 3. Rules from design to topology [I]

| Rule | Statement |
|---|---|
| Identity test | Delete the line mentally; if silhouette and highlight still read, it gets no loops or poles. |
| Crease vs tension | Crease (swage, undercut) → support pair or hard edge. Tension line → one loop on the ridge, even spacing either side. Holding loops on a tension line make a crease. |
| Arch first | Radial structure around each arch; the lip section (convex/blown/concave) must survive every LOD. |
| DLO is one graphic | One closed loop round the side glass including the C-pillar kink, enough segments for its corner radii. |
| Highlight direction | Bodyside loops run with the horizon highlight (lengthwise). Poles and density changes stay off highlight ridges. |
| Shut lines are patch boundaries | They are already loops in the joined shell; cutting them later must not reroute anything. |
| Readable wireframe | Shading off, the wireframe alone names the shoulder, beltline, arches and DLO. |
| Economy | Fewest loops that hold silhouette and Tier 1-2. "Make sure it has a purpose, otherwise you don't need it" (1316 Digital, 80.lv). |
| Discard, don't patch | A region that disagrees with its drawing is rebuilt from the network (project rule). Blueprints disagree: "decide which blueprint you want to prioritize" (Monarco). |

## 4. Craft voices (what clean flow feels like)

- "Think like low poly… as soon as we add a subdivision surface it relaxes everything" (Monarco Studio).
- "Grid-squarey": even quads, even density (Kevin Gallant).
- Edge flow "matters for the way that the light catches things", even on low poly (designersoup).
- "Start with as little quads as possible" (in2vert). Simple meshes are easy to modify "without having too many bumps" (AI Art Pipeline).
- Evenly spaced loops, quads about the same size; abrupt spacing changes pinch (3D Artist's Handbook; Polycount).
- Poles are routing tools: a valence-5 vertex expands 3 loops into 5 (Pixar OpenSubdiv notes). Place them where major flows meet.

## 5. Stylisation [I unless cited]

- Readability first, exaggerated silhouettes (Overwatch art direction, 80.lv / Game Developer).
- Exaggerate Tier 1-2 (bigger wheels, wider track, one bold shoulder); delete Tier 3 from topology.
- Wide bevels with few segments (2-3, or 1 + weighted normals) to catch broad highlight bands. Flat panels can be single spans.
- Hand-painted styles bake little, so big bevels live in geometry (WoW-style car, 80.lv).
- A character car (Pixar *Cars*: windshield = eyes, front = face whose "eyes and mouth have to work together") makes the front a deformation zone: face-style loops round eyes and mouth.
- Density by on-screen size at the game camera distance, not by real-world size.

## 6. Does it look right (run before presenting)

1. Silhouette: flat black at game distance, overlaid on the reference.
2. Squint/blur test: the main masses and Tier 1 lines still read.
3. Matcap rotation through 360° (glossy "check" or stripe matcap); highlight bands continuous across panels and gaps.
4. Wireframe only: Tier 1-2 nameable.
5. Solo each Tier 1-2 loop (select loop, Shift+H): smooth curve in side, top and front ortho.
6. Pole audit: every pole has a stated reason and sits on an allowed site.
7. Spacing audit: no neighbour edge ratio above 1.5-2× inside a patch.
