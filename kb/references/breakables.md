# Breakable props (Salvage kit, #629)

What the kit is for: D-006 proposal C, "Smash everything": about 12 marked props per level break and add to the Salvage tally. Only marked props break, so the player must be able to tell a breakable from solid dressing at a glance, **without** a reserved colour (amber, cyan, red, acid green).

## References
Found by web search on 2026-12-10 (titles and snippets only; the pages were not read in full and carry no timestamps, so re-open them before leaning on any detail). No page found covers "how breakables are marked" end to end; the closest written material is below. Third-party images are not kept (`kb/guides/references.md`).
| Source | Where | What we take |
|---|---|---|
| Game Developer, "Visual cues in level design" | https://gamedeveloper.com/design/visual-cues-in-level-design | Interactive objects (explosive barrels, switches) should carry a consistent symbol that signals function. Ours: one rivet mark on every breakable. |
| 80.lv, "Defining environment language for video games" | https://80.lv/articles/defining-environment-language-for-video-games/ | Players read function from shapes they already know and from a clear silhouette; obscured silhouettes are harder to recognise. We keep crate/drum/jar/lamp archetypes as closed, chunky outlines. |
| Kotaku, on the Resident Evil 4 remake's crates | https://kotaku.com/resident-evil-4-remake-design-crate-signposting-obvious-1850238136 | Under-signposted breakable crates can frustrate players. Our answer: always mark them. |
| 80.lv, "How Borderlands devs created the franchise's signature art style" | https://80.lv/articles/how-borderlands-devs-created-franchise-s-signature-art-style | The stylised/comic reference: details are inked on instead of normal-mapped, with imperfect ink strokes. Our X is an ink-drawn graphic on a bone plate, not a UI outline. |
| Giant Bomb, "Exploding Barrel" | https://giantbomb.com/wiki/Concepts/Exploding_Barrel | Shipped games flag the dangerous barrel with one colour (red/yellow). We cannot (amber, cyan, red and acid green are reserved), so shape plus the bone mark replace colour. |

Not found: a frame-timed breakdown of any game's breakable marking, or any source on Hi-Fi Rush or Forgive Me Father 2 breakables. The earlier version of this file cited those from memory; that is dropped.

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

## Compared with our proof
`task-629-lineup.png` (camera about 6 m back, flat light), checked 2026-12-10:
- The mark reads at that distance on the crate, drum, junk pile and the free-standing plate: bone disc, black X, clear against wood and rust.
- It is weak on the **hanging lamp** (small, on a sloped shade, tilted away when broken) and on the **jars** (tiny, on the tray end). For the Level 1 placement: face lamp and jar marks toward the approach, or Breakable can enlarge the plate on those two. Not changed here.
- Intact vs broken reads clearly (closed volumes vs flat planks, jagged drum and jar teeth).

## Proof
`game/art/props/breakables/breakables_lineup.tscn` (five intact at the back, broken in front, the bare mark in the middle) and `breakables_level1_still.tscn` (the same set on the Level 1 Dry Cistern floor, its lighting). Specs: `game/tools/shots/task-629.json`.

## Open
- Hit volumes, drops, debris and the comic word flash are the Breakable and feel tasks.
- Marked props in Level 1 are placed by the Level 1 placement task; keep each marked prop's mark facing the player's approach.
