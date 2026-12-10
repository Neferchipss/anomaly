# Level 2: Outpost 1 Junkyard


Greybox walks from design proposal C (`design/decisions/D-003-level-structure/proposals/C.md`, Level 2). Each scene exposes `Start` / `End` `Marker3D`s (facing -Z) and `PathWaypoints`, like the Level 1 connectors. Exits are lit warm-white; no amber, cyan, red or acid green is used for wayfinding (the only green is the `GrapplePoint` highlight, which the prop owns). Both scenes are generated from simple CSG boxes; the art lane dresses them later.

## C2A: The Rigger's Gap (`l2_c2a_riggers_gap.tscn`, ~190 m, ~19 s walk + the swing)
- **Beat:** yard run past dead cables and a painted tally wall (`Story/WarningTally`) to a fallen rigger's perch (`PerchDeck`, +0.5 m, `GrapplePickup` `Area3D` with a warm light). Taking the pickup gives the grapple. Then the Takeoff lip, a 34 m trench, and a landing with a warm-lit exit frame. The wreck silhouette (`Geometry/Backdrop`) shows above the exit wall.
- **The gap:** `Hook1` is 16 m past the lip, `Hook2` is 18 m past `Hook1`; both hang on dead pylons. A missed swing drops 11 m onto the trench floor; `MissRamp` (18 degrees, 10 m wide) walks back up to the landing.
- **Grapple unlock:** the gap uses `ToolPickup` (`GrapplePickup`, `tool = &"grapple"`, contract `tool-unlocks`); `_ready` calls `start_with([])` on the player's `ToolUnlocks`, so the grapple stays locked until the pickup is touched.

## C2B: The Cable Catwalk (`l2_c2b_cable_catwalk.tscn`, ~220 m, ~21 s)
- **Beat:** a long yard run to a dead crane arm (`Geometry/Crane/DeadCraneArm`, visual only), two hooks up the arm (`Hook1` 17 m from the base, `Hook2` ~20 m further at the tip), then a catwalk 15 m up between humming conduits. There is no walkable route up; the grapple is the way.
- **Hooks for later tasks:** `SkillTerminal` (`Node3D`, D-005 hook) and `SmashableAltar` (`Node3D`, D-006 hook) sit on the deck.
- **Overlook:** the catwalk ends at a window (8 m wide, closed by an invisible `WindowGuard` collider so the player can look but not walk out). It frames `A2Frame` (`Marker3D`, where Arena A2 will sit) with a derrick silhouette and a floor 13 m below. The exit is a warm-lit door on the east side landing; `End` is on that landing.

## Test
`game/tests/test_level2_walks.gd`: both scenes load; walk length is 12-30 s at run speed; a capsule walking 8 directions from `Start` and every waypoint never leaves the level; every `GrapplePoint` has walkable ground within 25 m with clear line of sight; no reserved colours on lights or materials; C2A hook spacing, the miss ramp and the grapple flag; C2B terminal/altar/`A2Frame` exist and the catwalk is not reachable on foot.

Proof: `game/tools/shots/task-376.json` (renders `proof/l2_walks_proof.tscn`, both scenes side by side).


## A1 — The Crusher Pit (`l2_a1_crusher_pit.tscn`, task #373)

Greybox, 34 x 30 m, 3 tiers: pit floor `0 m`, container-roof balconies `+2.6 m` (NW1 / NE1 / SW1 / SE1), stacked top balconies `+5.2 m` (NW2, SE2). Layout is built by a script-free scene (CSG), arena id `l2_a1_crusher_pit`.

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
| 2 | 2 `JackalPouncer` + 4 `JackalClaw` | Pouncers crouch on the NE and SW berm tops and leap across the yard; Claws pin the player on the floor |
| 3 | 3 `JackalPouncer` + 4 `JackalClaw` | Third Pouncer on the NW berm; the jib hooks are the way off the floor |

**Routes.** 6 `GrapplePoint`s: three on the jib tips (`(-9.5, 10.6, -5.5)`, `(9.5, 10.6, -5.5)`, `(0, 10.6, 11)`, 19 m apart), two on berms, and the exit hook on the high gate (`enabled = false` until the arena is cleared). Eight ramps climb the berms; the jib landing deck is reached by grapple. Floor loop is a figure-8 around the derrick base and the two scrap stacks. Every pocket has at least two exits; no dead ends. Cover is only 1.1 m (low covers) or 2.2 m (stacks, derrick base), freestanding and open-backed.

**Kites (later task).** `KiteOrbit1` `(-8.5, 9, 8)` and `KiteOrbit2` `(8.5, 9, 0)` are 9 m up over open ground the jibs overlook; the waves carry no Kites yet.

**Pickups.** Health on the outer rim (SW and NE corners) and on the jib landing deck; rifle ammo on the NW and SE berms.

**Containment.** Walls rise to `16.5 m`, at least 10 m above the highest walkable tier (the `+6 m` landing deck), on every side including over the entry alcove and exit stub.

### Levels lane standard
- **Teaches:** swinging between hooks to cross the yard and reach high ground, while Pouncers leap from berm tops.
- **World story:** a salvage yard under a rusted derrick crane whose jibs once lifted wrecks off the berms.
- **Points to the wreck:** the dark maroon wreck silhouette rises behind the north exit; the exit gate hook lights up when the fight ends.
- **Routes:** floor figure-8, berm ramps, jib hook ring, drop-down from any height; two exits from every pocket.
- **Navigation:** hazard-stripe floor paint leads north; hooks read against the sky.

## Exit lamps (#829)
Both arenas have a `BreadcrumbLamps` node (`level1/breadcrumb_lamps.gd`, reused) in the exit stub: 4 warm-white `#fff4e0` `OmniLight3D` lamps (`Lamp01..04`, alternating x = ±1.4, y 0.9) leading out past the shutter, plus one downward `ExitGlow` `SpotLight3D`; no shadows; `arena_ids` = that arena's id. They stay dim until `Events.arena_cleared` for the arena, then fade up as the shutter opens. 5 lights per arena. Test `test_l2_exit_lamps.gd`.

## Junkyard dressing (`l2_junk_dressing.tscn`, task #901)

SAM 3D props from `art/props/sam3d/` (tyre_stack, scrap_pile, pallet_stack, cable_spool, jerry_can, wheelbarrow) in 9 clusters of 2-5 (33 placements), instanced once into `level_2.tscn` as `JunkDressing` (world coordinates, groups `RiggersGap`, `Catwalk`, `A1`, `A2`). Connector clusters sit against the container walls at 8.5-10.5 m from the walking line; arena clusters sit in pit/yard corners outside the chute-to-chute fight lanes and the 9 m arena core. Instance reuse only (each prop = 2 draw items: surface + ink pass). The kit container stacks have no collider, so the test checks their boxes too. Test `test_l2_dressing.gd`; proof `proof/l2_dressing_proof.tscn` + `game/tools/shots/task-901.json`.
