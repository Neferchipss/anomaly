---
name: reference-inspector
description: Dissect a target reference (photo, concept sheet, blueprint/CAD drawing, style frame) into measurable variables, register our render to it, score each variable category separately, and let the measured data drive the build instead of eyeballing tweaks. Use AUTOMATICALLY whenever a reference image is the TARGET being matched, not just inspiration - modelling a car/prop/character from photos or blueprints, grooming hair or fur to a concept, matching a material, lighting or render look, fitting a silhouette, recreating a detail (tail lamp, handle, hairline) from a close-up - including when the user only says "match this", "like the reference", "make it look like this", "closer to the concept", "it doesn't look like the ref", attaches a concept/photo, or annotates a render with red/green marks. Works alongside the app skills (plasticity, blender, houdini-gamedev, rhino, game-retopo): they build and render, this one dissects, judges and decides what to change next. Not for loose moodboards or "here is some inspiration" images where no fidelity is expected.
---

# reference-inspector

Looking at a reference is not analysing it. Every time work got close to a target, it was because the reference was
**broken into variables and the output was measured against them**: the constable groom (25 eyeballed rounds, then a
judge with 4 separate category scores and data-driven combing), the Scorpio tail lamp (built as "two cylinders" until
the photo was dissected: one lens, a B-shaped wavy front edge, two lobes, a body swell, measured to the fuel lid and
window). This skill makes that the default.

**Dissect -> variable sheet -> judge -> let data drive -> score every round -> detect plateaus -> user's eye signs off.**

## 1. Classify (always, takes a minute)

- **Target or inspiration?** Only targets get this treatment.
- **Size.** *Big* = a whole character, vehicle, groom or scene look, or more than ~1 h of building -> full method, and
  the variable sheet is **shown to the user and waits for OK**. *Small* = one detail (a handle, a lamp, a hairline) ->
  light pass: dissect and write the sheet, no gate, quick overlay or an existing judge.
- **Domain(s):** shape / hard-surface (`references/domain-shape.md`), hair / grooms / fur (`domain-hair.md`),
  look / material / lighting (`domain-look.md`, **unproven**, see 8). Motion is not covered yet: judge motion from
  recordings, never stills.
- **Which reference wins.** A clean stock photo of the exact model beats CAD (CAD is a starting point and cross-check).
  The user's annotation beats everything for what it marks. AI-generated extra views are usually not one real camera:
  use them for direction only until a mesh overlay proves otherwise.

## 2. Dissect

Read the reference in zoomed, gridded crops (`scripts/grid.py --crop ... --zoom 3`), not as one glance. Go through the
domain checklist so nothing is skipped. For each part: what it is in precise words (one lens with two lobes, not "a
light"), its outline and edge character (sharp / soft / wavy / rolled), proportions, **relations to neighbours**
(distances, ratios, alignments), counts, flow direction, value. Use vertical distances for scale on oblique photos
(widths compress; a round feature's width/height gives the compression factor).

## 3. Write the variable sheet

| variable | how measured | reference value | tolerance | measured / guessed | drives which build parameter |
|---|---|---|---|---|---|

Every value not measured from the reference is marked **guessed**. Every row names what in the build it controls; a
variable that drives nothing is either missing a build parameter or not worth measuring. Format and an example:
`references/report-format.md`.

## 4. Build the judge before building the thing (big jobs)

1. **Judge renders** from the app: orthographic views matching the reference, a flat mask pass (target part pure
   emissive red, base blue, lights off), a studio key light for the beauty pass. How per app: `references/apps.md`.
2. **Register** render -> reference on STABLE features (face, wheel arches, body silhouette), **never on the part being
   fitted** (the constable concept sat 6.9 mm off because it was fitted on the hair outline).
   `scripts/register.py --landmarks pts.json` (reports RMS px) or `--edges --region stable_mask.png` (reports peak).
   Always look at the 50/50 blend in `--sheet`: doubled features = misregistered. A `warnings` list in reg.json (low peak, scale at range edge, high RMS) means do not trust it; judge results repeat it.
3. **Write the config** (`scripts/judge_config.example.yaml`, schema in `scripts/judge.py --help`) and
   **validate the judge** (`references/judge-validation.md`): same state -> same scores; each driven setting moves its
   score (`scripts/sweep.py sens` lists `insensitive` settings and `dead_metrics`); know the noise floor; measure at the right scale; score edge offsets on `absmean_mm`, not the signed mean (errors cancel).

## 5. Let the data drive

Extract what can be extracted and feed it to the build directly; hand-tune only what can't be extracted:
- outlines and line work -> `scripts/lines.py --faces --px-per-mm K --svg out.svg` (mm, y-up; Plasticity `import_svg`,
  Blender) - the drawing's own lines, never hand-typed points;
- direction fields -> `scripts/flow_score.py --field ref.npz` (theta/conf; e.g. a Houdini python SOP -> `v@flow`);
- numbers (proportions, distances, value targets) -> the variable sheet / scorer JSON, keyed by variable name.

## 6. Iterate with a scored log

Every round: change -> render -> `python scripts/judge.py CONFIG --round <name>` -> show the user the **numbers + the
image grid** (`<round>_judge.png`: reference | ours | outline overlay | diff or flow error, deltas vs last round).
`scripts/log.py rounds.jsonl` prints the trend; `scripts/report.py html rounds.jsonl judge_out page.html` makes a
progress page (publish it as an artifact when the user wants progress inline).

Categories stay separate (shape / hairline / flow / texture / proportion / look ...). Never report one blended
"accuracy %" as the result.

## 7. Plateau rule

If ~3 rounds or a small sweep (`scripts/sweep.py greedy` / `plateau`) gain < 2 points in a category, **stop tuning**.
Name the structural change (missing part, topology, layer, lighting, a different build method), say why the settings
can't reach it, and propose it. Constable: 10 settings, 15 tries, no gain; nape density, lock structure and light did.

## 8. Done

All categories at target (default **85**, per-variable tolerances where set), then the final sheet goes to the user
for the **eye check**. If the user's eye disagrees with the scores, the judge is missing a variable: add it and re-score.
Don't argue with the user using the scores, and never blame the reference or the user's idea for a struggle; own it.

**Look domain is unproven.** `look_score.py` is tested on synthetic images only. On its first real job: validate it
(determinism, sensitivity, agreement with the user's eye) before trusting it, then save that case as
`examples/<case>/` with a regression test, like `examples/constable/`, and remove this warning.

## Hard rules

- Dissect before modelling; inventory what is measured vs guessed before the user has to ask.
- Register on stable features, never on the fitted part. Verify with the blend.
- Validate the judge before trusting it (a broken flow score at the wrong scale and a 7 mm misregistration both
  happened on the constable).
- Compare real renders, not only silhouettes (silhouettes hid a bald temple on the Unbled dreads).
- Fit the exact image the user annotates; when they mark a render, measure on that render.
- Comparison sheets use clean references, **never crops of the user's annotated feedback images**.
- Soft regions and falloffs, never hard box masks, when a variable varies over a surface.

## Tools (`scripts/`, run with system `python` 3.14; tests: `python -m pytest` inside `scripts/`)

| Tool | Does |
|---|---|
| `grid.py` | gridded zoom crops labelled in source pixels, for dissection and landmark reading |
| `register.py` | render -> reference similarity: landmarks (RMS) or edge correlation on a stable region (peak); blend + overlay check sheet |
| `masks.py` | flat-pass masks (`color`, `channel`, `alpha`), polygons, mask files |
| `shape_score.py` | IoU / missing / extra / holes, edge offsets in mm per side, landmark distances and ratios |
| `lines.py` | line work -> faces -> SVG (mm, y-up) for the build |
| `flow_score.py` | direction fields (structure tensor or Gabor at a chosen scale), angle error, `.npz` export, error sheet |
| `texture_score.py` | detail spectrum, contrast, dark gaps p5, highlights p90 at game distance + close |
| `look_score.py` | **unproven**: region dE/dL/dSat, or global value histogram / palette / contrast / saturation / edge softness |
| `judge.py` | runs a YAML config -> `<round>_scores.json`, `<round>_judge.png`, `rounds.jsonl` |
| `report.py`, `log.py` | report sheet + HTML progress page; round trend |
| `sweep.py` | sensitivity per setting (flags insensitive ones), greedy search, plateau check |

Worked example: not included in this repo (it depended on local reference files).

## References

- `references/method.md` - the steps in depth with the constable, Scorpio and Unbled cases.
- `references/domain-shape.md`, `domain-hair.md`, `domain-look.md` - what to measure per domain.
- `references/judge-validation.md` - determinism, sensitivity, noise floor, scale, registration checks.
- `references/apps.md` - judge renders and consuming outputs in Plasticity, Blender, Houdini, Rhino, the game engine.
- `references/report-format.md` - variable sheet and round report contents.
