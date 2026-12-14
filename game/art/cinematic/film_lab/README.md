# Film lab (#2195): the opening film's set

`film_lab.tscn`: a ward of covered beds running to a huge window with the machine's heart behind it.
`film_lab_lit.tscn` is the same scene with `heart_glow = 1`.

| What | How |
|---|---|
| Heart, 0 dark to 1 lit | `heart_glow` (tween it: the eye opens over 0 to 0.6, the room turns amber, it beats at `beat_hz`) |
| Cameras | `use_camera(&"CamBed")` above the near bed, `&"CamRow"` low along the row, `&"CamWindow"` the window filling the frame |
| Own camera | if a camera is already current when the set enters the tree, it stays current |
| Hanging arm on the near bed | node `NearArm` (hide it if the script doesn't want it) |

- Set origin is the near bed, the row runs toward -Z, the window is at z = -33, the heart at z = -41.
- The pieces are instanced from `../lab/` and re-surfaced here with `film_surface.gdshader` (world-space
  rust, grime, drips, scratches and the game's trim sheets). Nothing in `../lab/` is edited.
- Building the set takes a moment (it paints its noise map in code): instance it before the shot, not on it.
- Frame rate: `godot --path game res://art/cinematic/film_lab/proof/fps_probe.tscn`.
