# Validate the judge before trusting it

A judge that is wrong is worse than no judge: it steers the build confidently in the wrong direction. Check these
before the first scored round and whenever the config changes.

1. **Registration**: residual is small (landmarks RMS < ~2 px at judge resolution; edge peak clearly above
   alternatives) AND the 50/50 blend shows single, not doubled, features. Registered on stable features, not the fitted
   part. Constable: hair-outline fitting put the concept 6.9 mm too high; every hairline score was against the wrong
   place until re-registered on the face.
2. **Determinism**: judging the same state twice gives identical scores (`judge.py --no-log` twice).
3. **Sensitivity**: each setting you'll tune moves the score it's meant to move (`sweep.py sens`). Insensitive =
   dead setting or a judge that can't see it. Also the reverse: perturb the thing a metric measures (shift a part 5 mm)
   and check that metric moves by about the expected amount.
4. **Scale**: the metric measures at the scale of the feature. Constable flow at strand scale read "/" on wavy hair
   (only lit halves of waves visible) and gave a broken flow score; lock scale fixed it.
5. **Noise floor**: score two renders of the same state with different seeds / sample noise. Targets below the floor
   are unreachable; set `bad` so 85 sits above it (flow floor 4-7 deg -> bad 35 deg).
6. **Units**: px_per_mm right (check one known dimension); signs documented (+ = ours further out / higher / lower).
7. **Signed means hide errors**: a signed average over a band lets +35 mm and -13 mm cancel (constable temple
   hairline read +6 mm while the notch was 35 mm filled). Score edge offsets on `absmean_mm` (or the profile split
   into zones: above / at / below a feature), keep `mean_mm` only to report direction. Also check each band actually
   covers the feature: the constable forehead band stopped short of the temple corners, so a 42 mm error was never
   measured.
8. **Eye agreement**: show the user two versions where the judge prefers one; if they prefer the other, a variable is
   missing. Add it before optimising.
9. **Reference quality**: no annotated feedback crops; same model, no mods; AI-generated views verified or direction-only.
