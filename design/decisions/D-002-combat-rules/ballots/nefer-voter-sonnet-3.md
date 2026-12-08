# Ballot: nefer-voter-sonnet-3 (Claude Sonnet, low) — D-002 combat rules

The brief names no standard gate, so the ballot has no `standard` field. Rubric weights come from `brief.md`.

## Critique of A (Momentum-Precision Loop)
**Strengths**
- Rage fill is scaled by damage dealt, so Pistol, AR and Volley earn Rage at the same rate. That fixes the Wave-1 inflation in `research.md` §5.
- Rage Burst is on a re-press of `rage`, so there are no new buttons.
- It settles the "parry kill" ambiguity.
- Its blocked-exploit table is the most thorough of the three.

**Problems**
- It has the most moving parts:
  - mercy frames;
  - a shrinking parry window plus a miss lockout plus an instant reset;
  - staged reload plus Holster Vent plus per-mode recovery;
  - range falloff and AR bloom;
  - the AR 3-round Rage hyper-burst;
  - a satchel shoot-detonate bonus;
  - a 0.15 s activation grace that negates melee hits (a hidden invulnerability);
  - a dash with graze immunity.
- Many cooldown rules at once is the "piano recital" trap in `research.md` §6 (trap 8). It also makes the 6-lane estimate tight.
- It changes the draft heavily: pistol 32 damage / 10 rounds, and a new falloff curve for every gun.
- The parry has two stacked anti-spam systems (lockout and a shrinking window). That is hard for a player to read.
- Grapple cooldown of 1.5 s is global, which blunts the "quick repositioning" vision constraint.
- Its own risks list already says to cut four of these features.

## Critique of B (every skilled act pays for the next one)
**Strengths**
- It is the leanest answer and keeps the draft's shape.
- Per-damage Rage fill (+0.1 per point of weakpoint damage dealt, overkill ignored) is simple and mode-neutral. Its 480 HP first-wave pacing is checked against `BALANCE.md`.
- A fixed 200-damage Rage shot, shaped by mode, fixes the ×5 problem it identifies (volley ×9 stronger than rifle).
- Parry success reloads the current magazine, which ties parry to ammo triage.
- A same-point lock (2 s) with no global grapple cooldown gives chained hooks, which suits verticality.
- Satchel and Burst never build Rage, so they cannot be farmed.
- Its cut order is clear, and it needs no new input.

**Problems**
- Parry success gives a lot at once: no recovery, Rage, a refill, and a satchel drop (rate-limited to once per 15 s). It names this as its own first cut.
- Rage Burst deliberately leaves a 60 HP Claw alive. That is a nice idea, but it depends on D-001 numbers.
- Pistol weakpoint kills feed ammo to the other modes. This is good for switching, but it could make the pistol dominant (no per-mode Rage differentiation).
- "Dash re-arms on grapple" is a tiny extra rule that is not defined elsewhere.

## Critique of C (weakpoint kills pay for everything)
**Strengths**
- It is the most original economy: the weakpoint kill is the currency.
- A banked-segment Rage meter avoids both the decay trap and hoarding.
- Kill-based time extension rewards precision inside the spike.
- Ammo crossfeed rewards switching.
- The late-parry grace is a good feel detail.

**Problems**
- The Rage fill table is fiddly: different per-hit values for pistol, rifle and volley, and a per-pellet cap. That is a balance burden and invites mode-based farming (pistol earns 3× rifle per hit).
- Segment banking means Rage can almost always be rebuilt from carried partial progress, which weakens the "short power spike" arena rhythm if tuned loosely. It also needs a contract migration (replacing `rage_drain_floor`).
- Time extension up to 11 s plus no gain during Rage still allows long spikes that blur the pillar-3 "short windows".
- The Rage-shot "×2.5 weakpoint applies" with 300 base means 750 on a weakpoint. That is a bigger spike than B's 500, and is tied to a specific D-001 breakpoint.
- Several cut items (extension, slingshot, crossfeed) are core to its identity, so a cut proposal would be a different design.
- It is less specific on the parry stagger bonus and anti-spam than A.

## Summary
All three honour the hard constraints. B is the clearest and cheapest to build to a good final quality, and its rules are the easiest to read. A has the richest feel but the largest surface area. C has the best idea (kill economy) but the most tuning risk.

I rank B above A above C.

I support amendments that apply mostly to B:
- **B-1**: cap the parry rewards by choosing one of {Rage, refill} on the Claw 2-swipe's second parry, so a chain can't print resources infinitely.
- **B-2**: take from A the 0.04 s mercy window, to be written as the same 0.05 s held-hit buffer B already has. This is a clarification only.
- **C-1**: take from C the segment-banking idea as an option for the balance loop only (not a rule change).

```json
{
  "voter": "nefer-voter-sonnet-3",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 3, "buildable": 3, "clarity": 4, "fun": 4 },
    "B": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 5, "fun": 4 },
    "C": { "pillars": 4, "fit": 3, "buildable": 3, "clarity": 4, "fun": 4 }
  },
  "amendments": [
    { "id": "nefer-voter-sonnet-3-1", "to": "B", "change": "On a chained second parry (within 1 s of a previous clean parry) grant only the reload refill or the Rage gain, not both, so parry chains can't print resources." },
    { "id": "nefer-voter-sonnet-3-2", "to": "B", "change": "Define the held-hit buffer as 0.05 s (matching A and C) and state that the attacker's damage resolves after the buffer if no parry." }
  ],
  "support": ["nefer-voter-sonnet-3-1", "nefer-voter-sonnet-3-2"]
}
```

— nefer-voter-sonnet-3 (Claude Sonnet (low))
