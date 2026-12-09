# Overpass Plaza set dressing (Level 3 arena 2): a collapsed highway interchange over a shanty plaza
Used by: #415. Layout, waves and routes are in `game/levels/level3/README.md` (#394); the shared look is `level3-slanted-bazaar-art.md` (#408).

Real-world references for what the objects are; our concept art (`design/refs/env-concept-3d/`) and the art bible decide how they look. Links only, no third-party media in the repo. Written 2026-12-09 from the pages' own descriptions (not re-fetched this session; none of these sites let us store images).

## References
| Reference | Where | What we take |
|---|---|---|
| Cypress Street Viaduct, Oakland (1989 collapse) | [Wikipedia: Cypress Street Viaduct](https://en.wikipedia.org/wiki/Cypress_Street_Viaduct) | A double-decked deck that pancaked: the upper deck lies flat on the lower, columns sheared at the joint, rebar fringes hanging from the slab edges. Our decks are thick slabs with a ragged, rebar-fringed broken edge, and the columns end in a sheared stub with bare bars. |
| Hanshin Expressway, Kobe (1995 earthquake) | [Wikipedia: 1995 Great Hanshin earthquake](https://en.wikipedia.org/wiki/1995_Great_Hanshin_earthquake) | A 600 m highway lying on its side with the road still intact: whole deck sections tilted, the guard wall still on them, the columns toppled the same way. The deck stays a recognisable road (lane stripe, wall rail) so the player reads "highway" at 40 m, and the damage is a few big tilts, not rubble. |
| Morandi Bridge, Genoa (2018 collapse) | [Wikipedia: Ponte Morandi](https://en.wikipedia.org/wiki/Ponte_Morandi) | One enormous broken silhouette against the sky and a city living right underneath it. The overpass is the landmark: from the entry the deck edge and two columns frame the north tunnel and the wreck beyond. |
| Cheonggyecheon, Seoul (elevated highway over a market, 1970s-2003) | [Wikipedia: Cheonggyecheon](https://en.wikipedia.org/wiki/Cheonggyecheon) | A shanty market living in the shade under a concrete highway: stalls jammed against the columns, tarps and corrugated lean-tos between the pillars, one warm light source per bay. Our crushed stalls cluster at column feet; the deck underside stays dark so the plaza reads warm and shadowed. |
| Gotthard Road Tunnel portal | [Wikipedia: Gotthard Road Tunnel](https://en.wikipedia.org/wiki/Gotthard_Road_Tunnel) | A portal is a heavy concrete frame around a black rectangle, with a stepped lintel, a darker inner ring and a painted number, and the road markings run straight into the dark. The north tunnel gets a thick frame, a lintel step, tread-scar ring marks and nothing visible inside. |
| Vehicles left by the 2011 Tohoku tsunami | [Wikipedia: 2011 Tohoku earthquake and tsunami](https://en.wikipedia.org/wiki/2011_T%C5%8Dhoku_earthquake_and_tsunami) | Buses and cars pressed flat against walls and under slabs: roofs folded down, one end lifted, wheels splayed. The Brute walked through here, so buses are flattened under its path, not stacked. |

## What makes it good (design targets, our measurements)
- **One long read:** from the entry the eye goes broken deck edge and its two columns, the dark tunnel portal under the deck, the wreck filling the northern sky. The deck is the darkest big shape; the plaza floor stays warm and mid-value so enemies read.
- **Collapsed, not rubble:** only a few large gestures (a sheared deck lip, tilted guard wall, a fallen slab on the north path); everything near the walkable lines is flat and low so it never hides a hitbox.
- **The wreck walked through here:** the tunnel portal has gouge scars; two flattened buses lie under the Brute's centre-line; the story bus at the entry keeps its tread scars.
- **Blast me:** each satchel ledge face is a cracked, spalled wall with bare rebar and bone-white fracture lines; the ledge edge above it is lit warm-white chalk. The rest of the plaza uses finer, darker cracks.
- **Spawns stay secret:** every `SpawnChute` is covered with a tarp over the casing and a strip curtain over the mouth (the Bazaar's pieces).

## In our style
Photo concrete, rust and rebar become flat zone-3 colours (warm concrete with teal accent from the sky swatch), hard 3-band light with halftone shadows; cracks and rebar are few thick shapes; props get the ink hull (flat paint decals and crack lines do not). Wayfinding follows the art bible: exits warm-white, locked exits black-and-bone chevrons, no amber / cyan / red / acid green on decoration.

## Checklist (a PR passes when all are true)
- [ ] Collision untouched: cover 1.1 m / 2.2 m, the two 5.5-7 m ledges and their satchel shortcuts, routes and sightlines as in #394; its test passes unchanged.
- [ ] No amber, cyan, red or acid green on decoration; the exit stays warm-white.
- [ ] The wreck still fills about half the northern sky.
- [ ] Spawn chute mouths are not visible from the main sightlines.
- [ ] Before and after shots side by side.
