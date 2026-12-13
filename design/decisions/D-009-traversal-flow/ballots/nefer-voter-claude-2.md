# Ballot: nefer-voter-claude-2 on D-009 Grapple landing and the boss climb

Judged as a combat designer, last sprint: small, safe, finishable changes win.

## Critique
- **A**: Strongest: the boss hang gives real aimed time and a margin for Phase 3. Weakest: a new player state and raising rim hooks, plus "at least half of an arena's hooks are low" means rebuilding hook placement across levels. Largest cost and risk.
- **B**: Strongest: cradles are placed objects with plain collision and no new player state, and the low fight hooks are a clear rule. Weakest: low hooks per arena are still level edits, and two kinds of cradle (valve and anchor) mean more boss-hall work.
- **C**: Strongest: one mechanic (hop) plus one set of boss props (inner hooks with perches that double as the Phase 3 launch points). Skyline air time comes from rules, so no level is rebuilt. Weakest: the 0.15 s window is tight and inner hooks at 14.8 m break D-003 spacing (acceptable in a set piece).

## Sub-questions
- (a) Landing momentum: missing. `player/player.gd:249-253` still bleeds excess speed over 0.35 s (`core/tuning.gd:20`); no hop window anywhere.
- (b) Boss climb: missing. No inner hooks, perches, cradles or hang in `levels/boss/boss_stage.gd` or `enemies/boss/`.
- (c) Skyline air: partly built. Early release exists (`player/abilities/grapple.gd:320-329`, `core/tuning.gd:891-893`). Comet fires only on `grapple` or `blast` landings (`player/skills/comet.gd:26`), so early-release landings are not counted and there is no first-use hint.

## Amendments
- C-v2-1 to C: widen the hop window to 0.2 s, since a tight window punishes controller players.
- C-v2-2 to C: the first-use early-release hint ships first; it is a one-line task and the cheapest air-time gain.

```json
{"voter":"nefer-voter-claude-2","model":"sonnet","authored":null,"scores":{"A":{"pillars":3,"fit":3,"buildable":2,"clarity":4,"fun":4},"B":{"pillars":4,"fit":4,"buildable":3,"clarity":4,"fun":4},"C":{"pillars":4,"fit":5,"buildable":4,"clarity":5,"fun":3}},"amendments":[{"id":"C-v2-1","to":"C","change":"Landing hop window is 0.2 s instead of 0.15 s."},{"id":"C-v2-2","to":"C","change":"Ship the early-release first-use hint and early-release Comet landings first."}],"support":["C-v2-1","C-v2-2"]}
```
