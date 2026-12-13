# SAM 3D props (#900)

Game-ready versions of the lifts in `art-src/props/sam3d/`. Instance `<name>.tscn`: base pivot on the floor, front faces +Z, comic surface shader + ink pass, textures VRAM Compressed.

Rebuild from the repo root: run `game/tools/proof/sam3d_build.py` with `node scripts/agent-tools.mjs blender`, then `python -I game/tools/proof/sam3d_scenes.py`. If a size changes, update the table in the scene script. Proof scene: `game/tools/proof/sam3d_lineup.tscn`.

| prop | size x, y, z (m) | tris | texture | collision |
|---|---|---|---|---|
| padlock | 0.52 × 0.70 × 0.27 | 2900 | 512² | box |
| furnace_vent | 3.00 × 0.35 × 3.00 | 5800 | 1024² | box |
| sandbags | 0.95 × 0.62 × 1.20 | 5800 | 1024² | box |
| jerry_can | 0.24 × 0.45 × 0.36 | 2900 | 512² | box |
| gas_cylinders | 1.19 × 1.40 × 0.60 | 5799 | 1024² | box |
| cable_spool | 0.80 × 1.10 × 0.98 | 5799 | 1024² | box |
| toolbox | 0.44 × 0.39 × 0.55 | 2900 | 512² | none |
| field_radio | 0.42 × 0.50 × 0.38 | 2900 | 512² | none |
| scrap_pile | 1.55 × 0.86 × 1.60 | 5899 | 1024² | box |
| tyre_stack | 1.13 × 0.95 × 1.11 | 5800 | 1024² | cylinder |
| pallet_stack | 1.10 × 1.01 × 1.20 | 5800 | 1024² | box |
| ammo_crate | 1.00 × 0.35 × 0.51 | 5799 | 1024² | box |
| wheelbarrow | 0.70 × 0.62 × 1.40 | 5800 | 1024² | box |
| oil_lantern | 0.23 × 0.35 × 0.17 | 2900 | 512² | none |
| hatch | 1.00 × 0.70 × 1.00 | 5800 | 1024² | box |
| grapple_anchor | 0.46 × 0.46 × 0.80 | 5800 | 1024² | box |
| sealed_vent | 0.90 × 0.86 × 0.75 | 5800 | 1024² | box |
| searchlight | 0.73 × 0.57 × 1.10 | 5800 | 1024² | box |
| road_barrier | 1.80 × 0.87 × 1.05 | 753 | 1024² | box |
| water_tank | 1.20 × 1.80 × 1.34 | 5800 | 1024² | box |
| barrel | 0.77 × 0.77 × 0.90 | 5800 | 1024² | cylinder |
| fuel_pump | 1.18 × 0.77 × 1.50 | 5800 | 1024² | box |
| generator | 0.73 × 0.94 × 1.00 | 5800 | 1024² | box |
| crate_stack | 1.20 × 0.77 × 0.99 | 5800 | 1024² | box |
| tarp_bundle | 1.00 × 0.96 × 0.81 | 5800 | 1024² | box |
| car_battery | 0.35 × 0.25 × 0.29 | 2900 | 512² | none |

Batch 1 total: 66,796 tris; five 512² and nine 1024² textures (about 7 MB of VRAM with mipmaps). Batch 2 (#927) adds 59,253 tris, eleven 1024² and one 512² texture (about 15 MB more). Sizes are in Blender axes (x, y, z up); the lift's size_m table is in `art-src/props/sam3d/README.md`.

- `padlock` and `furnace_vent` match the greybox `SecretPadlock` (0.7 m tall) and `FurnaceVent` (3 m square, height squashed to 0.35 m). Neither is wired in. The padlock's amber lens is its weakpoint, so use it only for that.
- `gas_cylinders` and `toolbox` were repainted from red to rust: red is reserved for Rage (`kb/art-bible.md`).

Batch 2 (#927), build with `.swarm/blender.json` `{"script": ..., "only": [...]}` or `SAM3D_ONLY=a,b`; proof scene `sam3d_lineup_batch2.tscn`:
- `road_barrier`: SAM's slit splits it into two slabs, so the game mesh is the **convex hull** of the lift (753 tris, one block); the colour is baked from the lift with a long ray (25%) so the slit gets painted. Fine for a jersey barrier, wrong for anything concave.
- `crate_stack`: the crates were open-topped. `CAPS` in `sam3d_build.py` adds a quad over the top crate and one over the two bottom crates in the lift's own frame; they take the colour of a plain wall plank (the face nearest the median wall colour).
- `fuel_pump`, `car_battery`, `generator` and `grapple_anchor` were repainted from red to rust (`DERED`): red is reserved for Rage. The generator's blue knob stays.
- `water_tank` is the v3 lift (horizontal tank on saddle blocks); the old stilt tank was never used.

Batch 3 (#1675), from `nano_banana_3` images. Shape fixes are in `SHAPE` in `sam3d_build.py`. In the arenas the kit prop scripts draw these GLBs (`Sam3dLook` gives them their texture), so placements keep the kit's light and the arena's own collision boxes:

| prop | size (m) | tris | texture | collision in the scene |
|---|---|---|---|---|
| wreck_bus | 10.15 × 2.88 × 2.46 | 4800 | 1024² | box |
| wreck_truck | 2.44 × 5.00 × 2.08 | 3800 | 1024² | box |
| market_cart | 2.90 × 1.54 × 1.78 | 3600 | 1024² | box |
| dead_tree | 3.79 × 3.19 × 4.20 | 2400 | 1024² | none |
| rubble_pile | 2.10 × 2.08 × 0.73 | 1498 | 1024² | none |

The bus, tree, rubble and truck have their base sunk 5 to 25 cm (`SINK`), so they sit in the ground on a slope.
