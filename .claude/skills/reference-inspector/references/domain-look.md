# Look / material / lighting: what to measure  (UNPROVEN)

`look_score.py` is tested on synthetic images only. On the first real look job: validate the judge (determinism,
sensitivity of each setting, and whether the scores agree with the user's eye on 2-3 versions) before relying on it.
Then save the case under `examples/<case>/` with a regression test and update this file with what actually mattered.

## Two modes

- **Region mode** (geometry already matches, registered): per named region CIELAB dE, dL (lighter/darker), dSat.
  Regions are reference-frame masks (skin, hair, metal trim, glass...).
- **Global mode** (shapes differ, e.g. a style frame of another scene): value histogram distance, 5-colour palette dE,
  contrast ratio (p95-p5, ours/ref), saturation ratio, edge-softness ratio (gradient strength at edges, ours/ref).

## Checklist

- **Value structure** first (squint test): where the darkest and lightest values sit, the value range, how many value
  groups. Compare in greyscale before colour.
- **Palette**: dominant colours and their share; saturation level; temperature split between light and shadow.
- **Contrast**: global range and local contrast (texture_score's band spectrum works for local).
- **Light**: direction (where the terminator and cast shadows sit), softness (shadow edge width), key/fill ratio, rim.
- **Specular / roughness cues**: highlight size and sharpness, where reflections appear, fresnel at grazing angles.
- **Edge softness**: hard graphic edges vs painterly falloff; outline presence and weight for NPR.
- **Stylisation tells**: for NPR, reflections must go through the same post as the world (raw 3D reflections are spotted
  instantly); camera-locked stroke patterns read wrong; paper/grain scale.

## Judge setup

Same views and light setup as the reference where possible (match camera and key direction first, or the look scores
measure lighting differences you didn't intend). Score look after shape is close; look on wrong geometry is noise.
