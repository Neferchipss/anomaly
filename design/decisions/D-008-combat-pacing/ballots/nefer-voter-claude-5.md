# Ballot D-008 Combat pacing: nefer-voter-claude-5

## Critique
- **A** (+4 per weakpoint kill, threat weights, 3-step ladder, hunt then chevron after 10 s). Strongest: smallest, one readable number per rule, every piece reuses existing code. Weakest: "arena-wide living threat <= 20% of the wave total" is slightly odd wording; the 10 s chevron delay is long.
- **B** (+5 per kill, +10 per heavy part, pre-falloff count, threat at 25%, stall timer, ladder, hunt then finder). Strongest: honest L3/L4 tables and the hunt-first finder. Weakest: stall timer plus active-threat cap plus pre-falloff plus part bonus is too many new rules for a last sprint; ladder retunes charge +0.3 s.
- **C** (pre-clamp killing shot + flat +3, HP-scaled threat, three-beat cue, hunt first, chevron toggle). Strongest: HP-scaled threat gives the heavy hold with one formula. Weakest: pre-clamp counting is a hidden number and rewards overkill; the three-beat cue is a new audio/VFX job; a settings toggle adds UI.

## Sub-questions
- (a) Rage fill: missing. Only 0.1 per weakpoint damage and +8 per parry (player/rage.gd:240, tuning.gd:716-717). The weakpoint-kill signal exists (rage.gd:219) but only counts kills while Rage is active. No start-at-50.
- (b) Wave advance: missing. Head-count ratio only (levels/arena/arena.gd:677-681). No threat_weight anywhere.
- (c) Tell ladder: missing. Tells are free per enemy (core/tuning.gd:338, 405, 450, 473, 516).
- (d) Last-enemy finder: missing. Only the stuck-enemy respawn exists (arena.gd:497, out of scope). No hunt or chevron.

## Amendments
- A-v5-1 to A: the hunt sets in at 8 s with no damage (not 10 s), chevron at 12 s.
- A-v5-2 to A: ship (a) and (b) first; the tell ladder is a retune-only task, and the three tiers apply only where the change is 0.1 s or less.

```json
{"voter":"nefer-voter-claude-5","model":"sonnet","authored":null,"scores":{"A":{"pillars":5,"fit":4,"buildable":5,"clarity":5,"fun":4},"B":{"pillars":4,"fit":4,"buildable":3,"clarity":4,"fun":4},"C":{"pillars":3,"fit":3,"buildable":3,"clarity":3,"fun":4}},"amendments":[{"id":"A-v5-1","to":"A","change":"Hunt starts after 8 s without damage; chevron only after 12 s."},{"id":"A-v5-2","to":"A","change":"Ship Rage kill bonus and threat advance first; tell ladder is retune-only, applied where the change is 0.1 s or less."}],"support":["A-v5-1","A-v5-2"]}
```
