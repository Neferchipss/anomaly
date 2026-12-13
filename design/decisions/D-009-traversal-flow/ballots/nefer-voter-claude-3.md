# Ballot D-009 Traversal flow: nefer-voter-claude-3 (level and movement designer)

## Critique
- **C** - strongest: puts valves inside the 8 m volley range with standable perches, and the same perches launch Phase 3 (about 19.5 m reach with margin). It adds no new player state and needs no rebuild of the arenas. Weakest: Skyline air comes only from the hop rule, with no low-hook placement, and perch heat is one more timing system.
- **B** - strongest: cradles plus fight hooks answer all three questions, and the tip timer is cheap. Weakest: it needs a level task for every level, and a tip into an arm's slam circle is a real risk.
- **A** - strongest: the hang makes the Phase 3 blast reliable. Weakest: a hang state is a new player state with its own animation and edge cases, and there is a ceiling and arm-reach risk.

## Sub-questions
- (a) Landing hop: missing. `core/tuning.gd:20` decay 0.35 s, applied at `player/player.gd:253`; no jump-after-landing rule.
- (b) Boss Climb routes: missing. `levels/boss/boss_stage.gd` has no inner hooks, perches or hang; only rim hooks exist.
- (c) Skyline air: partly built. Early release exists (`player/abilities/grapple.gd:320-329`, `core/tuning.gd:891-893`), and Comet exists (`player/skills/comet.gd`). Early-release landings counting as grapple landings, the hint and low hooks are missing.

## Amendments
- C-v3-1 (to C): add 1-2 low fight hooks (2.5-3.5 m) in L2 A1 only, as B proposes, to give Skyline landings in the fight.
- C-v3-2 (to C): make the perch heat timer 3 s but cut it first if the boss jab and bolt already keep players moving.

```json
{"voter":"nefer-voter-claude-3","model":"sonnet","authored":null,"scores":{"A":{"pillars":3,"fit":3,"buildable":2,"clarity":3,"fun":4},"B":{"pillars":4,"fit":4,"buildable":3,"clarity":4,"fun":4},"C":{"pillars":5,"fit":4,"buildable":4,"clarity":4,"fun":4}},"amendments":[{"id":"C-v3-1","to":"C","change":"Add 1-2 low fight hooks (2.5-3.5 m) in L2 A1 only, as in B, so Skyline grapple landings end in the fight."},{"id":"C-v3-2","to":"C","change":"Perch heat is the first cut if boss attacks already keep players moving."}],"support":["C-v3-1"]}
```
