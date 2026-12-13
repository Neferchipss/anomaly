# Ballot nefer-voter-claude-4: D-008 Combat pacing and readability

Judged as the gameplay programmer building this in the last sprint.

## Critique
- **A (strongest on buildability):** one flat +4 per weakpoint kill is one line in `player/rage.gd` (line 240 area, beside the existing damage gain). Threat advance counts live threat against 20% of the wave total, so no HP polling. The ladder is only constant changes. Weakest: "all waves counted" changes the meaning of `_current_wave_alive` in `arena.gd` (~line 675), and the hunt state is the only real AI work.
- **B (weakest):** the most moving parts: kill bonus, +10 heavy-part bonus, pre-falloff counting, HP-scaled threat, a 45 s stall timer, an active-threat spawn cap, tiers, hunt and chevron. The pre-falloff count needs the damage pipeline touched. The stall timer is a second advance path to test.
- **C:** the pre-clamp count plus +3 is neat, and HP-scaled threat removes the separate heavy rule. But it adds a three-beat cue (new audio and VFX timing), a threat cap of 20 and a chevron toggle. The cue is the risky piece, and the proposal says to cut it first.

## Sub-questions: already in the game or missing
- (a) Rage fill: missing. `rage.gd:240` is damage x 0.1 only, `rage_gain_parry` 8 in tuning. There is no kill bonus and no start-at-50.
- (b) Wave advance: missing. `arena.gd:677-680` is head count x 0.2. No `threat_weight` anywhere.
- (c) Tell ladder: missing. Tells are still per-enemy constants (claw swipe 0.5, backhand 0.6, stomp 0.8 in `core/tuning.gd`).
- (d) Last-enemy finder or hunt: missing. The only hits are door chevrons, not enemy markers. Attack tokens exist in `enemies/base/attack_token_pool.gd`.

## Amendments
- A-v4-1: to A. Ship order is (a) kill bonus, then (c) constants, then (b) threat advance with a static test, then the hunt. The chevron stays cut until a playtest shows the hunt failing.
- A-v4-2: to A. Threat counts only the current wave's enemies, with the current-wave alive count as today. The "all waves" sum is dropped, because it changes bookkeeping in `arena.gd` for little gain.

```json
{"voter":"nefer-voter-claude-4","model":"sonnet","authored":null,"scores":{"A":{"pillars":4,"fit":5,"buildable":4,"clarity":5,"fun":4},"B":{"pillars":4,"fit":3,"buildable":2,"clarity":3,"fun":4},"C":{"pillars":4,"fit":4,"buildable":3,"clarity":4,"fun":3}},"amendments":[{"id":"A-v4-1","to":"A","change":"Ship order: Rage kill bonus, then tell constants, then threat advance with a static wave-file test, then hunt; chevron stays cut unless a playtest shows hunt failing."},{"id":"A-v4-2","to":"A","change":"Threat advance sums only the current wave's enemies (keep current_wave_alive bookkeeping); drop the all-waves sum."}],"support":["A-v4-1","A-v4-2"]}
```
