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

Total: 66,096 tris; five 512² and nine 1024² textures (about 7 MB of VRAM with mipmaps).

- `padlock` and `furnace_vent` match the greybox `SecretPadlock` (0.7 m tall) and `FurnaceVent` (3 m square, height squashed to 0.35 m). Neither is wired in. The padlock's amber lens is its weakpoint, so use it only for that.
- `gas_cylinders` and `toolbox` were repainted from red to rust: red is reserved for Rage (`kb/art-bible.md`).
