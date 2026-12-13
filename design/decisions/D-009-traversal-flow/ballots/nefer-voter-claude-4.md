# Ballot nefer-voter-claude-4: D-009 Grapple landing and the boss climb

Judged as the gameplay programmer building this in the last sprint.

## Critique
- **C (strongest):** the hop (0.15 s, once per landing, capped) is a small change in `player/player.gd` around `_step_ground_velocity`. Four inner hooks with perches use existing collision and slag damage, and the perches double as the Phase 3 launch points. It adds no new player state. Weakest: the Skyline answer leans only on counting hop air and early-release landings, with no low hooks, so Comet may still rarely fire. The 0.15 s window is tight.
- **B:** the same hop with a 0.2 s window, which is kinder. Cradles are placed objects, with no hang state. Fight hooks and the Comet widening answer (c) best. Weakest: it needs a level task per level for fight hooks, plus a boss controller task for dropping and winching the valve hooks.
- **A (weakest):** it adds a boss-only hang state, a new player state with hook, jump, dash and satchel interactions. It also adds a service ring and rim hooks that rise in Phase 3, plus per-level low-hook work. This is the highest risk for a last sprint.

## Sub-questions: already in the game or missing
- (a) Landing momentum: missing. `player.gd:253` uses `player_momentum_ground_decay_s` (0.35, `core/tuning.gd:20`) with no hop window.
- (b) Boss climb: missing. `levels/boss/boss_stage.gd` has no inner hooks, perch or hang. Only the START_TOOLS line mentions grapple (line 8).
- (c) Skyline air time: partly in the game. Early release exists (`player/abilities/grapple.gd:320-329`, lift 5 m/s, `tuning.gd:891-893`). Missing: Comet counting early-release landings, the first-use hint and low fight hooks.

## Amendments
- C-v4-1: to C. Use the 0.2 s window, not 0.15 s (as in B), and cap kept speed at 15 m/s.
- C-v4-2: to C. Add B's Comet widening and a fight hook only in L2 A1 and L2 A2 for (c). No other levels are touched.

```json
{"voter":"nefer-voter-claude-4","model":"sonnet","authored":null,"scores":{"A":{"pillars":3,"fit":3,"buildable":2,"clarity":3,"fun":4},"B":{"pillars":4,"fit":4,"buildable":3,"clarity":4,"fun":5},"C":{"pillars":4,"fit":4,"buildable":4,"clarity":4,"fun":4}},"amendments":[{"id":"C-v4-1","to":"C","change":"Hop window 0.2 s instead of 0.15 s; kept speed capped at 15 m/s."},{"id":"C-v4-2","to":"C","change":"Add B's Comet widening for early-release and hop landings, plus one low fight hook in L2 A1 and L2 A2 only."}],"support":["C-v4-1","C-v4-2"]}
```
