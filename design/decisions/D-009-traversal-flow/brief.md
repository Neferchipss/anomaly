# D-009 Brief: Grapple landing and the boss climb (landing momentum, Climb-phase routes, Skyline air time)

Council decision. Process: `swarm/COUNCIL.md` (all six stages). Status: **open** (NEFER sent these to council, 2026-12-10).

## The question
Three linked traversal questions from the playtest critic (`critic-grapple-movement.md`). One decision, one winning proposal, which **must answer every sub-question**:

**(a) Landing momentum.** DESIGN promises "momentum kept out of the grapple", but it disappears on touchdown (finding 6). Evidence:
- Exit speed = `0.6 x d / T x 0.8`, `T = clamp(0.5 x d/15, 0.25, 0.65)`: a 5 m pull exits at 9.6 m/s (below the 10.5 m/s run speed), 10-19.5 m at 14.4 m/s, 25 m at 18.5 m/s.
- On landing `_step_ground_velocity` bleeds everything above run speed in `player_momentum_ground_decay_s = 0.35`. The arrival hop is 4 m/s at g = 28, about 0.29 s of air at attach height, so the kept momentum lasts about 0.3 s of air plus 0.35 s of decay.
- There is no slide or bunny-hop rule to carry speed.
Decide: does a jump within a short window after a grapple or satchel-blast landing (critic: 0.15 s) keep 100% of the horizontal speed and pause ground decay (a "momentum hop"); or does ground decay get longer (critic: 0.35 -> 0.6 s); or a mix; or today's decay stays. (A floor on grapple exit speed, about 13 m/s, is already a task and is not part of this question.)

**(b) The boss Climb phase** (D-004, Phase 2): how does it bring the player to what they climb for? Evidence (finding 10):
- All 8 boss hooks sit on one ring at radius **25.5 m**, y = 10, hanging from a crane girder with no collision, 3.5 m above the gallery (r 22-29, y 6.5). Grappling only moves you around the rim, away from the core.
- The 3 Core Valves are at the centre, 9-11 m up. From a rim hook you are about 20 m or more from the valves, well past the volley's **8 m** full-damage range.
- Phase 2 says "stay on hooks and catwalk" to avoid slag. There is no hang state: a pull ends and you fall. Adjacent hooks can't be ping-ponged because the 2 s lock is longer than a 0.65 s pull plus the turn.
- Phase 3 cable anchors (y about 16.5-20) need "grapple to a hook, then satchel blast-jump"; after arriving at 10 m you have about 0.3 s of hop before you fall.
Options the critic named (pick one, a mix, or a replacement): **(a)** 3-4 **inner hooks** at radius 9-11 m, y 12-14, appearing in Phase 2, one over each valve; **(b)** a **hang state** (hold grapple at arrival to dangle up to 1.5 s with full aim); **(c)** **perches or bars at the anchors** to swing from or stand on. Phase 3 reach (cable anchors) must be considered too.

**(c) Skyline air time.** The D-005 Skyline upgrades (Hang Time, Wind Loader, Comet, Hawk) get only about 0.55-0.95 s of air per grapple (pull 0.25-0.65 s plus hop about 0.29 s); Comet fires at *grapple* landings, which happen on 6-10 m perches where fodder rarely stands; Hawk and Hang Time have under a second per grapple unless early release is used (finding 12). Decide whether and how air time is increased: low hooks (2-3 m, like Crusher Pit's at y 2.6) so grapple landings end inside the fight; teaching the early-release lift (`grapple_early_release_lift_mps = 5`) with a prompt; counting early-release floor landings as grapple landings for Comet; or leaving it.

## Hard constraints
- **Pillars**: never stand still is the one this decision mostly serves; precision pays (aiming mid-air must stay possible); short power spikes (movement must not make Rage unnecessary).
- **Movement rules** (DESIGN, D-002 grapple): grapple is Sekiro-style, a hook range of 10 m (boss-stage hooks as built), a 2 s hook lock after a pull, while pulled you can shoot, switch, reload, parry and detonate; satchel blast jump (about 8 m).
- **Final boss** (D-004): three phases each a different verb; Climb = grapple up to crack the core valves, Strip and Cut keep their verbs; about 4 minutes; no boss health bar; checkpoints at Phases 2 and 3; cable anchors reachable with margin (the 16-17 m note in the D-004 decision thread).
- **Arena rules** (D-003): 3-4 hooks per compact arena, 5-6 per wide one, 18-24 m apart, at least one visible from the entry. No amber, cyan, red or acid green for wayfinding (acid green is the grapple's own colour).
- **No exploit loops**: momentum carry must not let the player skip arenas, escape the arena walls, or trivialise the level layouts (they were built for current speeds).
- **Standard** (VISION): meaningful and well-designed; references first; navigation reads without UI.

## Out of scope
Tuning numbers (exact speeds, hop heights, decay values within the chosen shape), the grapple exit-speed floor, rope visuals and sound (tasks), coyote time and jump buffering (tasks), the Killing Yard hook placement fix (a level task), Skyline node values. Implementation tasks come after the vote.

## A complete proposal covers
1. An answer to each of (a), (b), (c), each with the rule as it would read in `design/DESIGN.md`, and what it replaces.
2. For (b): where each added element sits in the boss hall (radii, heights), when it appears, what it does to the Phase 2 slag and volley range, and how the player gets from the Climb to Phase 3's cable anchors.
3. For (a) and (c): a worked example with numbers (pull distance, exit speed, window, resulting air time and distance) on an existing arena or the boss stage.
4. How it serves each pillar; cost in lanes and tasks; what ships first for M3; what is cut first; one measurable playtest check per rule.

## Rubric
```json
{ "weights": { "pillars": 3, "fit": 2, "fun": 2, "buildable": 2, "clarity": 1 } }
```
Default weights.

## Starting sources (verify in the research stage)
- `C:\Work\anomaly-swarm\playtest\critic-grapple-movement.md` findings 6, 10 and 12 (evidence and numbers above; copy their cited sources into `research.md` after checking them).
- Titanfall 2 grapple speed carrying into jumps and wallruns (Prima guide); Ultrakill slide-jump momentum (Ultrakill Wiki, speedrun.com movement notes).
- DOOM Eternal air-time anchors: monkey bars and double-jump refills (TrueAchievements walkthrough, gamepressure).
- Sekiro and Attack on Titan-style hang/swing traversal; Just Cause 3 and Dishonored-style grapple momentum.
- Earlier decisions: D-002 combat rules (grapple, satchel), D-003 level structure, D-004 final boss, D-005 skill tree (Skyline).
