# Level 4 — Outpost 2 (military)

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

**Dressing (#604).** Everything visual lives under one `Dressing` node (Gantry, Walls, Cover, Bunker, Roofs, Lights, Annex, Floor): base08 kit pieces plus the few primitives the kit lacks, all through `res://art/env/level4/yard_prop.gd` (visual only, no collision). The greybox materials now use the kit's weathered trim shader. Switch the whole thing off with `$Dressing.visible = false`; the annex roof plating sits under `AnnexRoof` so it goes with the slab. Regenerate with `art-src/env/level4/dress_killing_yard.py` on a greybox copy. Breakdown: `kb/references/level4-killing-yard-art.md`.
