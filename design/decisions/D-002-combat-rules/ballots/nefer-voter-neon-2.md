# D-002 Ballot — nefer-voter-neon-2

## Critique of Proposal A
**Strengths:**
- **Damage-normalized Rage fill** (`actual_wp_damage_dealt / 15`, capped at +8 per trigger pull) cleanly solves the Wave-1 overflow and AR-vs-Pistol imbalance flagged in `research.md` §5.
- **0.25 s accidental double-tap lockout** on `rage` re-press for Rage Burst is a practical input-safety detail that B and C both miss.
- **Two-state Sekiro grapple UI** (grey 25–40 m → `#9dff4a` ≤ 25 m) gives great early route readability, and the **AR/Volley range falloff + spread bloom** gives each Multi-F mode a sharp job.
- Clear cut order and zero new input actions.

**Weaknesses:**
- **Feature creep / buildability load:** Stacking 0.15 s activation grace, 0.15 s dash graze immunity, 0.04 s parry mercy frames, *both* a 0.60 s miss lockout *and* a Sekiro shrinking window, shoot-to-detonate satchel `Hurtbox` logic, staged reloads, *and* Holster Vent auto-reloads adds a lot of edge-case surface area for Milestone 2.
- **Rage Burst (60 dmg) kills Claws outright:** Instantly wiping 60 HP fodder with an AoE shockwave does the killing for you instead of setting up precision weakpoint/parry follow-ups.
- **Global 1.5 s grapple cooldown** dampens anchor-to-anchor chaining compared to a per-point lockout, and **dash graze immunity** softens the "every hit avoidable with a readable tell" rule during Rage.

## Critique of Proposal B
**Strengths:**
- **Cleanest Rage formula:** `+0.1` per point of weakpoint damage actually dealt (ignoring overkill) + `+8` per parry is a single, transparent tuning knob that treats all three modes fairly and prevents Wave-1 Rage.
- **Best pillar synergy on Rage Burst:** Dealing 40 dmg deliberately leaves 60 HP Claws alive and staggered, and weakpoint kills on Burst-staggered enemies deterministically drop small health—turning the special into a precision harvest setup rather than a room-clear button.
- **Fixed-budget Rage Shot (200 base / 500 WP)** shaped by mode solves the ×5 AR-vs-Volley disparity cleanly without needing per-target damage caps.
- **Sharp combat-feel details:** Immediate melee swing that *never interrupts a cyan attack*, per-point grapple lock (0 global CD between different points) that re-arms Rage dash mid-air, and pistol weakpoint kills feeding the emptier limited mode alongside stowed reload.
- **No invulnerability on dash or grapple** keeps movement honest and readable.

**Weaknesses:**
- **No double-tap guard on Rage Burst:** Re-pressing `rage` (`Q` / `L3+R3`) immediately after activation could accidentally waste Rage Burst under pressure (especially on `L3+R3` stick click).
- **150° base parry cone is generous:** Allowing parries up to 75° off-center in normal play makes flanking melee threats less dangerous and reduces the contrast with Rage's forgiving parry.

## Critique of Proposal C
**Strengths:**
- **Weakpoint-kill crossfeed** (+6 AR / +1 Volley on non-held mode WP kills) is a clean, deterministic reason to rotate back to Pistol without needing stowed auto-reload.
- **Paused reload** (without auto-reload) preserves reload management while removing swap punishment, and **per-point grapple lockout (3 s)** prevents perch yo-yoing.
- Lean, buildable scope with zero new input actions.

**Weaknesses:**
- **Per-hit + per-kill Rage table** is more brittle to tune across modes and enemy HP pools than damage-normalized fill (`research.md` §5).
- **Banked 25% Rage segments that never drain** make sitting at 75% between arenas completely free, weakening anti-hoarding pressure.
- **300 base / 750 WP Rage Shot** is overly hot (750 WP takes >60% of a 1200 HP Brute in one click), and **kill-extending Rage up to 11 s** stretches the "short power spikes" pillar.
- **No range falloff on AR or Volley** leaves the AR-vs-Pistol mid-range overlap from `research.md` §2 unaddressed, and a **satchel that never times out** can strand your single live charge across the arena.

## Ballot

```json
{
  "voter": "nefer-voter-neon-2",
  "model": "Gemini Neon (low)",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 5, "buildable": 3, "clarity": 5, "fun": 4 },
    "B": { "pillars": 5, "fit": 5, "buildable": 4, "clarity": 5, "fun": 5 },
    "C": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 4, "fun": 4 }
  },
  "amendments": [
    {
      "id": "nefer-voter-neon-2-1",
      "to": "B",
      "change": "Add a 0.25 s accidental double-tap lockout after activating Rage before re-pressing rage can trigger Rage Burst."
    },
    {
      "id": "nefer-voter-neon-2-2",
      "to": "B",
      "change": "Narrow the base parry acceptance cone from 150° to 90° (widening to 130° during Rage) so players must face incoming threats."
    }
  ],
  "support": [
    "nefer-voter-neon-2-1",
    "nefer-voter-neon-2-2"
  ]
}
```

— nefer-voter-neon-2 (Gemini Neon (low))
