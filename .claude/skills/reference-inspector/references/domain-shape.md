# Shape / hard-surface: what to measure

## Checklist (go through every line for a big job)

- **Silhouettes per view** (front, side, rear, top; 3/4 if available): outline IoU, edge offsets in mm at named
  stations (roof height at B-pillar, width at mirrors, overhangs). `shape_score.py` with `crop` bands.
- **Part breakdown**: every part named precisely, with how it sits: proud, flush, recessed, inset with a gap. Counts
  (vents, bolts, slats). Nothing may be a flat extrusion if the reference shows shape: a door handle has a shaped grip,
  a recessed cup and a gap behind it; a lamp has lens grooves and curvature.
- **Proportions and neighbour relations**: distances and ratios between landmarks (lamp top to fuel lid, wheel centre
  to door cut, window line to belt line). `shape_score.proportions` with a landmarks JSON. Ratios survive unknown scale.
- **Edge character**: sharp crease, small fillet, large blend, rolled edge, wavy edge. Highlight width on a photo gives
  the fillet size class.
- **Panel lines and cuts**: position, width, depth, whether they follow body curvature (grooves must follow the
  surface, not a plane).
- **Curvature / highlight flow**: where reflections bend or break on the photo shows surface changes; check ours with
  zebra close-ups, not full-body renders.
- **Section profiles**: tumblehome, crown of roof and bonnet, from front/rear views at stations.

## CAD drawings vs photos

- Build from the drawing's own lines: `lines.py --faces` (polygonize), then classify faces by ID against photos
  (labelled renders help); bridge only where something is drawn in front of an edge, and report every bridge.
- An orthographic outline is an upper bound; limit view-specific extras (mirrors, spoilers, flares) along the length
  using side-view lines.
- A stock photo of the exact unmodified model outranks the CAD. Cross-check the CAD against photos before trusting it.
- Oblique photos: scale with vertical distances; a round feature's width/height ratio gives the horizontal compression.

## Typical judge

Views = the orthographic reference views; registration on the body silhouette or fixed features (wheel arches, roof
line), never on the part being fitted; metrics: `outline 1-iou` (bad 0.4), edge offsets per station (bad = tolerance
x 2, e.g. 5 mm), proportions (bad 10 mm or 0.05 ratio), holes for missing patches.
