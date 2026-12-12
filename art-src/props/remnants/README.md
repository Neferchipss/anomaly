# Remnant props (#654)

Ten hand-sized belongings for the D-006 Remnants pickup. Scenes: `game/art/props/remnants/<id>.tscn`, one `MeshInstance3D` named `Model`, pivot at the base, shared material `remnant_trim.tres` (comic surface shader, palette strip, `emissive_energy` 0 = the pickup's pulse slot).

Rebuild:
1. `python art-src/props/remnants/make_palette.py` (swatch colours)
2. `node scripts/agent-tools.mjs blender` with `.swarm/blender.json` = `{"script":"art-src/props/remnants/build_remnants.py"}` -> `glb/*.glb` + `report.txt` (tris, size)
3. `build_scenes.gd` turns the glbs into the `.tscn` files; it must run as a scene script (copy it to `game/`, wrap it in a Node3D scene, point a capture spec at it, delete the copies).
4. Proof: `node scripts/agent-tools.mjs capture` with `game/tools/shots/task-654.json` (scene `contact_sheet.tscn`).

Sizes and triangle counts: `report.txt`.

Before shipping a model change, check for floating parts (#1717): every separate mesh piece must overlap a neighbour along its whole run (a top-down render hides gaps in height, so measure piece-to-piece distance, or look from two angles). `test_remnant_spoon_whole.gd` shows the one-axis version.
