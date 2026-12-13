# Level 4: Outpost 2, the military cordon

## The Ledger map (`l4_ledger_layer.tscn`, task #664)

The fun layer (D-006 proposal C) is one scene, `L4Ledger`, instanced by `level_4.tscn`; positions are in Level 4 space (route runs -Z: street yard `y 0`, trench rim `y 3.84` with the trench floor at `1.28`, Rampart `z -239..-265`, Armory hall `y 3.84` z -277..-325, gallery deck `y 11.52` z -410..-474, Killing Yard floor `y 0.34`). `level_id = level_4`. Test: `game/tests/test_level4_ledger.gd`.

| Where | Marked props (12) | Remnants (5) | Secrets / other |
|---|---|---|---|
| **C4A Perimeter Trench** | `l4_m01` crate (street yard W), `l4_m02` drum (rim E), `l4_m03` lamp (trench floor), `l4_m04` junk (rim E, before the gate) | `l4_tin_cup` (street yard E), `l4_spectacles` (rim W, before the gate) | signs `sign_04` (street yard), `sign_05` (rim, gate chalk) |
| **Open Secret `l4_open`** (rim E, z -75) | `l4_m11` crate, `l4_m12` drum inside | | padlock on the door; the amber keyhole is the weakpoint, shooting it opens the door and the padlock drops off |
| **A1 Checkpoint Rampart** | `l4_m05` drum (south court): 1 of the allowed 3 | | the four sandbag slabs (`Sandbags_SW/SE/NW/NE`) become 12 cover-crate Breakables (2 hits, ammo only, per-arena drop cap) |
| **C4B Armory Gallery** hall + deck | `l4_m06` crate, `l4_m07` lamp (hall), `l4_m08` junk, `l4_m09` crate (deck) | `l4_key_ring` (hall W), `l4_spoon` (deck E) | sign `sign_06` (hall), tableau `tableau_sign_barricade` (hall W) |
| **A2 Killing Yard** | `l4_m10` jar (floor, SW of the yard): 2 inside arenas in all | | the six barrier slabs (`Barrier1..6`) become 12 cover-crate Breakables; the annex crates are untouched |
| **Tool Secret `l4_tool`** (hall E wall, z -300) | | `l4_dog_tag` | `tool = any`: a dead hook out front (grapple it) and a sealed vent plate in the door (blast it); holds Contraband `l4_contraband` |

Counts: 12 marked props (10 on routes + 2 in the Open pocket), 2 inside arenas; 5 Remnants (2 in the Trench, 2 in the Gallery, 1 in the Tool pocket; none in an arena); 2 Secrets. Both pockets are self-built boxes off the route's centre line. `l4_ledger_layer.gd` does the cover swap (each slab keeps its transform; the CSG slab stops colliding and hides, its kit-dressing twin is freed, so the arena tests still measure the slab). `l4_contraband.gd` is the Contraband pickup (stand-in art). Proof-only overlays are in `proof/task_664_*`.

Two greybox walks from D-003 Proposal C. Both build on the base08 kit grid (1.28 m): heights are 1.28 m steps (rim and landing `3.84 m`, gallery deck `7.68 m`), cells and gaps are multiples of it, so art can swap kit pieces in later. Both walks face `-Z`, expose `Start` / `End` `Marker3D`s and `PathWaypoints/W01..` for joining, and have an `ExitWarm` warm-white light at the exit.

## The level (`level_4.tscn`, task #602)

Perimeter Trench `(0,0,0)` → Checkpoint Rampart `(0,3.84,-252.2)` → Armory Gallery `(0,3.84,-277)` → Killing Yard `(-63.1,0.34,-455)`, yawed 90° so it is entered walking west → `ExitRun` past the yard's north door, where `LevelExit` needs both arenas cleared. Pieces are instanced whole; `Level4.STRIP` removes stand-alone parts and the patch nodes in the scene close the joints, so a node renamed in a piece needs the matching `STRIP` line.

- **Heights.** The yard's entry floor (`+3.5`) meets the gallery chute's foot, so the yard sits at `y 0.34`.
- **Overlook.** The yard's south wall is replaced by a `7 m` wall with bars and an invisible barrier to `18 m`, so the gallery still previews the arena. Invisible barriers over the gallery fence and chute walls stop a satchel jump into the gap between them.
- **Wreck.** One `WreckBackdrop` (`0.75` of the sky) keeps its distance and bearing from the camera. The walks' box silhouettes and the arenas' own wrecks are stripped.
- **Music.** Uses the `arena_l3` track set until Level 4 has its own.

Test `game/tests/test_level_4.gd`; proof `level_4_proof.tscn` + `game/tools/shots/task-602.json`.

## C4A: The Perimeter Trench (`l4_c4a_perimeter_trench.tscn`)

~228 m, 21.7 s at run speed (10.5 m/s). Street yard, a full-width ramp up to the `+3.84 m` rim, a field of concrete dragon's teeth (five staggered rows, each gapped on the walking line), a ramp down into a `1.28 m`-deep trench with sandbag chicanes between two banks of gun emplacements, a ramp back up, and the gate frame of Outpost 2 over A1's entry.

- **Wreck.** `Geometry/Backdrop/WreckSilhouette` is a fog-exempt maroon silhouette behind the north wall (`WreckFrame` marks it), filling most of the sky from the trench. `WreckShadowCaster` is a shadow-only slab (no visible mesh, no collision) that, with the low north-west sun, throws a hard diagonal shadow across the rim and trench.
- **Emplacements.** Eight `Bunker_n` boxes with `GunBarrel_n` cylinders and sandbags, every barrel pointed `-Z` at the wreck; spent brass on the ground in front.
- **A1 placeholder.** `A1Placeholder` is a gunmetal floor and label one drop (`3.84 m`, over the `3.5 m` arena-template minimum) below the gate lip; `A1Frame` is the marker for the arena task.
- **Story.** `StoryBeat_FailedLastStand` (a roadblock wreck and a marker post with the label `[STORY BEAT: the military's failed last stand]`). NEFER writes the story.
- **Wayfinding.** Warm-white `ExitFrame` and `ExitWarm` at the gate, black-and-bone chevron strips (`spatial_prop_hazard_chevron.gdshader`) on each stretch of the walking line and as wall bands in the trench. Floodlights are warm white. No amber, cyan, red or acid green.

## C4B: The Armory Gallery (`l4_c4b_armory_gallery.tscn`)

~214 m, 20.4 s. Armory hall (racks, ammo pallets), a long ramp to a `+3.84 m` landing, a second ramp to the `+7.68 m` gallery deck along the east side of the yard, then a one-way blast chute into the yard.

- **Yard placeholder.** A 58 x 48 m box west of the deck (x -64..-16, z -132..-190) with `A2Frame` and a label. Inside it, a visual preview of the yard's grapple routes: a `7 m` gantry bridge on four legs, two `6.5 m` bunker roofs, tank traps, the east munitions bunker, and `GrapplePoints/GantryHook_1..6` (`GrapplePoint` instances, `enabled = false` so they cannot be used to skip the chute; spacing 18.2 to 24.2 m, hooks at 9 to 9.5 m).
- **Gallery.** A 1.28 m parapet, a top rail and 0.9 m-spaced bars along the west edge: a capsule cannot pass them, but the eye sees over the parapet. Two sections are blasted (bars bent back, rail kept so nobody hops it), with rubble and a fallen girder.
- **Stubs.** `SkillTerminalStub` (D-005, with `InteractSpot`), `AmmoCrateStub_1..3` (D-006 smashables, plain boxes for now), `StoryPlaceholder_CommandBunkerStatusBoard` on the east wall, and a second `StoryBeat_FailedLastStandGallery` marker.
- **Chute.** A `2.9 m` step down from the deck at the hatch (a jump reaches 1.6 m, so it is one-way), then an `18.8 degree` slope between black-and-bone chevron walls. `End` is on the yard floor at the chute's foot. A warm-white hatch frame marks it.

## Levels lane standard
- **Teaches / tests:** C4A: walking a defended line past dead guns, reading a gap in each tooth row. C4B: the yard before you enter it. The gantry hooks, the bunker roofs and the cover are visible from above, so the player plans the fight.
- **Says about the world:** every gun in the cordon points at the wreck, not at us; the defenders dug in and lost. The status board and last-stand marker are the places for the story.
- **Points to the wreck:** the wreck silhouette dominates the north sky and its shadow lies across the trench; the gate frames it.
- **Routes:** C4A one line with gaps and chicanes; C4B hall, two ramps, deck, chute. No dead ends.
- **Navigation reads:** floor chevrons, warm-white exit frames and lights, light-and-shadow. No reserved gameplay colours.

Tests: `game/tests/test_level4_walks.gd` (load, containment from every waypoint in 8 directions, floor under waypoints, 18-27 s by waypoint length and by a measured capsule run, warm-white exit, no reserved colours, the stubs, the 6 gantry hooks, one-way chute, fence).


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

**Grapple hooks (6, `GrapplePoints/`).** `Grapple_GantryWest/East` (20 m apart, one is visible from the entry), `Grapple_WestBunker`, `Grapple_NorthBunker`, `Grapple_SWTerrace`, `Grapple_SETerrace`. The `BunkerGap` and `TerraceGap` hooks (#730) were removed in #1207: a wide arena has 5-6 hooks and every hook's nearest neighbour is 18-24 m away (`test_arena_hook_rules.gd`); every hook keeps a sight line from walkable ground within 25 m.

**Cover.** 7 open-backed `2.2 m` tank traps (`Geometry/TankTraps`), 6 `1.1 m` barriers + 2 `1.1 m` crates (`Geometry/Cover`), the `2.2 m` annex centre block (the flank loop circles it).

**The Wave 3 shift.** On `Events.wave_started(arena, 3)` the controller calls `open_bunker()`: the `AnnexRoof` slab stops being visible/solid and `BunkerNorthShutter` + `BunkerSouthShutter` (`BlastShutter`s scaled `3 × 1.5`, `7.2 × 4.2 m` clear, `listen_to_arena_events = false`) lift. The yard grows from `x = 29` to `x = 44`; the two openings + the centre block make a flank loop; `HealthLarge_AnnexCache`, two `Satchel_AnnexCache*` and `AmmoVolley_AnnexCache` sit inside (unreachable while shut). `Arena.arena_reset` re-locks everything (`_on_arena_reset`).

**Waves** (chutes are out of the entry's sight line; one enemy per marker per wave):
| Wave | Enemies | Notes |
|---|---|---|
| 1 | 8 Claws | wall chutes + SW/SE-front chutes |
| 2 | 4 Claws, 3 Pouncers (2 from the bunker roofs), 2 Kites | no Brute/Herald yet |
| 3 | Brute + Herald (from `brute_bunker_north` / `herald_bunker_south` inside the annex), 1 Kite (`chute_n1`), 1 Pouncer (`pouncer_west_roof`) (#751: only 2 escorts, the Brute and Herald are the new threats) | the bunker opens as this wave starts; the only wave with Brute + Herald |
| 4 | 7 Claws, 3 Pouncers, 2 Kites | no Brute/Herald, so at most 1 of each is alive at any time (Wave 4 starts at `<= 20 %` left, which may still include Wave 3's pair) |

`l4_a2_proof.tscn` + `l4_a2_proof.gd` are the proof / frame-budget driver for `game/tools/shots/task-450.json` (not shipped). Test: `game/tests/test_l4_a2_killing_yard.gd`.

## Baked pieces (#792)

All four pieces are baked. The Checkpoint Rampart (#1792) keeps one group per `Geometry/` folder (so a shape's path still says whether it is wall, bunker or cover), plus its own scope for the two walls the levels strip and `--keep=` for the four sandbag slabs:

```
--scope=Geometry/Floors --scope=Geometry/Walls --scope=Geometry/Walls/AlcoveBack --scope=Geometry/Walls/ExitStubBack
--scope=Geometry/Bunkers --scope=Geometry/SatchelLedges --scope=Geometry/WatchBridge --scope=Geometry/Cover
--keep=Geometry/Cover/Sandbags_SW --keep=Geometry/Cover/Sandbags_SE --keep=Geometry/Cover/Sandbags_NW --keep=Geometry/Cover/Sandbags_NE
```

`l4_c4a_perimeter_trench`, `l4_c4b_armory_gallery`, `l4_a2_killing_yard` and `l4_a1_checkpoint_rampart` are baked by `game/tools/bake_csg.gd`: no CSG nodes, a few merged meshes (`BakedMeshes`) and one `StaticBody3D` (`BakedCollision`) of `BoxShape3D` / convex shapes named after the CSG node they came from. Boxes with the hazard chevron material are not merged: each keeps its own `BoxMesh`, because `spatial_prop_hazard_chevron.gdshader` draws from the box's local coordinates (merged, the chevrons become long stripes; re-do this after a re-bake, `test_level45_baked.gd` fails otherwise). The CSG sources are `blockout/<piece>_blockout.tscn`: edit those, re-bake (command in the tool's header), never instance them in the game. The trench gun barrels (`Geometry/Emplacements/GunBarrel_0..7`) stay their own meshes under their old names: re-bake the trench with `--keep=` for each. The Killing Yard's `Geometry/Cover/Barrier1..6` are kept the same way (`--keep=` each), because the Ledger layer hides them and disables their `BakedCollision` shapes to put cover crates there. Nodes `Level4.STRIP` removes (and the Killing Yard's `AnnexRoof`, which the controller toggles) stay their own groups (`--scope=`). To read the size of a baked box, use the `CollisionShape3D` of the same name (`test_l4_a2_killing_yard.gd`). A new CSG box in a blockout needs a re-bake; a bake re-saves instanced scenes, so check that props with `_init` defaults kept their overrides (`start_locked`, see `test_level45_baked.gd`).

**Perf note (#1793):** the Yard's rail segments, deck plates, wall panels and gantry legs are marked `lite = true`; `l4_a2_killing_yard.gd` swaps in the `kit_lite/` mesh (arena + biggest wave 375k → 296k triangles). Rebuild with `make_kit_lite.py`. Never collapse a walked-on deck: it smears the panel lines, drop parts instead.

**Perf note (#664):** the Ledger layer adds ~24k triangles, which put the level at 421603, over the 400000 budget. The `AnnexRoof` deck plates (~5800 triangles each) are now 8 wider ones (2 x 4) instead of 12 (3 x 4), covering the same area.

**Exit lamps (#831).** Both arenas carry a `BreadcrumbLamps` node (the Level 1 script, reused) in the exit stub: `Lamp01..04` (`OmniLight3D`, zig-zag 1.4 m either side down the stub) + `ExitGlow` (`SpotLight3D` under the stub ceiling), warm white `#fff4e0`, no shadows, 5 lights per arena. `arena_ids` is that arena's id, so the lamps sit dim until `Events.arena_cleared`, then ease up as the shutter opens. Test: `game/tests/test_l4_exit_lamps.gd`.
