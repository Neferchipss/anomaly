# Variable sheet and round report

## Variable sheet (before building)

Header: target, reference files used (and their priority), job size (big -> waiting for OK), domains.

Example (illustrative values, not real Scorpio measurements):

| # | part | variable | how measured | ref value | tol | M/G | drives |
|---|---|---|---|---|---|---|---|
| 1 | tail lamp | lens outline | lines.py faces from rear photo | SVG face #12 | 1.5 mm | M | lamp profile curve |
| 2 | tail lamp | front edge shape | B-shaped wave, 2 lobes, crop grid 3x | lobe ratio 0.62 | 0.05 | M | edge spline CVs |
| 3 | tail lamp | top to fuel lid | proportions (vertical px / scale) | 41 mm | 3 mm | M | lamp Z |
| 4 | body | swell around lamp | highlight bend on 3/4 photo | ~6 mm proud | ? | G | swell offset |

- **M/G** = measured / guessed. Guessed rows say what would measure them (another photo, a close-up).
- Include an annotated grid image of the reference (clean reference + labels; never the user's annotated crops).
- List what the references can't show (hidden faces, top of head) and how it'll be handled.

## Round report (every round)

- Round name, what changed (one line per change, with the variable it targets).
- Category scores with deltas vs last round and target; `below_target` list.
- The judge sheet image (reference | ours | outline overlay | diff / flow error per view).
- The 2-3 biggest remaining gaps, measured (e.g. "temple hairline 6.8 mm too far forward on jright").
- Next change and which variable it should move; or, on a plateau, the structural change proposed.

## Final

All categories >= target, the final sheet, the variable sheet with final values, and an explicit request for the
user's eye check.
