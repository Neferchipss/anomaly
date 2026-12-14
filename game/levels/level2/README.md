# Level 2: Outpost 1 Junkyard


Greybox walks from design proposal C (`design/decisions/D-003-level-structure/proposals/C.md`, Level 2). Each scene exposes `Start` / `End` `Marker3D`s (facing -Z) and `PathWaypoints`, like the Level 1 connectors. Exits are lit warm-white; no amber, cyan, red or acid green is used for wayfinding (the only green is the `GrapplePoint` highlight, which the prop owns). Both scenes are generated from simple CSG boxes; the art lane dresses them later.

## C2A: The Rigger's Gap (`l2_c2a_riggers_gap.tscn`, ~190 m, ~19 s walk + the swing)
- **Beat:** yard run past dead cables and a painted tally wall (`Story/WarningTally`) to a fallen rigger's perch (`PerchDeck`, +0.5 m, `GrapplePickup` `Area3D` with a warm light). Taking the pickup gives the grapple. Then the Takeoff lip, a 34 m trench, and a landing with a warm-lit exit frame. The wreck silhouette (`Geometry/Backdrop`) shows above the exit wall.
- **The gap:** `Hook1` is 16 m past the lip, `Hook2` is 18 m past `Hook1`; both hang on dead pylons. `Hook3` (#1322) sits on a third pylon against the east wall at `(13.5, 16.5, -139)`, 18.8 m from `Hook1` and 18.3 m from `Hook2`, so a missed grab still has a second line forward. A missed swing drops 11 m onto the trench floor; `MissRamp` (18 degrees, 10 m wide) walks back up to the landing.
- **Grapple unlock:** the gap uses `ToolPickup` (`GrapplePickup`, `tool = &"grapple"`, contract `tool-unlocks`); `_ready` calls `start_with([])` on the player's `ToolUnlocks`, so the grapple stays locked until the pickup is touched.

## C2B: The Cable Catwalk (`l2_c2b_cable_catwalk.tscn`, ~220 m, ~21 s)
- **Beat:** a long yard run to a dead crane arm (`Geometry/Crane/DeadCraneArm`, visual only), two hooks up the arm (`Hook1` 17 m from the base, `Hook2` ~20 m further at the tip), with `Hook3` (#1322) on a post at `(11, 4, -129)`, 19 m from `Hook1` and 18.6 m from `Hook2` so one missed grab still has a second line, then a catwalk 15 m up between humming conduits. There is no walkable route up; the grapple is the way.
- **Hooks for later tasks:** `SkillTerminal` (`Node3D`, D-005 hook) and `SmashableAltar` (`Node3D`, D-006 hook) sit on the deck.
- **Overlook:** the catwalk ends at a window (8 m wide, closed by an invisible `WindowGuard` collider so the player can look but not walk out). It frames `A2Frame` (`Marker3D`, where Arena A2 will sit) with a derrick silhouette and a floor 13 m below. The exit is a warm-lit door on the east side landing; `End` is on that landing.

## Test
`game/tests/test_level2_walks.gd`: both scenes load; walk length is 12-30 s at run speed; a capsule walking 8 directions from `Start` and every waypoint never leaves the level; every `GrapplePoint` has walkable ground within 25 m with clear line of sight; no reserved colours on lights or materials; C2A hook spacing, the miss ramp and the grapple flag; C2B terminal/altar/`A2Frame` exist and the catwalk is not reachable on foot.

Proof: `game/tools/shots/task-376.json` (renders `proof/l2_walks_proof.tscn`, both scenes side by side).


## A1 — The Crusher Pit (`l2_a1_crusher_pit.tscn`, task #373)

Greybox, 34 x 30 m, 3 tiers: pit floor `0 m`, container-roof balconies `+2.6 m` (NW1 / NE1 / SW1 / SE1), stacked top balconies `+5.2 m` (NW2, SE2). Arena id `l2_a1_crusher_pit`. The scene is baked (#1780, `game/tools/bake_csg.gd`): no CSG nodes, a few merged meshes and one `BakedCollision` body of boxes named after the CSG shape each came from. The CSG source is `blockout/l2_a1_crusher_pit_blockout.tscn`: edit that, re-bake, and never instance it in the game. Bake with `--keep=Geometry/Cover/LowCover_N` (and `_S`, `_W`, `_E`; the Ledger layer swaps these four for cover crates) and `--scope=Geometry/Walls/AlcoveWallBack --scope=Geometry/WreckLandmark` (Level 1 strips both) `--scope=Geometry/Containers` (the cover rules test tells containers from cover by that path). Test `test_l2_a1_crusher_pit_baked.gd`. Gotcha: `test_perf_budget.gd` counts CSG nodes but not their draw items or casters (`get_meshes()` is a flat `[Transform3D, Mesh]` array, not a list of pairs), so a bake can look like it raised `draw_items`.

```
            N  (exit BlastShutter, x=0)
   +----------[ ]----------+
   |NW2/NW1 ..... NE1      |   NW1/NE1/SW1/SE1: +2.6 m roofs, 11 x 6 m
   | chute-pouncer   chute |   NW2 and SE2 sit on top (+5.2 m)
   |  \ramp      ramp/     |
 W | C-W block  C-E block  | E   crusher blocks 2.2 m, low covers 1.1 m
   |  /ramp      ramp\     |   claw chutes: W/E walls (z = -2.2, +2.2)
   | SW1 ...... SE2/SE1    |   pouncer chutes: NE1 roof (east wall) and SW1 roof (west wall)
   +----------[ ]----------+
            S  (entry alcove +3.5 m, one-way drop, EntranceDoor)
```

**Flow.** The player walks off the `+3.5 m` entry lip (drop > 1.6 m jump height, `EntranceDoor` slams shut behind) into the pit centre. Stepping into `TriggerVolume` locks the arena and starts Wave 1. Clearing Wave 3 lifts the north `BlastShutter` (exit stub).

**Waves** (`l2_a1_wave_1..3.tres`, 20 % advance; all from `SpawnChute` props):
| Wave | Enemies | Pressure from |
|---|---|---|
| 1 | 4 `JackalClaw` | W and E wall chutes at floor level: a pincer on the pit floor, teaching the circuit |
| 2 | 2 `JackalPouncer` + 3 `JackalClaw` | Pouncers crouch on opposite roofs (NE1 east, SW1 west) and leap across the pit (cyan tell, 0.7 s whistle); Claws from the wall chutes pin the player so the leap has to be parried or dodged |
| 3 | 2 `JackalPouncer` + 4 `JackalClaw` | Same pressure, heavier; the grapple ring is the way to reach and shoot the roof Pouncers |

**Routes.** 4 `GrapplePoint`s sit on the balcony roofs (`(±10.7, 2.6, ±9.5)`), 19–21.4 m apart around the ring, so the player chains hook to hook along the perimeter. Four ramps (`x = ±7..9.5`) climb from the floor to the `+2.6 m` roofs; two roof ramps climb to the `+5.2 m` tops. Two crusher blocks make a figure-8 loop in the pit (crossing at the centre). Every pocket has two exits (pit lanes, ramps, grapple, drop-down). Cover is only 1.1 m (low covers) or 2.2 m (crusher blocks), freestanding and open-backed.

**Pickups.** Health on the outer rim (pit floor `x = ±16.3`) and on both `+5.2 m` tops; rifle ammo on the NE1 and SW1 roofs.

**Containment.** Perimeter walls rise to `16 m` (≥ 10 m above the `+5.2 m` top tier) on every side, including above the entry alcove and exit stub.

**Notes / limits.** No navmesh is baked (the Level 1 arenas don't use one either; Claws and Pouncers steer directly). Chutes face inward from the wall, so a chute is visible only to anyone looking at that wall; the entry sightline is a narrow slot through the south wall.

### Levels lane standard
- **Teaches:** the Grapple chain and parrying a Pouncer leap (spot the crouch tell, parry or step out of the commit), while Claws keep the player moving.
- **World story:** a scrap compactor bed where scavengers stacked containers into balconies; the crusher blocks are the dead press heads, the wreck silhouette hangs over the north wall.
- **Points to the wreck:** the dark maroon wreck silhouette rises behind the north exit; the exit shutter and the sky above the north wall draw the eye there.
- **Routes:** floor figure-8 around the crusher blocks, four ramps to the roofs, hook chain around the ring, drop-down from any roof; two exits from every pocket.
- **Navigation:** hazard-stripe floor paint leads toward the north shutter, the entry is the only way in, grapple rings read against the container roofs.

## A2 — The Hanging Derrick (`l2_a2_hanging_derrick.tscn`, task #384)

Open-sky salvage yard, 40 x 36 m footprint (38 x 34 m playable), ~12 m vertical range: floor `0 m`, berm tops `+2.4 m`, jib landing deck `+6 m`, jib hooks `+10.6 m`. A 10 m derrick (mast at the centre, 3 angled jib arms) overlooks the yard. Script-free CSG; arena id `l2_a2_hanging_derrick`. One small script, `arena_hook_unlock.gd`, flips the exit hook on at `Events.arena_cleared`.

```
              N  (exit BlastShutter, x=0; exit hook on the high gate)
   +-------------[ ]-------------+
   | Berm_NW   Jib1 . Jib2  Berm_NE |   berms 6.5 x 7 m, 2.4 m tall, ramps on two sides
   |   (landing deck +6 m)      |   chutes on W/E walls (floor) and on the berm faces
   |  stack_W  [DERRICK] stack_E |   stacks / base 2.2 m, low covers 1.1 m
   | Berm_SW      Jib3    Berm_SE |
   +-------------[ ]-------------+
              S  (entry alcove +3.5 m, one-way drop, EntranceDoor)
```

**Flow.** Drop off the `+3.5 m` entry lip (above the jump height, `EntranceDoor` closes behind) into the yard; `TriggerVolume` locks the arena and starts Wave 1. Clearing Wave 3 lifts the north `BlastShutter` and enables the exit hook on the high gate.

**Waves** (`l2_a2_wave_1..3.tres`, spawns from out-of-view `SpawnChute`s only):
| Wave | Enemies | Pressure from |
|---|---|---|
| 1 | 5 `JackalClaw` | W/E wall chutes and the north-west chute: a pincer on the yard floor |
| 2 | 2 `JackalPouncer` + 4 `JackalClaw` + 1 `ScrapKite` | Pouncers crouch on the NE and SW berm tops and leap across the yard; Claws pin the player on the floor; the **Kite debuts** here, circling from `KiteOrbit1` (#751) |
| 3 | 3 `JackalPouncer` + 4 `JackalClaw` + 2 `ScrapKite` | Third Pouncer on the NW berm; Kites from `KiteOrbit1` and `KiteOrbit2`; the jib hooks are the way off the floor |

**Routes.** 6 `GrapplePoint`s: three on the jib tips (`(-9.5, 10.6, -5.5)`, `(9.5, 10.6, -5.5)`, `(0, 10.6, 11)`, 19 m apart), two on berms, and the exit hook on the high gate (`enabled = false` until the arena is cleared). Eight ramps climb the berms; the jib landing deck is reached by grapple. Floor loop is a figure-8 around the derrick base and the two scrap stacks. Every pocket has at least two exits; no dead ends. Cover is only 1.1 m (low covers) or 2.2 m (stacks, derrick base), freestanding and open-backed.

**Kites (#751).** `KiteOrbit1` `(-8.5, 9, 8)` and `KiteOrbit2` `(8.5, 9, 0)` are 9 m up over open ground the jibs overlook. Wave 2 spawns 1 Kite at `KiteOrbit1`, Wave 3 spawns 2 (`KiteOrbit1`, `KiteOrbit2`): the Kite debuts here, as DESIGN says. The wave files name them `../KiteOrbit1` because the Arena resolves marker paths relative to itself.

**Pickups.** Health on the outer rim (SW and NE corners) and on the jib landing deck; rifle ammo on the NW and SE berms.

**Containment.** Walls rise to `16.5 m`, at least 10 m above the highest walkable tier (the `+6 m` landing deck), on every side including over the entry alcove and exit stub.

### Levels lane standard
- **Teaches:** swinging between hooks to cross the yard and reach high ground, while Pouncers leap from berm tops.
- **World story:** a salvage yard under a rusted derrick crane whose jibs once lifted wrecks off the berms.
- **Points to the wreck:** the dark maroon wreck silhouette rises behind the north exit; the exit gate hook lights up when the fight ends.
- **Routes:** floor figure-8, berm ramps, jib hook ring, drop-down from any height; two exits from every pocket.
- **Navigation:** hazard-stripe floor paint leads north; hooks read against the sky.

## The Ledger layer (#662, `l2_ledger.tscn`)

Instanced as `Ledger` in `level_2.tscn`; `L2LedgerLayer` (`l2_ledger_layer.gd`) swaps the arenas' low cover slabs for cover crates. Global (Level 2) coordinates. Test `game/tests/test_level2_ledger.gd`; proof `proof/ledger_proof.tscn` + `tools/shots/task-662.json`. The Contraband reuses `levels/level3/l3_contraband.gd` with `level_id = &"level_2"`, `contraband_id = &"l2_contraband"`.

| # | Prop (`prop_id`) | Where | Why there |
|---|---|---|---|
| 1 | crate `l2_m01` | Rigger's Gap yard, east of the first run | First smash, no pressure: teaches "bone-marked things break" |
| 2 | junk `l2_m02` | Gap, scrap bend west | The yard's litter, pulls the eye toward the perch before the pickup |
| 3 | drum `l2_m03` | Gap, Takeoff lip | Last thing before the swing: a drum to shoot, then jump |
| 4 | crate `l2_m04` | Gap landing, west | Reward for crossing |
| 5 | jar `l2_m05` | Crusher Pit, NW1 roof | One of two in arenas: the roof route's prize |
| 6 | crate `l2_m06` | Cable Catwalk yard, east | Welcomes the walker into the second connector |
| 7 | drum `l2_m07` | Catwalk yard, west of the crane base | Marks the crane the next climb needs |
| 8 | jar `l2_m08` | Catwalk deck | Only reachable by the grapple climb |
| 9 | crate `l2_m09` | Catwalk exit landing | Last smash before the Derrick |
| 10 | crate `l2_m10` | Hanging Derrick, NE berm top | Second of the two in arenas |
| 11, 12 | crate, drum | Inside `l2_open` | Pay for finding it |

**Remnants (catalog `level_2`):** `l2_tin_cup` on the Crusher Pit NE1 roof, `l2_spectacles` on the Rigger's Gap trench floor (a missed swing finds it; the miss ramp walks back up), `l2_key_ring` at the Catwalk overlook window (at the end of the deck, beside the route), `l2_spoon` on the Derrick SW berm, `l2_dog_tag` inside `l2_tool`.

**Open Secret `l2_open`:** an iron pocket on the east wall of the Rigger's Gap yard, opposite the perch, ground level. The padlock on its door opens only on the amber weakpoint (a body hit does nothing). Holds two marked props. Never on the critical path.

**Tool Secret `l2_tool`:** a shut pocket cantilevered off the east edge of the Cable Catwalk deck, in the gap between the two east rails. A dead hook hangs over the deck centre; shooting the grapple at it opens the door (the hook is inert until the grapple is owned, and the grapple is handed over at the Rigger's Gap perch, so the first walk shows a shut door and a dark hook). Holds `l2_contraband` and `l2_dog_tag`. The deck has rails and the pocket is a dead end, so a missed hook costs nothing; a fall from the deck is the player's fall death.

**Cover:** the Crusher Pit's N/S/W/E low covers and the Derrick's N/S/NW/NE low covers become rows of 1.1 m `cover_crate` Breakables (`arena_id` set, unmarked, ammo only). The CSG slabs stay in the arena scenes (their tests are unchanged) but stop colliding and hide; the slabs' glb dressing is freed. Level 2 sits right at its perf allowlist (`test_perf_budget`), so each cover crate gets one plain kit crate (no ink pass, no hidden broken twin; the debris burst covers the break) and every Ledger prop, Remnant, Secret and sign casts no shadow.

**Signs:** `sign_01` at the Gap start, `sign_02` at the Gap landing, `sign_03` and a dinner-table tableau in the Catwalk yard. All in connectors, none in a combat sight line; text is the kit's placeholders.

**Toys (#1125, unmarked, no reward; `Toys` node, `level1/toy_prop.gd`):** `YardSign` (`sign_04`, E rim at z -70), `PitShell` (dormant jackal shell, W rim at z -100) and `CatwalkSign` (`sign_05`, Catwalk yard at z -296.8). Each falls flat when shot and creaks back up in under 3 s; all at least 20 m from every `SpawnChute`, no shadows. Test `test_level_toys.gd`.

### Levels lane standard (Ledger)
- **Teaches:** smash-the-marked-thing in the safe first yard, then the shot-and-jump rhythm at the lip; the dead hook teaches that the grapple is also a key.
- **World story:** the Remnants are belongings of people who worked this yard (a tin cup, spectacles, a key ring, a spoon, a dog tag); the tool pocket is a rigger's locked locker over the catwalk.
- **Points to the wreck:** the Catwalk window props and the Derrick berms sit on the sight lines toward the wreck.
- **Routes:** every item is a detour of under 5 s from the route, nothing is on the critical path.
- **Navigation:** the dead hook glows only once the grapple is owned; the padlock sits in the open on the yard wall.

Gotcha: in a `.tscn` `Transform3D(a, b, c, d, e, f, g, h, i, ox, oy, oz)` the nine numbers are the basis **rows**. A `SecretPocket` whose alcove should run toward world `+X` (door facing `-X`) needs `Transform3D(0, 0, -1, 0, 1, 0, 1, 0, 0, ...)`; the transposed matrix turns the alcove the wrong way. A proof shot from where the player stands caught it.
## Exit lamps (#829)
Both arenas have a `BreadcrumbLamps` node (`level1/breadcrumb_lamps.gd`, reused) in the exit stub: 4 warm-white `#fff4e0` `OmniLight3D` lamps (`Lamp01..04`, alternating x = ±1.4, y 0.9) leading out past the shutter, plus one downward `ExitGlow` `SpotLight3D`; no shadows; `arena_ids` = that arena's id. They stay dim until `Events.arena_cleared` for the arena, then fade up as the shutter opens. 5 lights per arena. Test `test_l2_exit_lamps.gd`.

## Junkyard dressing (`l2_junk_dressing.tscn`, task #901)

SAM 3D props from `art/props/sam3d/` (tyre_stack, scrap_pile, pallet_stack, cable_spool, jerry_can, wheelbarrow) in 9 clusters of 2-5 (33 placements), instanced once into `level_2.tscn` as `JunkDressing` (world coordinates, groups `RiggersGap`, `Catwalk`, `A1`, `A2`). Connector clusters sit against the container walls at 8.5-10.5 m from the walking line; arena clusters sit in pit/yard corners outside the chute-to-chute fight lanes and the 9 m arena core. Instance reuse only (each prop = 2 draw items: surface + ink pass). The kit container stacks have no collider, so the test checks their boxes too. Test `test_l2_dressing.gd`; proof `proof/l2_dressing_proof.tscn` + `game/tools/shots/task-901.json`.

## Side task: the loop-back hook (#1515)
After the Plaza fight, a warm-white release pad in the exit corridor (`Loopback/ReleasePad`, `level_2.tscn`) opens a way back: walk into the Plaza and grapple from the floor west of the NE satchel ledge (`LoopbackPoint`). The pull carries you east along the ledge to a shuttered alcove with a large health pack. Until the pad is touched the hook is dark, two chevron posts stand beside it and the shutter is closed. The level strips the Plaza's own `Grapple_NE_Ledge` (it lit on arena clear). Test `test_level_2_loopback.gd`; proof `proof/loopback_proof.tscn` + `tools/shots/task-1515.json`.

Gotcha: a pull keeps its momentum past the hook (about 6 m here), so approach a ledge hook along the ledge's long side, not across it.

## Reveal walk (#2155)
`tools/shots/walk_l2.gd` walks the assembled level with the real player and HUD: `task-2155.json` picks the tag (`walk_tag`) and, with `walk_only`, a few stops. `l2_reveal.gd` holds the picture-only fixes (lamp posts, blank stand-in signs, the placeholder story beat held on the HUD until a line is written).

Gotcha: a rig that moves the player must free `HUD/PauseMenu` and the `enemy_intro` group first. A lost window focus or the first sight of an enemy pauses the tree and hides the HUD, so the capture freezes or loses the HUD.

## Crusher blocks (#2117)
The two `Dressing/CrusherBlocks/PressHead_*` pieces wear a hand-painted sheet (worn blue-grey steel, stencil 07/12, ochre chevrons, rust, scraped edges) instead of the glb's flat iron. `art/env/level2/textures/make_press_paint.py` writes both the sheet and `press_head.gdshader`; `crusher_pit_prop.gd` overrides the surfaces (same meshes, same draw items).

Gotcha: `press_head.gdshader` is `crusher_surface.gdshader` with the albedo swapped, so after changing the shared shader, run the script again. It projects in object space, so it must not be applied through `CrusherPitBatch`.
