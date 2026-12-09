# Level 3 — The Street

## A1: The Slanted Bazaar (`l3_a1_slanted_bazaar.tscn`, task #385)

Greybox, 44 x 26 m, sloping downhill (about 2.6 degrees, 2 m over the long axis) from the entry (+Z) to the exit (-Z). Waves 1 to 3 use Jackal Claws and Pouncers only; Kites are a later task (`KiteOrbit1` marks the orbit point above the street).

### Layout (slope-local heights above the street)
| Tier | Height | What |
|---|---|---|
| Street | 0 m | 10 m wide gutter between two shanty rows; 3 diagonal rusted bus hulls (yaw +-35 deg) break line of sight and leave a 3.4 m lane each |
| Bus-hull tops | 2.2 m | reached by jumping from the 1.1 m step crates flush with each hull |
| Rooftops | 4.5 m | both rows joined by two wooden bridges (`BridgeNorth` z=+8, `BridgeSouth` z=-14) and by an alley walkway behind each alley |
| Perches / tall blocks | 6.7 m | 2.2 m above the roofs: grapple-only (a 1.6 m jump cannot reach them); each carries one `GrapplePoint` |

Cover is only 1.1 m (carts, step crates) or 2.2 m (hulls, perches, stall screens).

### Flow
Enter from the +3.5 m alcove, drop (one-way) into the throat, lockdown trigger fires when the street is touched. Fight downhill; exit through the `BlastShutter` at the bottom end.

### Routes
- **Ring A (street + west roof):** west alley ramp up to the roof, across `BridgeNorth` or `BridgeSouth`, down the east alley ramp. **Ring B (hull tops + east roof):** crate to hull top to the other lane, up the other ramp. The two rings cross at the bridges, so the layout is a figure-8, not a corridor.
- Every pocket has two exits: each alley opens onto the street and onto its ramp; each roof reaches the street by ramp and the opposite roof by bridge; hull lanes are always paired.
- Grapple chain (18-24 m apart): East Tower -> West Tower -> East Perch -> West Perch -> East Perch South -> West Perch South. `Grapple_2_WestTower` is visible from the entry alcove.

### Wave pressure
1. **Wave 1:** 6 Claws, three per alley (back-wall chute + side chute in each of the west and east alleys): a pincer from both sides of the street.
2. **Wave 2:** 3 Pouncers from rooftop chutes (hidden behind stall screens) + 4 Claws from the alleys: you are hit from above while the gutter fills.
3. **Wave 3:** 2 Pouncers + 7 Claws: the dense alley rush the Volley Gun is for.

Spawn chutes (`SpawnChute`) are all out of view from the entry (tested by raycast).

### Pickups
Health (`health_small`) on three rooftops; ammo (`ammo_rifle_pickup` + `ammo_volley_pickup`) at both street ends.

### Story placeholders
`Props/MarketCarts/MarketCart_HalfPacked_*` (half-packed carts with sacks and a dropped crate) and `Props/LaundryLines/LaundryLine_*` (hanging laundry, visual only) show a hasty evacuation. `WreckBackdrop` is a fog-exempt silhouette down the avenue.

### Levels lane standard
- **Teaches / tests:** the Volley Gun at close range against dense Claw rushes, and the grapple to get above Pouncers.
- **Says about the world:** a market street abandoned mid-pack, lines of washing still up; people left in a hurry, downhill, away from the wreck.
- **Points to the wreck:** the street slopes toward the exit and the fog-exempt wreck spire at the vanishing point.
- **Routes:** street gutter, hull-top lane, rooftops, two bridges, two alley ramps.
- **Navigation reads:** the downhill slope and the bright exit shutter pull forward; grapple rings on high perches mark the upper route. No reserved gameplay colours are used. No navmesh is baked (same as the other level arenas so far).
