# D-002 Ballot — nefer-voter-neon-1

## Critique of Proposal A
**Strengths:**
- **Damage-normalized Rage fill** (`actual_wp_damage_dealt / 15`, capped at +8/pull, plus WP kill / part-break / parry bonuses) cleanly solves the Wave-1 overflow and AR-vs-Pistol imbalance identified in `research.md` §5.
- **UX edge-case polish:** The **0.25 s double-tap lockout** before re-pressing `rage` triggers Rage Burst prevents accidental instant casts on `Q` / `L3+R3`, and the **2-state Sekiro grapple indicator** (grey diamond at 25–40 m → `#9dff4a` lock at ≤ 25 m) makes vertical routes readable early.
- **Parry anti-mash:** Combining an immediate bash with a concurrent parry window, instant cooldown reset on clean parry, and Sekiro-style shrinking window (`0.18 → 0.08 → 0.0 s`) handles multi-hit combos while shutting down blind mashing.
- **Multi-F differentiation:** Explicit spread bloom and range falloff curves (Pistol 0°/60 m, AR 22 m, Volley 12 m) give each mode a distinct job.

**Weaknesses / concrete problems:**
- **Dash graze immunity (0.15 s on 0.6 s CD):** Granting i-frames during Rage Dash turns it into a frequent invulnerability panic button rather than pure positioning/evasion. Proposals B and C rightly keep Dash non-invulnerable.
- **Global 1.5 s grapple cooldown:** A flat cooldown on *all* grapple points blocks mid-air chaining across spaced anchors, dampening Pillar 2 ("Never stand still") compared to a same-point lockout.
- **Heaviest systems surface:** Bundling shoot-to-detonate satchels (`Hurtbox` on live charges), 0.15 s Rage activation grace, 0.04 s parry mercy frames, shrinking parry windows, staged reloads *and* Holster Vent, plus a 3rd-WP-kill counter adds avoidable M2 implementation and tuning risk (even with a sensible cut list).

---

## Critique of Proposal B
**Strengths:**
- **Cleanest Rage math and D-001 alignment:** Pure weakpoint-damage fill (`+0.1` per WP damage dealt, overkill excluded, `+8` per parry) gives a single tuning knob with zero weapon bias. The fixed **200 base / 500 WP** Rage Shot budget solves the ×5 rifle-vs-volley disparity and lands right on D-001's breakpoints (breaks 400 HP drum / 300 HP tank; one-shots 150 HP Kite).
- **Best movement flow (Pillar 2):** No global grapple cooldown—only a **2 s same-point lock**—paired with jump-release slingshots and mid-air Rage Dash re-arming creates true vertical momentum without allowing single-perch yo-yoing.
- **Smartest Rage Burst design:** Dealing 40 dmg deliberately leaves 60 HP Claws alive and staggered, with guaranteed small-health drops on WP kills against Burst-staggered enemies—turning the special into a precision harvest setup rather than an auto-clear.
- **Crisp parry rule:** Immediate swing (0.15 s parry, melee hits at 0.12 s, 0.05 s mercy) where a missed swing **never interrupts a cyan attack** prevents early presses from accidentally cancelling the attack you tried to parry. Rate-limited satchel drops (max 1 per 15 s) prevent satchel flooding.
- **Clarity & buildability:** Compact tables, zero new input actions, exact contract/signal list, and a clear cut order.

**Weaknesses / concrete problems:**
- **Zero parry miss lockout during Rage:** Removing the miss lockout completely for 8 s invites blind RMB mashing during Rage. Keeping a short lockout (e.g., 0.25 s) preserves timing skill while still feeling forgiving.
- **No double-tap guard on `rage` → Rage Burst:** Without a brief lockout (like A's 0.25 s), a panicked double-press of `Q` / `L3+R3` wastes Rage Burst immediately on activation.
- **Generous ammo/reload stack:** Instant magazine refill on parry + 2 s stowed reload + pistol WP kills feeding AR/Volley may make reload/ammo pressure too loose; as B notes, the parry mag refill is the first thing to watch in playtests.

---

## Critique of Proposal C
**Strengths:**
- **Banked Rage segments & kill extension:** Banking completed 25% segments solves traversal-decay anxiety cleanly, and `+0.75 s` per WP kill (7 → 11 s max) rewards aggressive accuracy during the spike without self-chaining.
- **Crossfeed loop:** Weakpoint kills feeding ammo into the *other* limited modes (+6 rifle, +1 shell; pistol feeds both) directly rewards rotating across all three Multi-F modes.
- **Balanced grapple gating:** 0.5 s global CD + 3 s same-point lock prevents yo-yoing while still allowing fast multi-anchor chains.

**Weaknesses / concrete problems:**
- **Per-hit Rage gain reintroduces mode distortion:** Pistol `+3/hit`, AR `+1/hit`, Volley `+1/pellet (max +5)` works on 60 HP fodder, but against a 1200 HP Brute AR can farm `+10 Rage/s` while Volley earns `+6/s`. Damage-normalized fill (A and B) is structurally cleaner.
- **Unaddressed AR vs. Pistol range overlap:** Keeping draft Pistol/AR/Volley spread and falloff unchanged leaves AR out-DPSing Pistol at mid-long range (`research.md` §2).
- **Rage Shot calibrated too hot:** 300 base / **750 WP** strips over 60% of a Brute's total HP in one shot, overshadowing the follow-up fight compared to B's 200/500.
- **No satchel timeout & no Rage Burst double-tap guard:** A live satchel that never times out can be forgotten across an arena and block throwing a new one; re-pressing `rage` has no accidental double-tap guard.

---

## Ballot

```json
{
  "voter": "nefer-voter-neon-1",
  "model": "Gemini Neon (low)",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 4, "fun": 4, "buildable": 3, "clarity": 4 },
    "B": { "pillars": 5, "fit": 5, "fun": 5, "buildable": 4, "clarity": 5 },
    "C": { "pillars": 4, "fit": 4, "fun": 4, "buildable": 4, "clarity": 4 }
  },
  "amendments": [
    {
      "id": "nefer-voter-neon-1-B1",
      "to": "B",
      "change": "Lock Rage Burst for 0.25 s after Rage activation so an accidental double-tap of Q / L3+R3 cannot waste it."
    },
    {
      "id": "nefer-voter-neon-1-B2",
      "to": "B",
      "change": "Keep a short 0.25 s parry miss lockout during Rage (instead of zero lockout) so timing still matters."
    }
  ],
  "support": ["nefer-voter-neon-1-B1", "nefer-voter-neon-1-B2"]
}
```

— nefer-voter-neon-1 (Gemini Neon (low))
