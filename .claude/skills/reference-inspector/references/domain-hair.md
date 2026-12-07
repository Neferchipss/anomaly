# Hair / grooms / fur: what to measure

Worked example: not included in this repo (it depended on local reference files). Groom-building details live in the
houdini-gamedev skill (`references/hair-groom.md`, "Fitting a groom to a concept by measurement").

## Checklist

- **Shape**: outline IoU per view; top height (mm); side widths above the ears; back extent; holes (scalp showing
  inside our hair region, counted only on the head surface).
- **Hairline**: forehead edge (lowest hair per column in the forehead band), temple / sideburn edge per row (mm,
  + = ours further forward / lower). Note shapes: widow's peak, temple '<' point, horn notches, sideburns.
- **Flow**: direction at **lock scale** (Gabor wavelength ~ spacing of the dark gaps between locks). Strand-scale
  direction lies on wavy hair: only the lit rising half of each wave shows and the map reads "/" everywhere. Split
  scores top / low when the crown matters; the crown is edge-on in front/side views (low confidence) - a 3/4 or top
  view fixes it.
- **Texture** at game distance (1/3 scale, head ~300 px) and close range: lock contrast, fine detail, dark gaps (p5),
  glossy highlights on crests (p90). Don't score single-strand thickness against AI concepts (they draw strands too
  thick). Usual gap: dark troughs + highlights = lock shape and a soft key light, not colour.
- **Volume source**: does the concept get volume from root lift or from wave body? Matching the wrong one costs either
  volume or direction.
- **Lock structure**: count, root thickness, taper, length per region, tips (conical vs blunt), straight vs wavy.
- **Density edges**: nape filled to the edge, temples soft. Region-dependent, never hard masks.

## Registration

Register concept views by the **face** (eyes, brows, nose, ears) with edge correlation over the bald face region,
then verify with a 50/50 blend (doubled brows = misaligned). Never fit to the hair outline. AI-generated extra views
(top, high 3/4) are often not one camera; overlay the head mesh before trusting, use for direction only.

## Data that drives the build

- Concept lock-direction maps (`flow_score.py --field`) projected onto the scalp by least squares over views (per view
  constraint t.q = 0 with q the in-image normal to the strand, weighted by facing and confidence) -> `v@flow`.
- Concept hair masks projected onto the scalp -> the scalp density region (soft-extended at temples and sideburns).
- Visible hair is rooted upstream: direction mismatches at the nape came from long back hair hanging over, not from
  the nape guides. Fix length/taper before direction.

## Noise floor and targets

Flow noise between two of our own renders with the same guides: 4-7 deg, so flow 85 sits near the floor (bad = 35 deg).
Settings alone plateaued at 57-58 on the constable; structure moved the scores.
