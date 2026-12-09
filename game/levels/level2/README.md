# Level 2: Outpost 1 Junkyard (connectors)

Greybox walks from design proposal C (`design/decisions/D-003-level-structure/proposals/C.md`, Level 2). Each scene exposes `Start` / `End` `Marker3D`s (facing -Z) and `PathWaypoints`, like the Level 1 connectors. Exits are lit warm-white; no amber, cyan, red or acid green is used for wayfinding (the only green is the `GrapplePoint` highlight, which the prop owns). Both scenes are generated from simple CSG boxes; the art lane dresses them later.

## C2A: The Rigger's Gap (`l2_c2a_riggers_gap.tscn`, ~190 m, ~19 s walk + the swing)
- **Beat:** yard run past dead cables and a painted tally wall (`Story/WarningTally`) to a fallen rigger's perch (`PerchDeck`, +0.5 m, `GrapplePickup` `Area3D` with a warm light). Taking the pickup gives the grapple. Then the Takeoff lip, a 34 m trench, and a landing with a warm-lit exit frame. The wreck silhouette (`Geometry/Backdrop`) shows above the exit wall.
- **The gap:** `Hook1` is 16 m past the lip, `Hook2` is 18 m past `Hook1`; both hang on dead pylons. A missed swing drops 11 m onto the trench floor; `MissRamp` (18 degrees, 10 m wide) walks back up to the landing.
- **Grapple unlock:** no grapple-unlock flag or signal exists in the project yet. The scene root (`L2C2ARiggersGap`) keeps a scene-local `grapple_unlocked: bool` and a `grapple_granted` signal, set by `grant_grapple()` when the player body (a `CharacterBody3D` with `launch`) enters `GrapplePickup`. When a real unlock contract lands, replace the body of `grant_grapple()`.

## C2B: The Cable Catwalk (`l2_c2b_cable_catwalk.tscn`, ~220 m, ~21 s)
- **Beat:** a long yard run to a dead crane arm (`Geometry/Crane/DeadCraneArm`, visual only), two hooks up the arm (`Hook1` 17 m from the base, `Hook2` ~20 m further at the tip), then a catwalk 15 m up between humming conduits. There is no walkable route up; the grapple is the way.
- **Hooks for later tasks:** `SkillTerminal` (`Node3D`, D-005 hook) and `SmashableAltar` (`Node3D`, D-006 hook) sit on the deck.
- **Overlook:** the catwalk ends at a window (8 m wide, closed by an invisible `WindowGuard` collider so the player can look but not walk out). It frames `A2Frame` (`Marker3D`, where Arena A2 will sit) with a derrick silhouette and a floor 13 m below. The exit is a warm-lit door on the east side landing; `End` is on that landing.

## Test
`game/tests/test_level2_walks.gd`: both scenes load; walk length is 12-30 s at run speed; a capsule walking 8 directions from `Start` and every waypoint never leaves the level; every `GrapplePoint` has walkable ground within 25 m with clear line of sight; no reserved colours on lights or materials; C2A hook spacing, the miss ramp and the grapple flag; C2B terminal/altar/`A2Frame` exist and the catwalk is not reachable on foot.

Proof: `game/tools/shots/task-376.json` (renders `proof/l2_walks_proof.tscn`, both scenes side by side).
