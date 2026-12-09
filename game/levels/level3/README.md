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

## C3A: The Shanty Overpass (`l3_c3a_shanty_overpass.tscn`, task #393)

~221 m, ~21 s at run speed. Entry yard, a ramp up to a cracked highway stub 5 m above the canyon street, a wreck pinch with a breached supply crate, a ramp down past market stalls into the Slanted Bazaar. Script `l3_c3a_shanty_overpass.gd` (`apply_entry_tools(player)` locks the kit to `[grapple]`; the Level 3 root calls it or `start_with` itself).

- **Job:** hand the player the **volley gun** just before the arena that needs it. `VolleyPickup` is `game/pickups/tool_pickup.tscn` with `tool = &"volley"`, set in a 2.4 m gap between two wrecks so the walk goes through it. Before it the volley mode cannot be selected; after it, it can (contract `tool-unlocks`).
- **Story beat:** the road above the street was cut off mid-flight; a supply crate was breached and its panel left open (someone took what they could carry and left the gun). Dead market stalls and stranded buses sit in the canyon below; the wreck sits at the avenue's vanishing point (`WreckFrame`, fog-exempt silhouette).
- **How it teaches:** the gun is on the only line through the pinch, so it is taken without a prompt; the next arena (dense Claw rushes) is the first place its spread pays off. Stalls beside the descent look smashable to promise the blast-based toys later.
- **Navigation:** one ramp up, one deck, one ramp down; rails and fences stop falls. The exit frame and `ExitWarm` light are warm white; no reserved colours.

## C3B: The Blast Breach (`l3_c3b_blast_breach.tscn`, task #393)

~231 m, ~22 s on the stair route. A roadblock yard with the satchel bandolier, a **cracked sheet-metal barricade** across the ground route (`CrackedBarricade`, `l3_cracked_barricade.gd`, opens only to a satchel blast via `Events.explosion`), a **6.5 m balcony** at its west flank, and a billboard overlook above the plaza.

- **Job:** hand the player the **satchel charge** and teach its two uses. `SatchelPickup` is a `tool_pickup.tscn` (`tool = &"satchel"`) beside the collapsed roadblock. The level root's kit on entry is `[grapple, volley]` (`apply_entry_tools`).
- **Story beat:** the road was sealed behind sheet metal when the wreck came down; the cracks are chalked. The overlook ends at a torn billboard looking down on the plaza floor, where the Brute placeholder stands (`A2Frame` marks the arena).
- **How it teaches:** (1) the barricade straight ahead is the only thing the satchel opens: bullets and melee leave it; (2) the balcony top is 6.5 m, out of reach of a jump (1.6 m) but inside the ~8 m blast-jump: stand against its face, blast at your feet, steer in. **Fallback:** a side stair on the west wall reaches the same balcony, whose far end ramps down to the street, so a player without the satchel (or who dislikes it) never dead-ends.
- **Secrets:** `SecretBillboardCatwalk` (Marker3D) marks where the billboard catwalk relic goes; the Overclock Breach secret is a later task.
- **Navigation:** the exit frame and `ExitWarm` are warm white; no reserved colours. Tests: `game/tests/test_level3_walks.gd`.

### Levels lane standard (both connectors)
- **Teaches / tests:** C3A the volley; C3B the satchel charge, detonation, the blast-jump.
- **Says about the world:** a street abandoned downhill from the wreck; the sealed road was meant to keep something out (or in).
- **Points to the wreck:** the wreck silhouette down C3A's avenue; C3B ends looking down on the Brute's plaza.
- **Routes:** C3A single line; C3B three (blast the barricade, blast-jump the balcony, side stair).
- **Navigation reads:** ramps and warm-white exits; cracked chalk lines mark the barricade.
