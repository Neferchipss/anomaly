# Level 4 — Outpost 2: Military

## A1 — The Checkpoint Rampart (`l4_a1_checkpoint_rampart.tscn`, task #449)

Greybox, 32 x 26 m, 2 tiers (`0 m` yard, `+6.0 m` bunker roofs and watch-bridge), 2 waves. Arena id `l4_a1_checkpoint_rampart`; controller `l4_a1_checkpoint_rampart.gd` only plays the chute tells.

```
                 N  (ExitDoor BlastShutter @ x=0, warm light)
     |  W lane  | north court (sandbags) |  E lane  |
     | +--------+                        +--------+ |
     | | W      |==== watch-bridge ======| E      | |   bridge/roofs +6.0 m, 1.1 m parapets
     | | bunker |   (Herald stands here) | bunker | |   hooks: bridge SW, roof W-N, roof E-N
     | +--------+      central lane      +--------+ |   Herald chute: east roof hutch
     |            south court (sandbags)            |
                 S  (entry alcove, EntranceDoor, PlayerSpawn)
```

**Flow.** The player enters through the south door, sees the bridge across the lane and the bridge hook (`Grapple_Bridge_SW`, visible from the entry). Wave 1: 4 Claws from outer-lane chutes. Wave 2: the Herald comes out of the east roof hutch onto the bridge and cables 3 Claws below; their body shots do 25 %. Grapple or satchel blast-jump (`Satchel_SouthRim` on the floor) onto the bridge and break the horn crown.

**Numbers.** Cover is 1.1 m (sandbags, parapets) or 2.2 m (tank traps) only. Walls reach 17.6 m with inward lips (>= 10 m above the 6.0 m tier). Hooks: 3, the bridge hook is 17.9 m from the NE roof hook, the two roof hooks 23.3 m apart. Chutes sit behind the bunkers/side walls, none visible from the entry.

**Waves** (`l4_a1_wave_1..2.tres`)
| Wave | Enemies | Chutes |
|---|---|---|
| 1 | 4 `JackalClaw` | `jackal_claw_w_north`, `_e_north`, `_w_mid`, `_e_mid` |
| 2 | `Herald` + 3 `JackalClaw` | Herald: `herald_bridge_east` (roof, y=6); Claws: `_ne_bunker`, `_e_mid`, `_e_north` (all within the Herald's 15 m cable range at spawn) |

**Tests / proof.** `game/tests/test_l4_a1_checkpoint_rampart.gd`; `l4_a1_proof.tscn` stages the Herald + 3 cabled Claws for `game/tools/shots/task-449.json`. The scene is generated from a script and then hand-editable; there is no navmesh (no other arena has one yet).

## A2 — The Killing Yard (`l4_a2_killing_yard.tscn`, task #450)

Greybox, **58 × 48 m** yard + a **15 m** east Munitions Bunker that the wreck blows open on Wave 3. Controller `l4_a2_killing_yard.gd` (`KillingYardController`), arena id `l4_a2_killing_yard`, 4 waves (`l4_a2_wave_1..4.tres`).

```
                         N   (ExitDoor BlastShutter @ x=-6; wreck backdrop beyond)
      +------------------------------------------------------+
      | W-bunker roof (+6.5)  traps    N-bunker roof (+6.0)  |
      |  GP_WestBunker      GP_GantryW   GP_GantryE  GP_NorthBunker   [roof slab]
 W    |        ====== rail-gantry deck (+7.0, 34 m) ======    |==[N shutter]=+--------------+
      |                                                      |   [pier]     |  east bunker |  E
      |   ramp->SW terrace (+3.25)        SE terrace (+3.25) |==[S shutter]=+  15 m annex  |
      +---------------------[ENTRY +3.5 m drop-in]-----------+--------------+
                         S   (PlayerSpawn on the +3.5 m overlook)
```

**Tiers.** `0 m` yard floor and annex; `+3.25 m` SW/SE terraces (ramped); `+6.0/6.5 m` bunker roofs (`Ledge_WestBunker`, `Ledge_NorthBunker`, satchel blast-jump shortcuts, sit under `Geometry/SatchelLedges`); `+7.0 m` armoured rail-gantry deck (grapple/satchel only). Walls are 18.5 m tall with inward lips (`>= 10 m` above the gantry).

**Grapple hooks (6, `GrapplePoints/`).** `Grapple_GantryWest/East` (20 m apart, one is visible from the entry), `Grapple_WestBunker`, `Grapple_NorthBunker`, `Grapple_SWTerrace`, `Grapple_SETerrace`; every hook has a neighbour 18–24 m away and a sight line from walkable ground within 25 m.

**Cover.** 7 open-backed `2.2 m` tank traps (`Geometry/TankTraps`), 6 `1.1 m` barriers + 2 `1.1 m` crates (`Geometry/Cover`), the `2.2 m` annex centre block (the flank loop circles it).

**The Wave 3 shift.** On `Events.wave_started(arena, 3)` the controller calls `open_bunker()`: the `AnnexRoof` slab stops being visible/solid and `BunkerNorthShutter` + `BunkerSouthShutter` (`BlastShutter`s scaled `3 × 1.5`, `7.2 × 4.2 m` clear, `listen_to_arena_events = false`) lift. The yard grows from `x = 29` to `x = 44`; the two openings + the centre block make a flank loop; `HealthLarge_AnnexCache`, two `Satchel_AnnexCache*` and `AmmoVolley_AnnexCache` sit inside (unreachable while shut). `Arena.arena_reset` re-locks everything (`_on_arena_reset`).

**Waves** (chutes are out of the entry's sight line; one enemy per marker per wave):
| Wave | Enemies | Notes |
|---|---|---|
| 1 | 8 Claws | wall chutes + SW/SE-front chutes |
| 2 | 4 Claws, 3 Pouncers (2 from the bunker roofs), 2 Kites | no Brute/Herald yet |
| 3 | Brute + Herald (from `brute_bunker_north` / `herald_bunker_south` inside the annex), 2 Kites, 2 Pouncers, 4 Claws | the bunker opens as this wave starts; the only wave with Brute + Herald |
| 4 | 7 Claws, 3 Pouncers, 2 Kites | no Brute/Herald, so at most 1 of each is alive at any time (Wave 4 starts at `<= 20 %` left, which may still include Wave 3's pair) |

`l4_a2_proof.tscn` + `l4_a2_proof.gd` are the proof / frame-budget driver for `game/tools/shots/task-450.json` (not shipped). Test: `game/tests/test_l4_a2_killing_yard.gd`.
