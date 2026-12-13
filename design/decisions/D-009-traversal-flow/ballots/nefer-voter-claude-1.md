# Ballot nefer-voter-claude-1: D-009 Grapple landing and the boss climb

Voter view: fast boomer-shooter player, small safe changes the last sprint can finish.

## Critique
- **A** Strongest: 1.0 s hang with full aim is the most fun answer to the Climb and fixes Phase 3 reach. Weakest: a new player state on boss hooks plus chain-drop hooks and a conditional service ring; the riskiest build and the only one that reopens "no hang state".
- **B** Strongest: no new player state; cradles under valve hooks (6.8 m to valve, inside volley range) plus 1-2 low fight hooks per arena attack the real cause of short air time, and Comet counts hop and early-release landings. Weakest: cradle tip timer, four anchor cradles and per-arena fight hooks are several level tasks.
- **C** Strongest: cheapest on levels (no low hooks), four perched inner hooks reused as Phase 3 launch points, heat reuses slag damage. Weakest: redefines "grapple air" through hops (more skill-system code), and 14.8 m inner spacing breaks D-003 spacing.

## Sub-questions
- (a) Landing momentum hop: missing. Decay is still `player_momentum_ground_decay_s` 0.35 (core/tuning.gd:20); no hop window in player/. Exit speed floor is built (core/tuning.gd:887; player/abilities/grapple.gd:601-608).
- (b) Boss Climb: missing. No inner hooks, hang state or perches in levels/boss/boss_stage.gd; `boss_core_hang_speed_mps` (core/tuning.gd:1163) is unrelated.
- (c) Skyline air time: partly built. Early release exists (player/abilities/grapple.gd:320-329, tuning 891-893); missing: first-use hint, early-release landings counting for Comet (player/skills/comet.gd:2 says grapple or blast only), low fight hooks.

## Amendments
1. **B-v1-1** (to B): ship order is hop plus Comet trigger plus hint first; cradle tip timer is cut first (cradles stay plain).
2. **B-v1-2** (to B): the hop window is 0.15-0.2 s tuned by task, with a cap at the grapple top exit speed.

```json
{"voter":"nefer-voter-claude-1","model":"sonnet","authored":null,"scores":{"A":{"pillars":4,"fit":3,"buildable":2,"clarity":4,"fun":5},"B":{"pillars":4,"fit":4,"buildable":4,"clarity":4,"fun":4},"C":{"pillars":4,"fit":3,"buildable":3,"clarity":3,"fun":4}},"amendments":[{"id":"B-v1-1","to":"B","change":"Ship order: hop, Comet trigger widening and early-release hint first; cut the cradle tip timer first, cradles stay plain."},{"id":"B-v1-2","to":"B","change":"Hop window 0.15-0.2 s tuned by a balance task, horizontal speed capped at the grapple top exit speed."}],"support":["B-v1-1","B-v1-2"]}
```
