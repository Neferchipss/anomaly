# Level 4: Outpost 2, the military cordon

Two greybox walks from D-003 Proposal C. Both build on the base08 kit grid (1.28 m): heights are 1.28 m steps (rim and landing `3.84 m`, gallery deck `7.68 m`), cells and gaps are multiples of it, so art can swap kit pieces in later. Both walks face `-Z`, expose `Start` / `End` `Marker3D`s and `PathWaypoints/W01..` for joining, and have an `ExitWarm` warm-white light at the exit.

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
