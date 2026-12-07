# Method in depth

## Why it exists

Three sessions where the work only got right after measuring:

**Constable scalp groom (Houdini, 2026-11-25/26).** About 25 rounds of eyeballed changes, called out twice by the user as
"1-1 tweaks". The fix was a judge: three (later five) orthographic views registered to the concept sheet, a flat red
hair mask pass, four separate category scores (shape, hairline, flow, texture) with target 85, and a sheet with numbers
and images for every change. The user's push: *measured data must drive the build, not just score my guesses*: concept
lock-direction maps were projected onto the scalp and combed the guides. The judge also proved a plateau: a 10-setting
greedy search found nothing over the start; structural changes (nape density + taper, lock structure, lighting) moved
the scores. Two judge bugs were found on the way: the flow score measured strands where it should measure locks, and
the registration was 6.9 mm off because it was fitted on the hair outline instead of the face.

**Scorpio tail lamp (Plasticity, 2026-11-27).** Built as "two cylinders" from a one-line description: wrong. Dissected
from the photo it is one lens with a B-shaped wavy front edge and two lobes, sitting in a body swell, with measured
relations: lamp to fuel lid, lamp to window, lamp height to notch height. The CAD tail-lamp notch turned out 43 mm lower
than the photo; the photo won. Other shortcuts the user caught: raster flood-fill outlines with a guessed grow, typed
cross-section numbers, an envelope that swallowed mirrors and flares. Fix: polygonize the drawing's own lines, curate
faces against photos, show a check sheet before building.

**Unbled dreads (engine, 2026-11-09).** Silhouette overlays hid a bald near-side temple and hair floating off a slimmer
body. Compare renders, not only outlines; fit to the exact image the user annotates; the user expects a measured
diagnosis + proposal before changes.

## Steps

1. **Classify**: target vs inspiration; big vs small; domains; reference priority (stock photo > CAD; user annotation
   > all for what it marks; AI extra views = direction only until verified by a mesh overlay).
2. **Dissect** with `grid.py` crops. Name parts precisely. For each: outline, edge character, proportions, neighbour
   relations, counts, flow, value. Use the domain checklist. Note what each view can and cannot show (a top-of-head
   flow seen edge-on in front/side views has low confidence; get a 3/4 or top view).
3. **Variable sheet** (`report-format.md`). Mark measured vs guessed. Name the build parameter each variable drives.
   Big job: show the sheet with an annotated reference grid and wait for OK. Small: write it, continue.
4. **Judge**: renders (`apps.md`) -> register (stable features) -> config -> validate (`judge-validation.md`).
5. **Data drives**: SVG curves, direction fields, numbers into named build parameters. Tune by hand only what can't be
   extracted, and say which those are.
6. **Rounds**: one change set per round, named (`v1`, `h9f`...), judged, sheet shown, logged. Keep backups of the build
   state per round so any round can be returned to.
7. **Plateau**: ~3 rounds or a small sweep with < 2 points gain in a category -> structural change, proposed with why.
8. **Done**: all categories >= target, then the user's eye. Disagreement = a missing variable: add it.

## Light pass (small jobs)

Dissect with crops, write a short sheet (5-10 rows) with measured/guessed marks, build from it, then one overlay or
blend of reference vs render at the same view (`register.py --sheet`) and the numbers for the rows that matter. No gate.
If an existing judge config covers the area, run it instead.

## When the user gives feedback

- Annotated render: measure on *that* render, against the reference, and report the measured gap before changing.
- "Are you sure it's X?": verify against the source before naming a culprit.
- They want progress inline: a live page (`report.py html`) published as an artifact, same URL each round.
