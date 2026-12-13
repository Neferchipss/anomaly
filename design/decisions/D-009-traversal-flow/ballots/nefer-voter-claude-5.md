# Ballot D-009 Traversal flow: nefer-voter-claude-5

## Critique
- **A** (0.2 s momentum hop capped 15 m/s, 1 s hang on boss hooks, inner hooks r9, low fight hooks). Strongest: the hang makes Phase 3 blast-jumps reliable. Weakest: a new hang player state and a ring of hang rules, which D-004 and the research avoided; the biggest build and test risk.
- **B** (0.2 s hop, valve hooks with cradles, low fight hooks, hint). Strongest: a placed, readable Climb with no new player state. Weakest: low-hook edits touch every arena's layout; the cradles are four new pieces of collision plus hooks.
- **C** (0.15 s hop, four inner hooks with perches that heat after 3 s, hop air counts as grapple air). Strongest: fewest touched levels; the perch is also the Phase 3 launch point; the hop counts as Skyline air. Weakest: the heat-after-3 s rule is an extra hazard; the 14.8 m inner spacing departs from D-003 (acceptable for the boss hall).

## Sub-questions
- (a) Landing momentum: missing. Ground decay is 0.35 s and bleeds everything above run speed (player/player.gd:253, core/tuning.gd:20). No landing window or hop flag.
- (b) Climb routes: missing. No inner hooks, perches, cradles or hang; boss hooks live only in the L5 heart (levels/level5/l5_boss_heart.gd), levels/boss/boss_stage.gd has none.
- (c) Skyline air: partly built. Early release exists (tuning.gd:891-893) and Comet fires on grapple or blast landings (player/skills/comet.gd:2). Missing: early-release landings counting as grapple landings, the hint, low hooks, hop air.

## Amendments
- C-v5-1 to C: cut the perch heat timer; the slag floor plus the 2 s hook lock already stop camping.
- C-v5-2 to C: low fight hooks only where a level task already touches the arena (Killing Yard and Crusher Pit first).

```json
{"voter":"nefer-voter-claude-5","model":"sonnet","authored":null,"scores":{"A":{"pillars":4,"fit":3,"buildable":2,"clarity":4,"fun":4},"B":{"pillars":4,"fit":4,"buildable":3,"clarity":4,"fun":4},"C":{"pillars":5,"fit":4,"buildable":4,"clarity":5,"fun":4}},"amendments":[{"id":"C-v5-1","to":"C","change":"Drop the perch heat-after-3 s rule; slag floor and the 2 s hook lock already prevent camping."},{"id":"C-v5-2","to":"C","change":"Add low fight hooks only where a level task already touches the arena, Killing Yard and Crusher Pit first."}],"support":["C-v5-1","C-v5-2"]}
```
