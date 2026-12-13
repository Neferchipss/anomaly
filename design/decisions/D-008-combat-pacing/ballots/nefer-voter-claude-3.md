# Ballot D-008 Combat pacing: nefer-voter-claude-3 (level and movement designer)

## Critique
- **C** - strongest: threat scaled by HP fraction gives the heavy hold from one formula and no second rule; a damaged Brute stops blocking the wave, which suits a player who keeps moving. Weakest: the three-beat cue is new audio and vfx, but it is cuttable and the ladder lengths still ship without it.
- **A** - strongest: smallest change (+4 kill bonus, threat sum, hunt). Weakest: threat is not HP-scaled, so a nearly dead Brute still holds its wave (a stall risk), and counting all waves' enemies changes the semantics. The crescendo 0.2 s before impact is below reaction time.
- **B** - strongest: heavy part breaks pay +10 so "kill the heavy" and "fill Rage" line up. Weakest: the most rules (25%, stall timer, spawn cap, two kill bonuses, pre-falloff count), so it is the least finishable in the sprint.

## Sub-questions
- (a) Rage fill: missing. `player/rage.gd:240` is damage x 0.1 only; no kill bonus, no start-at-50.
- (b) Wave advance: missing. `levels/arena/arena.gd:677-680` is head count x ratio; no `threat_weight`.
- (c) Tell ladder: missing. `core/tuning.gd:338` (0.5), `:405` (0.6), `:411` (0.8), `:450` (0.7), `:550` (0.45) are still free per enemy.
- (d) Last-enemy finder: partly built. `ui/hud/last_enemy_marker.gd:1-9` shows a bone diamond when at most 3 enemies remain and none died for 6 s. Hunt behaviour is missing.

## Amendments
- C-v3-1 (to C): drop the overlap cap of 20 and the chevron toggle. Reuse the existing `LastEnemyMarker` (diamond, `QUIET_S` 6 s) instead of a new chevron, and build hunt only.

```json
{"voter":"nefer-voter-claude-3","model":"sonnet","authored":null,"scores":{"A":{"pillars":4,"fit":4,"buildable":5,"clarity":4,"fun":3},"B":{"pillars":4,"fit":3,"buildable":3,"clarity":3,"fun":4},"C":{"pillars":5,"fit":4,"buildable":4,"clarity":4,"fun":4}},"amendments":[{"id":"C-v3-1","to":"C","change":"Drop the overlap cap and the chevron toggle; reuse the existing LastEnemyMarker (ui/hud/last_enemy_marker.gd) and build only the hunt behaviour."}],"support":["C-v3-1"]}
```
