# Level 3 walks art: the Shanty Overpass and the Blast Breach
Used by: #486

## References
| # | Reference | Where | What we take |
|---|---|---|---|
| 1 | Kowloon Walled City (Wikipedia) | <https://en.wikipedia.org/wiki/Kowloon_Walled_City> | Informal building grown upward, floor on floor, until the street is a slot between cliffs of mismatched windows, balconies, signs and hanging cables. Our wall rows are three to four tiers of `l3_stack_*` shanty floors; the sky is only a strip |
| 2 | Shanty town (Wikipedia) | <https://en.wikipedia.org/wiki/Shanty_town> | Makeshift dwellings of salvaged sheet, planks and canvas, built onto whatever is free: under and beside infrastructure. Our lean-tos are `l3_plank_bridge` walkways hung off the overpass walls, with carts, litter and laundry on them |
| 3 | Dharavi (Wikipedia) | <https://en.wikipedia.org/wiki/Dharavi> | Laundry, tarps and signs strung across narrow lanes at head height and above: the canopy over the deck is `l3_laundry_10` lines stretched across the whole corridor |
| 4 | Barricade (Wikipedia) | <https://en.wikipedia.org/wiki/Barricade> | Street barricades are built from what is at hand (carts, paving, sheet, furniture), higher than a person, spanning wall to wall. Ours is the cracked sheet plate with a crown of shanty floors and litter, so it reads as built, not placed |
| 5 | Jersey barrier (Wikipedia) | <https://en.wikipedia.org/wiki/Jersey_barrier> | Precast concrete slabs, low and wide with a sloped base: the roadblock slabs in front of the satchel bench wear `l3_op_barrier` shells |
| 6 | Half-Life 2, Route Kanal (Valve developer wiki) | <https://developer.valvesoftware.com/wiki/Route_Kanal> | Same reference as the Level 1 and 2 walks: a long linear space reads as neglected through trash, wear and breakage, and the far end stays brightest |

Pages are cited from what they are known for; we did not measure frames. Nothing here is a copy of a real place.

## What makes it good (our reading)
- **Shape:** repetition with breaks. Wall stacks every 6 m with a different floor layout each time; one billboard breaks the rhythm.
- **Layers (overpass):** canyon street at the bottom, shanty rows up both walls, hanging walkways beside the deck, the deck itself, a laundry canopy overhead, the wreck above everything.
- **Layers (breach):** street with tread scars, roadblock slabs, shanty rows, the plated barricade with its rubble crown, the stair and balcony above, the wreck.
- **Value:** floor mid, shanty rows busiest and darkest, wreck darkest of all (fog-exempt) so it reads as the one big shape; warm-white exit light stays the brightest.
- **Gameplay:** dressing hugs the walls (at most 1.1 m deep) or hangs above head height; the walkable width, pickups and the cracked barricade are untouched.

## In our style
Photo grain and stains become the Level 3 comic surface shader (`bazaar_surface.gdshader`: flat colour blocks, hard edges) and the kit's ink outline. Palette stays warm rust, plank, cream and faded teal. Warm-white (`#fff4e0`) is the only guide colour; no amber, cyan, red or acid green.

## Checklist (a PR passes when all are true)
- [ ] Overpass reads as shanties built onto a highway in a still from the walk start; wreck fills about 45% of the sky slot
- [ ] Breach reads as a barricaded street: roadblock cluster at the start, tread scars leading to the plated barricade
- [ ] One landmark per walk readable from the start (wreck billboard on the wall)
- [ ] No collision added or moved; `test_level3_walks.gd` passes unchanged; the barricade still opens to a satchel
- [ ] Volley crate, satchel bench, exit light, `[STORY BEAT]` markers still read
