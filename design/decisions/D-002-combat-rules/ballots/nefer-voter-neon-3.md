# D-002 Ballot: combat rules

## Critiques

### Proposal A: Momentum-Precision Loop
**Strengths**
- **Clearest edge-case specification:** Explicitly handles accidental `rage` double-tap (0.25 s lock before Rage Burst), satchel arming delay (0.12 s), and the draft's "parry kill" ambiguity.
- **Strong anti-mash parry:** Combining an immediate bash with Sekiro-style shrinking windows (`0.18 → 0.08 → 0.0 s` within 1.2 s) plus instant reset on clean parry solves both sluggish melee feel and RMB mashing (`research.md` §3).
- **Damage-normalized Rage fill:** `actual_wp_damage_dealt / 15` (capped at `+8` per pull) fixes Wave-1 overflow and AR-vs-Pistol imbalance without breaking the existing 50-floor decay contract.

**Weaknesses**
- **Global 1.5 s grapple cooldown:** A flat post-detach cooldown prevents chaining between spaced anchors, whereas a per-point lock (as in B and C) stops single-point yo-yoing without capping vertical flow (`research.md` §4A).
- **Feature density / build risk:** Stacks mercy frames, shrinking parry windows, dash graze i-frames, 0.15 s Rage activation grace, shoot-to-detonate satchel `Hurtbox`, staged reloads, and Holster Vent all in Milestone 2. Several of these (like shoot-to-detonate eating stray shots in crowds) add edge-case tuning cost for marginal gain.
- **Invulnerability creep:** 0.15 s activation grace and 0.15 s dash graze immunity soften the "every hit avoidable by movement/parry" rule.

### Proposal B: every skilled act pays for the next one
**Strengths**
- **Most cohesive resource and combat loop:** Every tool directly feeds the next without adding buttons—Rage Burst deals 40 dmg so 60 HP Claws survive staggered as deterministic health-harvest targets; clean parries refill the active magazine; pistol weakpoint kills feed the emptier specialty mode; stowed modes auto-reload after 2 s.
- **Cleanest Rage math and shot balance:** `+0.1` Rage per point of weakpoint damage dealt (excluding overkill) gives a single tuning knob for `BALANCE.md`'s 1–2 activations/arena target, and a fixed `200` base / `500` WP Rage Shot budget shaped by mode solves the ×5 AR-vs-Volley disparity cleanly.
- **Smart mechanical details:** Melee swing never interrupting a cyan attack prevents an early press from cancelling the attack you meant to parry; 0 s global grapple cooldown with a 2 s same-point lock + Rage dash re-arm makes verticality feel fast without enabling one-perch kiting.
- **Disciplined scope:** ~15 tasks with a clear cut order and zero new input actions.

**Weaknesses**
- **Missing Rage Burst double-tap guard:** Re-pressing `rage` immediately after activation could fire Burst by accident under pressure (easy fix via amendment).
- **Zero parry miss lockout during Rage:** Removing the miss lockout entirely during Rage encourages RMB mashing for 8 s instead of rewarding the wider 0.30 s timing window.
- **Invisible 15 s satchel-drop cooldown:** Rate-limiting parry-kill satchel drops to once per 15 s is safe for economy, though a cap-based check (like A/C) reads more transparently to the player.

### Proposal C: weakpoint kills pay for everything
**Strengths**
- **Banked 25-point Rage segments:** Matches the segmented HUD bar and removes "too awesome to use" hoarding fear (`research.md` §5) cleanly.
- **Simple, motivating Crossfeed:** Weakpoint kills feeding reserves of stowed limited modes directly rewards mode rotation without complex drop logic.
- **Balanced grapple lockout:** 0.5 s global + 3 s per-point lock prevents yo-yoing while preserving anchor-to-anchor movement.
- **Fun Rage extension:** 7 s base + 0.75 s per weakpoint kill (up to 11 s) rewards aggressive precision during the spike.

**Weaknesses**
- **Per-hit/kill Rage constants are brittle:** Separate `+3` / `+1` / `+1-per-pellet` constants are harder to keep fair across future weapons and enemies than damage-normalized fill (A and B).
- **No range falloff on AR or Volley:** Keeping draft damage without falloff leaves AR competing with Pistol at mid-long range (`research.md` §2).
- **Spiky Rage Shot & missing Burst guard:** `300` base / `750` WP is very high relative to a 1200 HP Brute, and re-pressing `rage` lacks a short accidental double-tap lockout.
- **No stowed auto-reload:** Pausing reloads on switch is good (Titanfall 2), but stowed auto-reload (A and B) creates a smoother combat cadence.

## Ballot

```json
{
  "voter": "nefer-voter-neon-3",
  "model": "Gemini Neon (low)",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 4, "fun": 4, "buildable": 3, "clarity": 5 },
    "B": { "pillars": 5, "fit": 5, "fun": 5, "buildable": 4, "clarity": 4 },
    "C": { "pillars": 4, "fit": 4, "fun": 4, "buildable": 4, "clarity": 4 }
  },
  "amendments": [
    {
      "id": "nefer-voter-neon-3-B-1",
      "to": "B",
      "change": "Add a 0.25 s lockout after activating Rage before re-pressing `rage` can trigger Rage Burst, preventing accidental double-tap casts."
    },
    {
      "id": "nefer-voter-neon-3-B-2",
      "to": "B",
      "change": "Keep a short miss lockout (0.25 s) on parry during Rage instead of zero lockout, so players still time parries inside the wider 0.30 s window rather than mashing RMB."
    }
  ],
  "support": ["nefer-voter-neon-3-B-1", "nefer-voter-neon-3-B-2"]
}
```

— nefer-voter-neon-3 (Gemini Neon (low))
