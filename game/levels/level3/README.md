# Level 3

## The assembled level (`level_3.tscn`, #1511)

DESIGN "Levels: 3 levels + the boss": **A1 Checkpoint Rampart → A2 Killing Yard → A1 Furnace Foundry → exit** (into the boss stage). Pieces from `level4/` and `level5/`, instanced whole and joined door to door (links 13 and 16 m); `Level3.STRIP` removes stand-alone extras, `Seams` and `ExitRun` close the openings. Positions: Rampart `(0, 8.5, -19.6)`, Yard `(0, 5, -71.5)`, Foundry `(-6, 0, -133)` (at y 0 because its Kite band is world height). The Ledger (#1927): 12 Salvage, 5 Remnants, a padlock Secret (Yard west wall) and a satchel-or-grapple tool Secret (Rampart south-east corner, sign in the start alcove) holding the Contraband. It reuses `l4_ledger_layer.tscn` and `l5_ledger_layer.tscn`: the arena items stay put, the finds from the dropped walks are moved by `Level3.FIND_SPOTS`, and the Level 4 Remnant pickups take the `l3_*` catalog ids (`Level3.REMNANT_IDS`, the catalog ties each id to one level). Signs must stay 20 m from spawns and outside lockdown volumes (`test_level_signs.gd`). Test `test_level_3.gd`, `test_level_3_ledger_finds.gd`, shots `task-1511.json`, `task-1927.json`.

### Side task: the way back to the Rampart (#1516, `ShortcutYard`, `l3_shortcut.gd`)

The Yard is entered by a 3.5 m drop, so it was one-way. A dark `GrapplePoint` waits in its entry alcove (`(0, 9.9, -44.6)`), black-and-bone chevrons under it. The lock is a `SecretPadlock` on the back of a post on the north bunker ledge (`(18, 11.75, -90.5)`): get up there, get behind the post and shoot the amber keyhole. Once the padlock is shot **and** the Yard is won, the hook lights, the chevrons turn warm white and the grapple carries you back into the Rampart. No Ledger item or cache sits behind it (the level's layers have none left to move). Test `test_level_3_shortcuts.gd`, shots `task-1516.json`.

The sections below describe the street pieces (Shanty, Bazaar, Breach, Plaza, Dump, dressing, Ledger layer) that left this level; the Bazaar and Plaza are in Level 2 since #1510. "Level 3 space" in them means the old assembly, kept as the test fixture `l3_street_assembly` under `game/tests/fixtures/`.

## The Ledger map (`l3_ledger_layer.tscn`, task #663)

The fun layer (D-006 proposal C) is one scene, `L3Ledger`, instanced by `level_3.tscn`; positions are in Level 3 space (z runs -Z from the start; pieces: Shanty 0 to -240, Bazaar -232 to -283, Breach -289 to -520, Plaza -526 to -564). `level_id = level_3`. Test: `game/tests/test_level3_ledger.gd`.

| Where | Marked props (12) | Remnants (5) | Secrets / other |
|---|---|---|---|
| **C3A Shanty Overpass** | `l3_m01` crate (yard W), `l3_m02` drum (yard E), `l3_m03` crate (deck W), `l3_m04` junk (plaza end) | `l3_boot` (east side, plaza end) | sign `sign_01` (yard), `sign_02` (plaza end) |
| **Open Secret `l3_open`** (yard, east wall, z -22) | `l3_m11` crate, `l3_m12` drum inside | | padlock on the door; the amber keyhole is the weakpoint, shooting it opens the door and the padlock drops off |
| **A1 Slanted Bazaar** | `l3_m09` crate (west roof) | `l3_ration_tag` (east roof) | 3 cover crates = the bus-hull step crates (hits: 2, ammo only, cap per arena) |
| **C3B Blast Breach** | `l3_m05` crate, `l3_m06` drum (ground), `l3_m07` jar (balcony), `l3_m08` crate (overlook) | `l3_wedding_wire` (balcony far end) | sign `sign_03`, tableau `tableau_sign_barricade` near the barricade |
| **Tool Secret `l3_tool`** (Breach east wall, z -62 local) | | `l3_radio_battery` | sealed vent plate, `tool = satchel`, blast it or blast-jump into it; holds Contraband `l3_contraband` |
| **A2 Overpass Plaza** | `l3_m10` jar (overpass deck W) | `l3_work_card` (exit corridor, east side) | 2 cover crates (new, 1.1 m, floor) |

Counts: 12 marked props (10 on routes + 2 in the Open pocket), 2 inside arenas; 5 Remnants (2 beside the route, 2 in connectors, 1 in the Tool pocket); 2 Secrets. The cracked barricade (`l3_cracked_barricade.gd`) is on the Breach's centre-east ground route; the vent is on the east wall 12 m before it, so the two never share a wall.

**Toys (#1125, unmarked, no reward; `Toys` node, `level1/toy_prop.gd`):** `ShantySign` (`sign_06`, Shanty east rim at z -40), `BreachShell` (dormant jackal shell, Breach floor at z -340) and `OverlookSign` (`sign_07`, Overlook west rim at z -490). Each falls flat when shot and creaks back up in under 3 s; all at least 20 m from every `SpawnChute`. Test `test_level_toys.gd`.

`l3_ledger_layer.gd`: each Bazaar `CoverCrate_A1_n` replaces a step crate CSG box (the arena test still measures the box; its own collision is switched off and it hides when the cover crate breaks). `l3_contraband.gd`: the Contraband pickup (stand-in art until a Contraband kit exists); it reports `Ledger.report_contraband` once.
Proof-only overlays are in `proof/task_663_*`.

## Baked arena (#1878)

Only `l3_a2_overpass_plaza` is baked by `game/tools/bake_csg.gd` (recipe: `level4/README.md` -> Baked pieces); the Slanted Bazaar is still CSG. Edit `blockout/l3_a2_overpass_plaza_blockout.tscn`, re-bake, never instance the blockout. `--scope=` for every node `Level2.STRIP` removes (`Geometry/Walls/AlcoveWallBack`, `Geometry/Walls/ExitStubBack`, `Geometry/WreckLandmark`). Gotchas: a CSG box with art hung on it stays as a plain `Node3D` of the same name; a box with `layers = 0` is collided but not drawn; floors and boxes under 1 m have `cast_shadow = 0` in the blockout, because `Level2._drop_flat_shadows` cannot pick them out of a merged mesh. `test_perf_budget.gd` does not count CSG meshes in `draw_items`/`tris`, so a bake can raise those two numbers while drawing fewer surfaces: add one per root CSG before comparing.

## Keeping the player in (#1999)

The plaza's own `PropSolids` body (in the baked scene **and** the blockout) makes the hung wall shacks, the tunnel portal, the flattened buses (low walk-over mounds) and the exit lamps solid: move the art and move its shape. The walls carried up to 50 m against satchel chains are `OOBBlockers` in `level_2.tscn`, not in the arena scene, where they would count as wall in `test_arena_wall_height.gd` and break its lip check. Test `test_reach_overpass_plaza.gd`.

## A2 — The Overpass Plaza (`l3_a2_overpass_plaza.tscn`, task #394)

Greybox, 44 x 38 m, 2.5 tiers: sunken circular transit square (`0 m`), dual outer-ramp mid-terraces (`+3.25 m`), broken concrete highway overpass (`+6.5 m`) cutting East–West across the square, and two flanking satchel-shortcut ledges (`+6.0 m`, `Ledge_NW` and `Ledge_NE`). Controller `l3_a2_overpass_plaza.gd`, arena id `l3_a2_overpass_plaza`.

```
                  N  (NorthTunnelShutter @ x=0, Brute bay behind; ExitDoor BlastShutter @ x=+8)
        /------------[  TUNNEL  ]-----[EXIT]---\
       / Ledge_NW (+6m)               Ledge_NE  \    Ledge_NW/NE: +6.0 m satchel blast-jump shortcuts
      /  (GP + Pouncer)  PierNW  PierNE (GP+Pnc) \   6 freestanding 2.2 m concrete piers + 4 x 1.1 m barriers
     |  catwalk            PierNC         catwalk |
   W |============[ Broken Overpass (+6.5m) ]=====| E  GP_OverpassCenter @ (0, 6.6, +1.5)
     |  upper ramp         (gap N)     upper ramp |    5.7 m clearance underneath for the 3.4 m Brute
      \  MidTerrace (+3.25) PierSC  MidTerrace   /     SW/SE outer ramps climb 0 -> +3.25 -> +6.5 m
       \  (GP_SW)  PierSW  [BusHull] PierSE(GP_SE)     StoryBeat_ScorchedBusHull at south entry
        \-----------------[ENTRY +3.5m]---------/
                  S  (PlayerSpawn @ +3.5 m overlook, EntranceDoor, one-way drop-in)
```

**Flow.** The player spawns on the `+3.5 m` south overlook (`PlayerSpawn`), sees the scorched centaur-tread scars gouged straight through a torn transit bus hull at the entry, spots `Grapple_OverpassCenter` and both mid-terrace hooks ahead, and drops one-way into the sunken circular plaza (`TriggerVolume` at `Z = +14.5`, sealing `EntranceDoor` behind). Clearing Wave 1's Claws triggers Wave 2, which blasts open `NorthTunnelShutter` so the Brute bursts out of the north tunnel into the plaza while flanking Claws pressure the piers. Clearing Wave 2's Claws (leaving the Brute alive at 25% wave remaining) launches Wave 3's rooftop Pouncers and Claws alongside the surviving Brute. Clearing every enemy lifts the northeast `ExitDoor` `BlastShutter` toward the Colossal Wreck.

**Waves** (`l3_a2_wave_1..3.tres`; all fodder from out-of-view `SpawnChute` props, Brute behind the north tunnel):
| Wave | Enemies | Pressure from |
|---|---|---|
| 1 | 7 `JackalClaw` | 7 recessed West/East flank `SpawnChute`s under the ramps, catwalks, and north ledges — teaches the sunken figure-8 circuit, outer ramps, and pier spacing |
| 2 | 1 `Brute` + 3 `JackalClaw` | `NorthTunnelShutter` (`BlastShutter` scaled `1.6 x 1.5` for the 3.4 m Brute) opens on Wave 2 start; the Brute strides south down the central avenue sweeping its gatling across the 2.2 m concrete piers while 3 flank Claws flush the player off static cover (`advance_ratio_override = 0.25` so Wave 3 starts as soon as the Claws die while the Brute stays alive) |
| 3 | 2 `JackalPouncer` + 4 `JackalClaw` (+ surviving `Brute`) | Pouncers emerge from `Ledge_NW` and `Ledge_NE` (`+6.0 m`) to leap down onto anyone holding the overpass or piers, while 4 floor Claws push from W/E flank chutes; the Brute remains active until killed |

**Routes to the Brute's back.** When the Brute steps out of the north tunnel (`Z = -19..-9`) facing south toward the central concrete piers (`Pier_NorthCenter`, `Pier_NW`, `Pier_NE`), the player has four fast flanking paths behind it:
1. **Direct satchel blast-jump:** drop a satchel at the open north-plaza launch pad beneath `Ledge_NW` (`(-8.5, 0, -13.5)`) or `Ledge_NE` (`(+8.5, 0, -13.5)`) to vault straight onto the `+6.0 m` ledges behind the Brute's shoulder/rear arc.
2. **Grapple over the line:** hook from floor or `Grapple_OverpassCenter` (`(0, 6.6, +1.5)`) directly to `Grapple_NW_Ledge` (`(-11.5, 6.1, -13.5)`, `18.9 m`) or `Grapple_NE_Ledge` (`(+11.5, 6.1, -13.5)`, `18.9 m`), or chain NW ↔ NE (`23.0 m`) directly behind the Brute's back.
3. **Outer ramps + overpass catwalks:** run up the SW or SE two-stage outer ramp (`0 -> +3.25 -> +6.5 m`) onto the broken overpass, then sprint north down `WestSpurCatwalk` / `EastSpurCatwalk` onto the NW/NE ledges — or drop straight through the broken overpass gap behind the Brute.
4. **Pier-to-pier floor ring:** sprint `5.0 m` pier-to-pier (`Pier_NW` ↔ `Pier_NorthCenter` ↔ `Pier_NE`, `< 0.5 s` at `10.5 m/s`) during the 1.0 s white-hot gatling spin-up, then wrap the wide `6.2 m` outer circular transit lane past the overpass columns.

**Pickups & markers.** Large health (`+50`) and a satchel pack sit exposed on the `+6.5 m` overpass deck; small health sits on `Ledge_NW` (`+6.0 m`) and the East floor rim; a second satchel sits on `Ledge_NE`; Volley shells sit on the West and East outer rims (`X = ±16.8`), and Assault Rifle ammo sits on the NW and NE outer rims (`Z = -16.6`). `KiteOrbit1` (`Marker3D` at `(0, 11, -4)`) reserves the aerial orbit point for the later Scrap Kite wave task.

**Containment.** 8-sided chamfered perimeter walls rise to `17.5 m` (`11.0 m` above the `+6.5 m` overpass deck) and carry continuous `2.4 m` inward overhang lips (`Y = 16.3..17.5 m`) so a satchel blast-jump launched from the overpass deck bounces cleanly back inside. Both the north tunnel bay behind `NorthTunnelShutter` and the exit stub behind `ExitDoor` are fully enclosed.

### Levels lane standard
- **Teaches / tests:** the Brute's gatling cadence (break line-of-sight pier-to-pier during spin-up, pistol the shoulder feed drum) and full-kit movement mastery — chaining outer ramps, 18.9–23.5 m grapple routes, and 6.0 m satchel blast-jump shortcuts to reach high ground and flank behind heavy fire.
- **World story:** a sunken urban transit roundabout bisected by a collapsed highway overpass; scorched centaur-tread scars torn straight through a stalled evacuation bus at the entry lead dead-north into the breach tunnel.
- **Points to the wreck:** the fog-exempt dark maroon Colossal Wreck silhouette fills ~50% of the northern sky directly behind the north tunnel and warm-white northeast `ExitDoor`, reinforced by overhead siphon cables running north across the plaza.
- **Routes:** circular outer transit ring + figure-8 inner pier lanes under the overpass, two outer ramps (`0 -> +3.25 -> +6.5 m`) with north catwalks to the `+6.0 m` ledges, direct floor-to-ledge satchel blast-jump shortcuts, and a 5-point grapple network (`18.9–23.5 m` edges) — minimum 2 exits from every pocket and zero dead ends.
- **Navigation:** faded tarmac lane markings, scorched centaur tracks, overhead siphon cables, the looming northern wreck silhouette, and neutral warm-white `#fff4e0` exit framing guide the eye without HUD arrows or reserved gameplay colours.

## A1: The Slanted Bazaar (`l3_a1_slanted_bazaar.tscn`, task #385)

Greybox, 44 x 26 m, sloping downhill (about 2.6 degrees, 2 m over the long axis) from the entry (+Z) to the exit (-Z). Waves 1 to 3 use Jackal Claws and Pouncers only; Kites are a later task (`KiteOrbit1` marks the orbit point above the street).

### Layout (slope-local heights above the street)
| Tier | Height | What |
|---|---|---|
| Street | 0 m | 10 m wide gutter between two shanty rows; 3 diagonal rusted bus hulls (yaw +-35 deg) break line of sight and leave a 3.4 m lane each |
| Bus-hull tops | 2.2 m | reached by jumping from the 1.1 m step crates flush with each hull |
| Rooftops | 4.5 m | both rows joined by two wooden bridges (`BridgeNorth` z=+8, `BridgeSouth` z=-14) and by an alley walkway behind each alley |
| Perches / tall blocks | 6.7 m | 2.2 m above the roofs: grapple-only (a 1.6 m jump cannot reach them); each carries one `GrapplePoint`. `Perch_P2` is a 1.1 m slab (top 7.0 m): it hangs over the east alley ramp and a full block left no headroom (#1947) |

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
3. **Wave 3:** 2 Pouncers + 7 Claws + 1 Kite (`KiteOrbit1`, `../KiteOrbit1` in the wave file; #751): the dense alley rush the Volley Gun is for, with an air threat overhead.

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
- **Secrets:** `SecretBillboardCatwalk` (Marker3D) marks where the billboard catwalk relic goes.
- **Navigation:** the exit frame and `ExitWarm` are warm white; no reserved colours. Tests: `game/tests/test_level3_walks.gd`.

### Levels lane standard (both connectors)
- **Teaches / tests:** C3A the volley; C3B the satchel charge, detonation, the blast-jump.
- **Says about the world:** a street abandoned downhill from the wreck; the sealed road was meant to keep something out (or in).
- **Points to the wreck:** the wreck silhouette down C3A's avenue; C3B ends looking down on the Brute's plaza.
- **Routes:** C3A single line; C3B three (blast the barricade, blast-jump the balcony, side stair).
- **Navigation reads:** ramps and warm-white exits; cracked chalk lines mark the barricade.

## Exit lamps (task #830)

`BreadcrumbLamps` (the Level 1 script, `levels/level1/breadcrumb_lamps.gd`, warm-white `#fff4e0`, no shadows) sits at each arena's exit stub: lamps in a zig-zag leading out of the exit opening (±1.4 m off the stub centre line, 0.9 m above the stub floor, 2.5 m apart) plus one 5 m / 38° downward `ExitGlow` spot. Dim until `Events.arena_cleared` for the arena id, then they fade up. A1 `l3_a1_slanted_bazaar`: 2 lamps in the exit corridor (z -23.4 and -25.9). A2 `l3_a2_overpass_plaza`: 3 lamps in the exit stub (x 8, z -20.2 to -25.2); it follows the arena clear, not `NorthTunnelShutter`. Test: `game/tests/test_l3_exit_lamps.gd`.

## The Dump (`dump/l3_dump.tscn`, task #1126)

D-006's could-have smash room: a 7 x 16 m junk shed against the east wall of C3A's end plaza (level space `x 7..14`, `z -210..-226`), door facing the street at `z -213`, well off the centre line. `level_3.tscn` instances it as `Dump`; deleting that node removes the whole feature.

- **Rule:** the 60 s clock starts when you step in (or break something). Break all 30 props in time and the Contraband `l3_dump` appears. Out of time: leave and step in again for fresh props and clock.
- **Props:** `junk`, `drum` and `lamp` only, `marked = false` (no supply drops, no Salvage). Two screens make a zigzag, so some are only reachable by moving.
- **Cost:** the street only holds the shed shell. The room is built the first time you come within 4 m of the door and hidden when you leave.
- **Test:** `game/tests/test_l3_dump.gd`. **Proof:** `tools/shots/task-1126.json` drives `dump/proof/l3_dump_proof.tscn`.
- **Levels lane standard:** tests fast target clearing on the move; says people piled what they could not carry; the shed sits in the wreck-facing avenue's side, never blocking the view; one door, one room; a bone frame and a bare bulb mark the way in, no reserved colours.

## Street dressing (#902)

`l3_street_dressing.tscn` (instanced as `StreetDressing` in `level_3.tscn`, level-space positions) holds 27 SAM 3D props (gas cylinders, toolboxes, oil lanterns, wheelbarrows, pallet stacks, jerry cans) in clusters of 2-4 against the street walls and arena rims: entry-yard stash and barrow, plaza swap, breach cart, and four camps in the Overpass Plaza corners. Test `test_l3_dressing.gd` raycasts each onto the floor, checks fight-lane and light clearance, and caps the added draw items. Re-place a prop by editing its transform; keep it >= 2 m off the chute-to-centre lanes.

### Bazaar dressing (#990)

`l3_bazaar_dressing.tscn` (instanced as `Props/BazaarDressing` in the Bazaar, which carries the street slab's 2.6 degree tilt so props sit at local y 0) holds 13 SAM 3D props in five camps: west and east top corners, an east-wall barrow, and both bottom corners against the end wall. Gotchas: the three diagonal bus hulls and the chute-to-centre lanes (roof chutes at z -20 cross the west wall around z -12) leave only those wall stretches free; the Bazaar is at 299 of the 300-caster budget, so every extra prop needs another one removed or shadow-free. Test `test_l3_a1_bazaar_dressing.gd`.

## Running the full run from Level 3 (#2237)

`tools/playtest/full_run.tscn` starts at the splash and plays every level. Two things that cost time when checking Level 3 alone:
- A checkout older than an import-settings change reports missing `sky_dawn` or `wreck_backdrop.glb` at the ending and the title. Run `godot --headless --path game --import` first.
- A script that extends `full_run.gd` and is itself the main scene must set `get_tree().current_scene = null` before changing scene, or it frees itself, never quits and keeps the capture slot.
