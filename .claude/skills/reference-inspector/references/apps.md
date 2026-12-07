# Judge renders and consuming outputs, per app

The app skills own how to drive each app; this file only says what the judge needs. Always: orthographic cameras that
match the reference views, fixed resolution (e.g. 1024^2), the same framing every round, a flat mask pass and a beauty
pass, files named `<round>_<pass>_<view>.png` so a config with `{round}` picks them up.

## Plasticity (plasticity skill; plasticity-mcp)

- Views: `set_view` to front/side/top/back orthographic, frame with a temporary box so every round frames identically;
  `screenshot`. Close-ups in zebra for curvature (`measure_continuity`, `check_bodies` as well) - judge surfacing in
  Plasticity, not Blender.
- Mask pass: give the part being judged a flat red material and the rest blue (or isolate the part) for the screenshot.
- Consuming data: `lines.py --px-per-mm K --svg` -> `import_svg` (mm, y-up), then place on the right construction plane.
  Measurements -> numbers in the build script.

## Blender (blender skill)

- Ortho cameras per view; Workbench or EEVEE for beauty with a fixed studio key; mask pass via an emission material
  (red part, blue base, black world, film transparent) or Workbench flat colour.
- The blender skill's `render_views(objs, out_dir, views=...)` helper renders isolated Workbench views fast.
- SVG import for curves; JSON numbers into the script.

## Houdini (houdini-gamedev skill)

- husk with USD judge cameras (orthographic), mask pass with UsdPreviewSurface emissive red hair / blue head, lights off;
  beauty with a studio key. Constable: `judge_mask.usda`, `judge_beauty.usda`, `judge_run.sh` in its fit_pipeline.
- Direction fields (`.npz` theta/conf) -> python SOP projecting onto the skin as `v@flow` + `f@flowconf`.

## Rhino (rhino skill)

- Named orthographic views, `ViewCaptureToFile` at fixed size; flat-shaded display mode with object colours for masks.
- SVG/DXF curves import for outlines.

## Game engine (godot-screenshot-rig / the user's engine `record` and screenshot tools)

- Fixed camera placements; for motion use `record` (fixed-dt frames), judge from the recording, never stills.

## Reference side

- Concept sheets: crop each view column; register to the judge frame (`register.py`), save registration with the case.
- Photos: undistort if strongly wide-angle; prefer the longest-lens photo for proportions.
