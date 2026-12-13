# Ballot nefer-voter-claude-1: D-008 Combat pacing and readability

Voter view: fast boomer-shooter player, small safe changes the last sprint can finish.

## Critique
- **A** Strongest: the plainest package. One flat +4 on a weakpoint kill, threat weight with no extra HP rule (a live heavy simply holds), and a hunt that skips the token queue before any chevron. Weakest: the chevron fallback still adds a UI task, and the ladder's cyan crescendo "0.2 s before impact" is a cue nobody can react to.
- **B** Strongest: the readable ladder table, and +10 for a heavy's broken weakpoint part makes "kill the heavy" and "fill Rage" the same job. Weakest: the most moving parts (pre-falloff count, stall timer, active-threat cap at 12, 6 s token rule, HP-scaled heavy threat); too much to land and tune in the last sprint.
- **C** Strongest: threat scaled by HP fraction gives the heavy hold in one formula, and the three-beat cue is the best answer to the reaction-time problem. Weakest: stacks pre-clamp damage and a +3 kill bonus (two Rage changes), adds a 20-threat spawn cap and an accessibility toggle; chevron timing differs from the brief.

## Sub-questions
- (a) Rage fill: missing. `player/rage.gd:240` is damage x `rage_gain_per_weakpoint_damage` (core/tuning.gd:716) only; no kill bonus, no start at 50.
- (b) Wave advance: missing. `levels/arena/arena.gd:677-680` compares alive heads to total x ratio; no `threat_weight` anywhere.
- (c) Tell ladder: missing. Tells are still free per enemy (core/tuning.gd:338, 386, 405, 411, 450, 473, 550, 1128).
- (d) Last-enemy hunt/finder: missing. No hunt state or edge chevron in enemies/ or levels/arena/; only a stuck-enemy respawn exists elsewhere.

## Amendments
1. **A-v1-1** (to A): in (c) drop the "crescendo 0.2 s before impact" press cue; use a rising chime that peaks at contact and ship only the length changes first.
2. **A-v1-2** (to A): in (d) the hunt gate is 8 s without damage (brief value), chevron only after hunting fails for a further 6 s.

```json
{"voter":"nefer-voter-claude-1","model":"sonnet","authored":null,"scores":{"A":{"pillars":4,"fit":5,"buildable":5,"clarity":4,"fun":4},"B":{"pillars":4,"fit":3,"buildable":2,"clarity":4,"fun":4},"C":{"pillars":5,"fit":4,"buildable":3,"clarity":3,"fun":4}},"amendments":[{"id":"A-v1-1","to":"A","change":"In (c) replace the 0.2 s pre-impact crescendo press cue with a chime that rises and peaks at contact; ship tell length changes first."},{"id":"A-v1-2","to":"A","change":"In (d) hunt starts after 8 s without damage; the edge chevron appears only if hunting has failed for a further 6 s."}],"support":["A-v1-1","A-v1-2"]}
```
