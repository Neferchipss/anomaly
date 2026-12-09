# Level 5 walks: the Breach Intake and the Spine Catwalk (inside the wreck)
Used by: #446

## References
| # | Reference | Where | What we take |
|---|---|---|---|
| 1 | Half-Life 2, Route Kanal and the Citadel interior (Valve developer wiki) | <https://developer.valvesoftware.com/wiki/Route_Kanal> | A linear walk that ends on a bright shape; a huge machine seen from a narrow path |
| 2 | Borderlands art direction (80.lv) | <https://80.lv/articles/how-borderlands-devs-created-franchise-s-signature-art-style> | Big chunky shapes and flat colour keep an industrial interior readable |
| 3 | ULTRAKILL, vertical machine halls (game, no breakdown link) | Not studied for this task | Open drops beside a thin walkway, moving machinery as backdrop |
| 4 | D-003 Proposal C, Level 5 | `design/decisions/D-003-level-structure/proposals/C.md` | The theme: dark steel ribs, pistons overhead, cables converging to furnace light, rising girder bridge |

Status: no frame-measured breakdown. Refs 1 and 2 are the only ones cited with a link. Ref 3 is a game I know, not one I studied for this task.

## What makes it good (our reading; the walks are static greybox, nothing is frame-measured)
- **Shape:** rib arches every 14 m as a rhythm toward the end; pistons high above the head, never in the walk width; the bridge narrow with low rails and a big drop beside it.
- **Layers (C5A):** sunlit yard, dark rib tunnel, moving pistons, cables overhead, ember glow at the far end.
- **Layers (C5B):** girder ramps, terminal and cache landing, glowing core under the bridge, shuddering arches ahead.
- **Value:** the route is lit by neutral fill; the brightest shape at the end of each view is the warm-white exit frame.
- **Motion:** piston stroke is a slow rise and a hard slam (period 3.4 s), staggered phases; head bottom stays at least 8.5 m above the floor.
- **Gameplay:** moving geometry reads as dangerous but never blocks; each walk is 18-25 s at run speed.

## In our style
Photographed machinery detail → flat dark steel blocks with the comic surface shader and ink edges; furnace and core glow is ember set dressing only. Warm white `#fff4e0` is the only wayfinding colour; no amber, cyan, red or acid green.

## How ours compares
Greybox only: the shapes, rhythm and light direction follow the references, but there is no material or prop detail yet (art pass later). No side-by-side comparison was made.

## Checklist (a PR passes when all are true)
- [ ] The Breach Intake reads in a still as a dark tunnel with furnace light at the far end
- [ ] Pistons visibly move and never come near the path
- [ ] The Catwalk reads as a rising bridge into a chamber with a core below
- [ ] Exits are warm white; no reserved colours used for wayfinding
- [ ] Both walks 18-25 s in the headless test
