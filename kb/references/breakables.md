# Breakable props (Salvage kit, #629)

What the kit is for: D-006 proposal C, "Smash everything": about 12 marked props per level break and add to the Salvage tally. Only marked props break, so the player must be able to tell a breakable from solid dressing at a glance, **without** a reserved colour (amber, cyan, red, acid green).

## What the references do (breakdown)
Researched from memory of shipped games (no images kept, per `kb/guides/references.md`); the Breakable and feel tasks should re-check them in play.
| Game | What it teaches |
|---|---|
| Half-Life 2 / DOOM Eternal | Breakables are a few repeating archetypes (crate, barrel, jar). Players learn the shape once: a wooden box with a brace reads "breaks". Silhouette and material do the job, not a glow. |
| Borderlands / Hi-Fi Rush | Pickups and breakables get a consistent *graphic mark* (a decal or paint shape) that is part of the art style, not a UI outline. |
| Forgive Me Father 2 | Comic ink lines make a clean "intact" silhouette; broken versions read through jagged edges, split planks and a lighter fresh-cut colour. |

Decisions taken from that:
1. **One mark, everywhere:** a bone-white plate with four iron rivets and an ink X (`bk_bone` + `bk_iron`). Bone white is the lightest hue in every zone palette, so it pops against sand, rust and olive, and it is not one of the four reserved colours. The X (not a plus) avoids a medical-cross reading. The mark is also exported alone (`bk_rivet_mark.glb`) so Breakable and level dressing can stick it on anything.
2. **Intact reads solid, broken reads open:** intact props are closed chunky volumes (crate, drum, cone lamp, jars on a tray, a mound with a propped tag). Broken versions are low and spread out, with fresh pale wood (`bk_wood_raw`), jagged teeth (drum, jars) and parts lying flat. Heights drop to under 0.45 m so the sight line opens.
3. **No reserved colours:** the lamp bulb is pale cream, glass is grey-green, never cyan.

## The kit
All in `game/art/props/breakables/` (source `art-src/props/breakables/build_breakables.py` -> `breakables.blend`; run `blender -b --python art-src/props/breakables/build_breakables.py`, then Godot `--import`).
| Piece (`bk_<kind>` / `_broken`) | Intact size (m) | Tris intact / broken | Origin | Drop (D-006 C) |
|---|---|---|---|---|
| crate | 0.9 cube | 312 / 300 | bottom centre | ammo or small health |
| drum | r 0.30, h 0.88 | 376 / 400 | bottom centre | fire or ink burst (enemies only) |
| lamp | shade r 0.34, hangs 1.1 below the hook | 332 / 284 | the hang point | ink burst |
| jar | three jars on a 0.78 x 0.4 tray, h 0.38 | 548 / 492 | bottom centre | ammo or small health |
| junk | 1.3 x 0.8 x 1.0 mound | 508 / 488 | bottom centre | Remnant sometimes |
| rivet_mark | 0.26 plate | 124 | plate centre, faces +Z | (decal) |

All under the 1.5k small-prop budget. Front faces +Z; the broken lamp keeps the same hang point (stub chain + crooked shade + shards); for a floor-level debris pose Breakable can drop the `_broken` model at the same transform.
Materials (`bk_wood`, `bk_wood_dark`, `bk_wood_raw`, `bk_rust`, `bk_rust_dark`, `bk_iron`, `bk_glass`, `bk_cream`, `bk_cloth`, `bk_bone`) are swapped to the comic surface shader + ink pass by name in `breakable_prop.gd` (`kind`, `broken` exports). It adds no collision and no break logic; Breakable owns both. The marked-prop hit volume should be the intact hull above, a convex box/cylinder, not the mesh.
Team art rule: no team-artist crate/drum models exist (base08 has none); the swarm's Windmill Basin crate and tipped-drum shapes (`build_windmill_kit.py`) were the starting point and the build helpers are the same.

## Proof
`game/art/props/breakables/breakables_lineup.tscn` (five intact at the back, broken in front, the bare mark in the middle) and `breakables_level1_still.tscn` (the same set on the Level 1 Dry Cistern floor, its lighting). Specs: `game/tools/shots/task-629.json`.

## Open
- Hit volumes, drops, debris and the comic word flash are the Breakable and feel tasks.
- Marked props in Level 1 are placed by the Level 1 placement task; keep each marked prop's mark facing the player's approach.
