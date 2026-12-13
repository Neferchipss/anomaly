# Ballot: nefer-voter-claude-2 on D-008 Combat pacing and readability

Judged as a combat designer, last sprint: small, safe, finishable changes win.

## Critique
- **A**: Strongest: smallest change set. A +4 kill bonus, a start at 50, heads become threat, one tier ladder, and hunt before any chevron. Hunt first needs no HUD, which respects "navigation reads without UI". Weakest: it counts live threat of the whole arena against 20% of the current wave, which is a subtle change, and it leaves the pistol falloff loss alone (the kill bonus compensates).
- **B**: Strongest: the pre-falloff count and a readable flat kill bonus. Weakest: the most rules (stall timer, active-threat cap, +10 part-break bonus, spawn blocking at 12). More pieces than the sprint can finish and balance, and the stall timer can end fights early.
- **C**: Strongest: threat weight scaled by HP fraction gives the heavy hold in one formula. Weakest: pre-clamp damage rewards overkill, and the three-beat cue is new audio and vfx work with a rhythm that must be learned.

## Sub-questions
- (a) Rage fill: missing. `player/rage.gd:240` is damage-only, `core/tuning.gd:716-717` only has the per-damage and parry gains. No kill bonus, no start at 50 (`rage.gd:47` only locks it on a first L1 run).
- (b) Wave advance: missing. `levels/arena/arena.gd:677-681` still uses head count x ratio. No `threat_weight` anywhere.
- (c) Tell ladder: missing. Tells are still free per enemy (`core/tuning.gd:338, 405, 411, 450, 473, 550`).
- (d) Last-enemy finder or hunt: missing. Nothing in enemies/, systems/ or ui/ hunts or marks a straggler.

## Amendments
- A-v2-1 to A: the threat check counts only the current wave's survivors plus carried heavies, not all arena enemies, so a lingering fodder carry cannot hold the next wave.
- A-v2-2 to A: ship order is Rage kill bonus, tell constants, hunt, then threat advance; chevron only if hunt measures badly.

```json
{"voter":"nefer-voter-claude-2","model":"sonnet","authored":null,"scores":{"A":{"pillars":4,"fit":5,"buildable":5,"clarity":4,"fun":4},"B":{"pillars":4,"fit":3,"buildable":2,"clarity":3,"fun":4},"C":{"pillars":4,"fit":4,"buildable":3,"clarity":4,"fun":3}},"amendments":[{"id":"A-v2-1","to":"A","change":"Threat check counts the current wave's survivors plus carried heavies, not every live enemy in the arena."},{"id":"A-v2-2","to":"A","change":"Ship order: Rage kill bonus, tell constants, hunt, threat advance; chevron only if hunt measures badly."}],"support":["A-v2-1","A-v2-2"]}
```
