# Level 1 walks art: sun-bleached ridge track and dry siphon culvert
Used by: #343

## References
| # | Reference | Where | What we take |
|---|---|---|---|
| 1 | Arthur Rothstein, Dust Bowl fence, Cimarron County, 1936 | <https://history.iowa.gov/history/education/educator-resources/primary-source-sets/dust-bowl/dust-bowl-farmer-cimarron-county> | Fence posts half drowned in drift: short, leaning, uneven heights; sand banked against the line; nothing green |
| 2 | Dorothea Lange / Rothstein abandoned Dust Bowl farms | <https://blogs.loc.gov/picturethis/2016/06/land-and-lives-turned-to-dust/> | Dead fields read from furrows that run to the horizon plus sparse dry stubble, not from props; vehicles left where they stopped |
| 3 | Inverted siphons (TxDOT Hydraulic Design Manual) | <https://www.txdot.gov/manuals/des/hyd/chapter-10--storm-drains/section-7--conduit-systems/inverted-siphons.html> | A siphon runs full, and slow water drops silt: stain to a high waterline, silt banked along the walls, repeating precast joints |
| 4 | Half-Life 2, Route Kanal (Valve developer wiki) | <https://developer.valvesoftware.com/wiki/Route_Kanal> | Tight linear drainage spaces read as neglected through trash, stains and breakage; light openings pull the player on |
| 5 | Borderlands art direction (80.lv) | <https://80.lv/articles/how-borderlands-devs-created-franchise-s-signature-art-style> | Wasteland that stays readable: big chunky shapes, ink lines, flat colour; layered rock instead of noisy texture |

## What makes it good (our reading of the references; not frame-measured, these are stills and static spaces)
- **Shape:** repetition with breaks. Culvert joint every 4 m; fence post every 2 m with one fallen or leaning; rock strata as horizontal bands with an uneven lip.
- **Layers (culvert):** concrete shell, waterline (stain below, bleached above, crust ridge between), vertical drip streaks, silt wedge at the wall foot, the occasional broken piece.
- **Layers (ridge):** rock face, loose boulders at its foot, dry brush, wheel ruts, fence at the drop, dead field below, wreck on the horizon.
- **Value:** ground lightest, walls mid, wreck darkest. The route ends in the brightest shape (sky gap, exit arch).
- **Gameplay:** no dressing taller than ankle height inside the walkable width unless it hugs a wall; nothing competes with the wreck or the exit light.

## In our style
Photo grain and soft stains → flat Zone 1 colour blocks with hard edges and the comic surface shader; ink outline on props and rock, none on drifts and stains.
Warm-white (`#f4e8d0` family) is the only guide colour; no amber, cyan, red or acid green.

## Checklist (a PR passes when all are true)
- [ ] Ridge reads as an outdoor track above dead fields in a still at eye height; wreck visible
- [ ] Culvert reads as a concrete drain under a road: joints, waterline, silt, broken road deck overhead
- [ ] No collision added or moved; connector tests pass unchanged
- [ ] Severed cable, grapple alcove, cracked bulkhead, buggy story and exit light still read
