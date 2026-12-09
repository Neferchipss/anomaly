# Level 1 exit connector art: the dead run-off channel
Used by: #371. Extends [level1-walks-art.md](level1-walks-art.md) and [level1-windmill-basin-art.md](level1-windmill-basin-art.md).

## References
| # | Reference | Where | What we take |
|---|---|---|---|
| 1 | Inverted siphons (TxDOT Hydraulic Design Manual), already studied for #343 | <https://www.txdot.gov/manuals/des/hyd/chapter-10--storm-drains/section-7--conduit-systems/inverted-siphons.html> | A lined channel is a run of repeating precast panels, silt banked at the foot, a stain line where the water stood |
| 2 | Dust Bowl farms, Dorothea Lange / FSA (Library of Congress), already studied for #343 | <https://blogs.loc.gov/picturethis/2016/06/land-and-lives-turned-to-dust/> | Dead channels fill with drift: the floor is sand with broken crust plates, not clean concrete; nothing green |
| 3 | Half-Life 2, Route Kanal (Valve developer wiki), already studied for #343 | <https://developer.valvesoftware.com/wiki/Route_Kanal> | A drainage walk reads as neglected through stains, breakage and rubble at the wall foot; the exit is the lit opening at the far end |
| 4 | Our own Siphon Culvert (#343) and Windmill Basin (#342) | `kb/references/level1-walks-art.md` | Same stained-below, bleached-above panels, same silt plates, same flat Zone 1 colour with ink outlines, so the connector reads as the same works |

## What makes it good
- **Shape:** two long wall runs with panel joints every 4 m, rubble and brush only at the wall feet, ankle-height silt plates on the floor; the centre line stays clear.
- **Value:** floor lightest-mid, walls mid with a darker stained lower band, ceiling darkest, gate the only white. Daylight grates near the entrance are weak (0.4) so they never compete.
- **Wayfinding:** the gate frame and its fill are `#fff4e0`, unshaded; no amber, cyan, red or acid green anywhere.

## In our style
Photo grain and stains become flat colour blocks (`shaft_panel` waterline, `silt_patch`) under the comic surface shader with an ink outline on props; silt gets none.

## Checklist
- [x] Collision and `LevelExit` untouched; `test_level_1.gd` passes unchanged
- [x] Gate is the brightest thing in view
- [ ] Wreck through or above the gate: not possible. The roof (y 10.3) and end wall are solid collision and must not move, so the gate frames a lit opening instead.
