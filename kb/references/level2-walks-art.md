# Level 2 walks art: the Rigger's Gap crane rig and the Cable Catwalk
Used by: #485

## References
| # | Reference | Where | What we take |
|---|---|---|---|
| 1 | Gantry crane (Wikipedia) | <https://en.wikipedia.org/wiki/Gantry_crane> | Portal cranes read from two tall legs and a cross beam; a dead one is just that frame with its hooks hanging slack. Our rig: two lattice masts at the trench lip, a cross cable, jibs reaching over the gap |
| 2 | Catenary (Wikipedia) | <https://en.wikipedia.org/wiki/Catenary> | A hanging cable sags in a smooth curve, deepest in the middle; shorter spans sag less. Every cable and support line is one `cp_cable_span` stretched between two points, so sag follows span length |
| 3 | Intermodal container (Wikipedia) | <https://en.wikipedia.org/wiki/Intermodal_container> | Containers stack in 1 to 3 tiers, corner castings aligned; a scrapyard stack reads from mismatched colours and one tier off true |
| 4 | Half-Life 2, Route Kanal (Valve developer wiki) | <https://developer.valvesoftware.com/wiki/Route_Kanal> | Same reference the Level 1 walks used: tight linear spaces read as neglected through trash and breakage, and the far end stays brightest |
| 5 | Borderlands art direction (80.lv) | <https://80.lv/articles/how-borderlands-devs-created-franchise-s-signature-art-style> | Big chunky shapes, ink lines, flat colour: no fine rust noise, bold silhouettes against the sky |

## What makes it good (our reading; these are stills and static spaces, not frame-measured)
- **Shape:** repetition with breaks: wall stacks of 1 to 3 tiers, a gap where the tally wall and the rigger's perch are, one tower taller than the rest.
- **Layers (gap):** wall of scrap stacks, heaps at their foot, trench with wrecked containers and platen faces on the cut walls, crane rig overhead, siphon cables running toward the wreck.
- **Layers (catwalk):** stacks lining the yard, a container tower with a slew mast, the lattice arm rising to the deck, support lines under the deck, cable bundles over it.
- **Value:** floor mid, stacks lighter and coloured, wreck darkest at the far end; the exit is the only warm-white shape.
- **Gameplay:** stacks hug the walls (about 3 m deep) so the walk stays clear; no dressing moves or adds collision.

## In our style
Flat Level 2 palette (rust, teal, ochre containers; black siphon cable), the crusher surface shader on greybox boxes, ink hull on kit props. Warm-white is the only guide colour; no amber, cyan, red or acid green.

## Checklist
- [x] Landmark from the start: the gantry (gap) and the container tower with its arm (catwalk)
- [x] Wreck backdrop scaled about 1.9x so it fills roughly a third of the sky slot between the walls
- [x] No collision moved or added; `test_level2_walks.gd` passes unchanged
- [x] Grapple pickup, hooks, story marker nodes untouched
