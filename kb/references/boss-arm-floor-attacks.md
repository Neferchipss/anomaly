# Boss arm floor attacks: measured from the floor you stand on
Used by: #1570.

The Piston Arms are mounted 4.5 m above the hall floor (`boss_heart.tscn` sits on `BossAnchor` at 1.5 m and holds each arm at local y 3). DESIGN.md (boss table) says the sweep runs along the floor ring 1.1 m high and the answer is "jump or grapple over", and the slam shows a white circle where it lands. Both only read if they are measured from the floor.

## What we do
- `boss_arm.gd` `_floor_y_below(pos)`: a ray straight down from the target's position when the tell begins, on layer 1, skipping the boss's own parts and anything that isn't level geometry (StaticBody3D, CSG, GridMap). With nothing below (a bare test), it falls back to the arm's own height.
- Sweep: hits while the target's feet are less than `boss_arm_sweep_height_m` (1.1 m) above that floor. Jumping 1.3 m clears it.
- Slam: the circle and the hit point sit on that floor.

## Measured
- `test_boss_arm.gd` with the arm mounted 4.5 m up over a floor at y 0: standing target hit once, target 1.3 m up not hit, slam circle at y 0.05. Before the fix: the 1.3 m target was hit and the circle sat at y 4.55.
- The real hall (`l5_boss_heart.tscn`, boss on `BossAnchor`): the slam circle lands at y 0.05 on the hall floor.

## References
The task names Elden Ring and Cuphead (low sweeps you clearly hop over, ground markers drawn flat on the floor). I didn't find a page or clip that shows this for either game, so none is linked yet. Add one here when someone finds it.
