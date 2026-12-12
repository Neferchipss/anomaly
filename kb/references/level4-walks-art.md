# Level 4 walks set dressing (Trench, Gallery, Checkpoint Rampart) from the base08 kit
Used by: #451. Layouts are in `game/levels/level4/README.md` (#602, #449); pieces come from the team artists' base08 kit (`kb/references/team-art-sources.md`). Same method as the Killing Yard (`level4-killing-yard-art.md`, #604).

Real-world references for what the objects are; the art bible and our concept art decide how they look. Links only, no third-party media in the repo. Written 2026-12-11 from the pages' own descriptions (not re-fetched this session).

## References
| Reference | Where | What we take |
|---|---|---|
| Trench revetment (WW1 / Cold War fieldworks: posts and facing panels holding the bank) | [Wikipedia: Trench](https://en.wikipedia.org/wiki/Trench) | Upright posts every few metres with flat facing between them. The trench banks get kit revetment panels (`b08_wall_1x0p125x1_j`) between kit posts (`b08_support_post`): the trench reads dug and held, not cut out of a box. |
| Checkpoint gatehouse with a vehicle barrier arch | [Wikipedia: Checkpoint](https://en.wikipedia.org/wiki/Checkpoint) | A heavy chamfered portal in the wall, narrow door, wide shoulders. The kit's gate arch hall (`b08_gate_arch_hall`, 132 tris: the artists' `b08_gate_arch` is 5,820 and would eat the level's triangle headroom) is the Rampart's gatehouse: a wide one in the entry wall, a narrow one over the exit portal. |
| Concrete blast-wall compounds (Green Zone T-walls) | [Wikipedia: Blast wall](https://en.wikipedia.org/wiki/Blast_wall) | One tall enclosure of repeated panels. Long `b08_wall_6p125x0p125x5p25` plates (152 tris each, stretched along the wall) line the Trench, the Gallery and the Rampart walls and bunkers. |
| Hardened gun emplacements aimed at a threat | [Wikipedia: Pillbox](https://en.wikipedia.org/wiki/Pillbox) | Squat chamfered bunker, firing slit on the threat side. The eight Trench emplacements are `b08_block_3x2p625x1p125_c`; the greybox's front lip stays bare so the slit and barrel still read. |
| Dragon's teeth, floodlights, sandbag walls | see `level4-killing-yard-art.md` | Small procedural additions from `yard_prop.gd` where the kit has none. |

## What makes it good (design targets)
- **One built enclosure:** every long wall is the same plate / panel language, so Trench, Gallery and Rampart read as one outpost.
- **The gate frames the wreck:** the gate frame over A1's entry and the gatehouse arch in A1's own walls are the same kit shape.
- **Weathered, not new:** the concrete and gunmetal materials are on the kit's trim shader (rust creeps up from the ground, grime streaks down); floors carry no rust, so no red specks on the walking line.
- **Cover is still cover:** collision, 1.1 / 2.2 m heights, hooks and routes are unchanged; every dressing node is visual only.

## Checklist (a PR passes when all are true)
- [x] Collision untouched; each scene's existing test passes unchanged.
- [x] No amber, cyan, red or acid green on decoration; slate kit material only.
- [x] Chutes, doors, slits, hooks and pickups are not covered.
- [x] Before and after shots from the same three cameras.

## Small pieces (#858)
The same blast-wall / pillbox references: real bunker faces carry conduit, vent boxes, hatches and rivet plates in clusters at head height, with bare wall between them. Layout: `game/levels/level4/dress_small_pieces.py`. Slate material only (the orange reads red in shade).
