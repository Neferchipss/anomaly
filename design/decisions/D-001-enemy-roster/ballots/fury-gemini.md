# D-001 Ballot — fury-gemini

All three proposals pass NEFER's hard constraints (Jackal Claw + rig-sharing variation, existing Centaur Brute sculpt, two text-briefed AI enemies, exposed weakpoints on every type, FMF2 comic-readability focus) and converge on the same sound five-role skeleton: swarm fodder, flanking leaper, disarm/flank Brute, hovering aerial threat, and backline tether support. The real separation comes from **20-minute campaign pacing**, **Pillar 1 vs. single-answer lock-in**, **Brute completeness**, and **art/rigging buildability** on our hardware (one `tool:rigging` machine, 4 GB VRAM ceiling on FURY).

---

## Proposal A — Scrap Kite & Herald

**Strengths**
- **Best Pillar 1 support mechanic:** The Herald's cable drops cabled enemies' *body* damage to 25% while leaving *weakpoints* at 100%. Spraying fails, aiming still works, and diving the Herald remains an active alternative — directly serving Pillar 1 (*Precision pays*) without creating a DOOM Eternal Marauder-style single-key lock-in (`research.md` §4, §6).
- **Cleanest math & clarity:** Raising Brute HP to ~1200 hits `BALANCE.md`'s Pistol TTK target (~6 s weakpoint / ~16 s body) cleanly with zero extra armour rules. Tells, attack-token caps (2 melee, 1 ranged), weakpoint sub-pools, Brute post-disarm Charge + wall stun, and cut order are all unambiguous.
- **Sharp asset attention:** Explicitly uses the Jackal Claw's removable backpack harness for the Pouncer's upright pressure bottles and flags that the existing concept's gold studs should be dulled so they don't collide with `#ffb21f` weakpoint amber (`kb/art-bible.md`).
- **Low VFX clutter & honest scope:** Rigid-part AI enemies (no cloth sim or organic skinning), no translucent dome shader or lingering floor pools, and a realistic ~28-task estimate.

**Weaknesses**
- **Severe ~20-minute pacing flaw:** Keeping the `DESIGN.md` draft's debut order (L1, L2, L3A2, L4A1, L4A2) leaves the first **~8.5 minutes** as pure ground melee (Claw + Pouncer only), with **no ranged parry and no aerial enemy until Level 4 (~10.5 min in — past the halfway point)**. Level 2 unlocks the Sekiro-style grapple but gives it no vertical combat target; Level 4 then crams both new AI enemies into the final outdoor zone.
- **Missing ranged parry on the Brute:** Dropping the Brute's parryable round concentrates all projectile parrying onto a Level 4 enemy, and making Stomp hit the rear half discourages close rear-tank flanking.
- **Minor buildability gaps:** Backward-knee stilt walking on the Herald is harder to animate than a wheel/hover unit, and Scrap Kite's 6–12 m orbit specifies no ceiling clamping for indoor Level 5 Factory arenas.

**Fit with constraints & ~20-minute game:** Strong on existing assets, art bible, and `BALANCE.md`, but weak on 20-minute cadence — half the game plays without aerial verticality or projectile parrying.

---

## Proposal B — Lantern & Dynamo

**Strengths**
- **Best buildability for this team:** Both AI enemies are explicitly designed with **no walking legs and no creature skeleton** — Lantern is a rigid floating scrap furnace moving between preset air positions (eliminating 3D flight pathfinding edge cases), and Dynamo rolls on one fat tyre with one arm and a rigid coil mast. Neither competes for the single `tool:rigging` machine, and the ~28-task estimate is grounded.
- **Strong ~20-minute pacing:** Debuts land at ~0, 3, 5, 8.5, and 10.5 min (L1, L2A1, L2A2, L3A2, L4A1), fixing the Level 2/3 Volley mismatch (`research.md` §3), giving Level 2's newly unlocked Grapple an immediate vertical target (Lantern), and bringing ranged parrying online by minute 5.
- **Best Centaur Brute design:** Keeps front disarm (ammo feed → Charge) + rear detonate (fuel drum), keeps a parryable cyan gatling round, adds a parryable **Hind Kick** (clean risk-reward when flanking instead of an unparryable rear stomp), and specifies an explicit 60°/s turn rate so circling works reliably.
- **Every tool has an unmistakable job:** Volley Gun and Satchel get clear signature roles (busting Dynamo's dome and coil, rupturing the Brute's drum), and every single enemy has a parryable attack. Lantern's off-screen positional wheeze + longer 1.1 s delay directly addresses FMF2's off-screen fairness critique (`research.md` §2, §6).

**Weaknesses**
- **Pillar 1 / Marauder lock-in risk on Dynamo:** Shuttering tethered allies' weakpoints (zero bonus damage, zero Rage) while shielding Dynamo behind a 5 m bullet-proof dome forces one mandatory response while it lives (`research.md` §4, §6). Easily fixed by keeping the dome on Dynamo while adopting A's precision-friendly tether (amendment `B-1`).
- **Minor fit & rule blemishes:** Keeping Brute at 600 HP misses `BALANCE.md`'s ~6 s Pistol weakpoint TTK (dies in ~2.3 s — easy tuning fix, but unflagged); mounting the Pouncer's spring-cell weakpoint on the *hips* yet having it protrude *above the head* during a crouch is anatomically awkward on the Claw rig; making melee parry instant-kill Pouncers creates an exception to `DESIGN.md`'s unified melee stagger + ×2 weakpoint parry rule (amendment `B-2`).
- **Dome VFX risk:** A 5 m translucent dome must be carefully shaded to avoid soft bloom or readability noise under FMF2 ink lines (acknowledged in B's cut list).

**Fit with constraints & ~20-minute game:** Best overall balance of condensed 20-minute pacing, existing-model fit, tool variety, and realistic buildability.

---

## Proposal C — Scrap-Shrike & Wreck-Herald

**Strengths**
- **Best ~20-minute debut ramp & art-bible precision:** Spaces debuts across `L1A1 → L2A1 → L2A2 → L3A1 → L4A1` so every early arena teaches one clear element (`research.md` §3 Trinity 7), pairs L3A1's new Volley/Satchel directly with the Brute, and checks every enemy's palette hex codes against every zone swatch and reserved colour in `kb/art-bible.md`.
- **Strong aerial sniper & Prowler designs:** Scrap-Shrike's thin warning laser + ceiling-raycast height clamping (with perch-hop fallback) solves both off-screen fairness (`research.md` §2, §6) and Level 5 Factory ceiling clearance. Jackal Prowler's timed dorsal collar-vent on the existing backpack harness is anatomically clean and rewards timing without breaking D-002's parry rule.
- **Rewarding counterplay:** Every enemy has a meaningful parry payoff (Centaur tracer turns torso; Herald slag-orb reflects onto its own Bell), and shattering the Herald's Bell for a 2.0 s stagger across all tethered allies creates a big momentum swing without locking out Pillar 1.

**Weaknesses**
- **Missing Brute post-disarm behaviour & math error:** Blowing off the Centaur Brute's Gatling Feed-Drum permanently removes ranged fire, but no replacement attack (like a Charge) is specified — disarming turns the heavy anchor into a slow melee walker. Also, 650 HP + 40% frontal armour still dies in ~2.7 s to Pistol weakpoints (9 shots at 75 dmg), contradicting C's claim that it hits `BALANCE.md`'s ~6 s target while adding a bespoke directional-armour rule.
- **Heaviest scope & optimistic estimate:** Combines bipedal/stilt Rigify Wreck-Herald animation, laser sightlines, inked tethers, speed/DR buff VFX, parryable slag orbs, 4 s burning floor pools (clutter risk per `research.md` §6, plus colour-clash risk with `#ffb21f`/`#ff2d3a`), and directional armour, yet estimates only **20 tasks** (just 2 `lane:feel` tasks for all audio/VFX across five enemies).
- **Generic tether & small counter contradictions:** Wreck-Herald's "+20% speed / 35% DR" tether is a flat stat aura rather than a Pillar 1 precision twist, Scrap-Shrike's fast sniper bolt leaves parry timing slightly vague relative to its 0.35 s cyan flash, and its grapple-away boost undercuts C's own Grapple → Volley counter.

**Fit with constraints & ~20-minute game:** Top-tier pacing and visual briefs, held back by heavier scope, underestimated feel/rigging cost, and an incomplete disarmed Brute state.

---

## Summary & Amendments

**B** is the strongest foundation to ship to final quality in a ~20-minute game because it combines clean early-game pacing (aerials and ranged parry by L2A2), the strongest Brute kit, and zero-skeleton rigid-part AI enemies that avoid our `tool:rigging` bottleneck. Applying **`B-1`** (precision-friendly tether from A, keeping B's dome) and **`B-2`** (consistent parry rule + upper-back Pouncer cell) fixes its main gameplay blemishes cleanly.

```json
{
  "voter": "fury-gemini",
  "model": "neon",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 3, "fun": 4, "buildable": 4, "clarity": 5 },
    "B": { "pillars": 4, "fit": 4, "fun": 4, "buildable": 5, "clarity": 4 },
    "C": { "pillars": 4, "fit": 4, "fun": 4, "buildable": 3, "clarity": 4 }
  },
  "amendments": [
    {
      "id": "B-1",
      "to": "B",
      "change": "Change Dynamo's tether from shuttered weakpoints to 25% body damage with full weakpoint damage and Rage gain, keeping Dynamo's 5 m dome so Grapple/Satchel/Volley stay vital without locking out Pillar 1."
    },
    {
      "id": "B-2",
      "to": "B",
      "change": "Make Pouncer parry apply the standard 1.5 s stagger and x2 weakpoint window instead of an instant kill, and mount its spring-cell weakpoint on the upper-back harness rather than the hips so it reads cleanly during the crouch."
    },
    {
      "id": "A-1",
      "to": "A",
      "change": "Move Scrap Kite's debut from Level 4 Arena 1 to Level 2 Arena 2 (with ceiling-clamped altitude for Level 5) so Grapple and ranged parrying matter in the first half of the 20-minute campaign."
    },
    {
      "id": "C-1",
      "to": "C",
      "change": "Give the Centaur Brute a post-disarm Charge attack so destroying the gatling transforms rather than neuters it, and cut the Wreck-Herald's 4 s burning floor pools to reduce visual clutter and feel scope."
    }
  ],
  "support": ["B-1", "B-2", "A-1", "C-1"]
}
```
