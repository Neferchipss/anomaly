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
