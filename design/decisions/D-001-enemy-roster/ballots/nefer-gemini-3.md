# D-001 Ballot: nefer-gemini-3

Voter: **nefer-gemini-3** (`neon`) · Decision: [brief.md](../brief.md) · Research: [research.md](../research.md)

All three proposals independently converged on the same core structural solution for the two AI-made slots—an aerial ranged threat with a crash-detonating underside core and a tall backline tether-buffer—plus a Jackal Claw variant countered by Level 2 Parry + Pistol (fixing the `research.md` §3 Volley Gun unlock mismatch) and a dual-weakpoint Centaur Brute (front disarm + rear detonate). The decision therefore comes down to **20-minute debut pacing**, **Pillar 1 alignment on the support enemy**, **buildability for this swarm's art/rigging constraints**, and **implementation clarity**.

---

## Proposal A — Scrap Kite & Herald

**Strengths**
- **Best Pillar 1 mechanic on the support enemy:** The Herald's cable rule (25% body/blast damage, **100% weakpoint damage**) makes precision the way *through* a buff rather than turning weakpoints off. That gives the player two legitimate answers—snipe weakpoints through the cable, or grapple/dive the Herald—avoiding the single-answer rigidity criticised in DOOM Eternal (`research.md` §4).
- **Best Brute math and edge-case design:** The only proposal that checks `design/BALANCE.md`'s Brute Pistol TTK target (~6 s weakpoint / ≥15 s body) by raising HP to ~1200, explicitly keeps destroyed weakpoint stumps active at ×2.5 so the late fight does not become a body-shot slog, and turns a disarmed Brute's wall-impact Charge into a 2 s rear-tank opening.
- **Clean parry identity and art-bible attention:** Reserving ranged projectile parry solely for the Scrap Kite's harpoon avoids overlap with the Brute; flagging the Jackal concept's gold studs to be dulled so they never read as amber weakpoints (`kb/art-bible.md`) is a sharp fit catch.

**Weaknesses**
- **20-minute pacing bottleneck:** Keeping `DESIGN.md`'s `1, 2, 3, 4, 4` debut schedule leaves Levels 1 and 2 (~6.5 min, over a third of the campaign) purely melee-only, gives Level 2's new Grapple no aerial combat target for two full levels, and compresses both AI-made enemies (Kite and Herald) into Level 4 instead of following Mike Stout's one-new-thing-at-a-time ramp (`research.md` §3).
- **Jackal Pouncer drops the head weakpoint:** Moving the weakpoint *exclusively* to the rear pressure bottles breaks Level 1's "Jackal mask = weakpoint" habit and risks front-on occlusion during a head-on pounce.
- **Kite off-screen exploit and interior height:** A blanket "nothing starts an attack from off-screen" rule lets players neutralise a flying Kite simply by not looking up, and the 6–12 m orbit does not account for Level 5 Factory ceiling height.
- **Rigging and spec gaps:** Herald's reverse-knee piston stilts still require custom bipedal walk animation (higher build risk than a wheeled base), and the proposal omits concrete attack damages, enemy movement/turn speeds, and projectile speeds.

**Fit with NEFER's constraints & ~20-minute game:** Faithful to existing sculpts, comic readability, and `BALANCE.md`, but the Level 4 double-debut hurts the condensed ~20-minute cadence (fixable via amendment `A-1`).

---

## Proposal B — Lantern & Dynamo

**Strengths**
- **Best buildability for this team's tools and schedule:** Designing *both* AI-made enemies with **no walking legs** (floating cowl/fan/shutter Lantern + single-tyre rolling Dynamo with one prod arm) eliminates organic skinning, leg cycles, and `tool:rigging` bottlenecks (`swarm/lanes/art.md`). Preset air positions on the Lantern also prevent flight-pathing and ceiling-clipping bugs in Level 5.
- **Best 20-minute debut pacing:** `L1A1 Claw → L2A1 Pouncer → L2A2 Lantern → L3A2 Brute → L4A1 Dynamo` (~0, 3, 5, 8.5, 10.5 min). Ends the melee-only opening at ~5 min, immediately gives Level 2's Grapple a vertical job, gives Level 3 Arena 1 room to introduce Volley Gun + Satchel before the Brute arrives in Arena 2, and teaches Dynamo alone before the Level 4 climax.
- **Sharpest Pouncer, Brute, and off-screen fairness rules:** Keeps the Pouncer's head weakpoint while adding a timed crouch spring-cell cancel (`research.md` §4); handles off-screen Lanterns via positional wheeze + extended 1.1 s wind-up instead of disabling off-screen attacks; gives the Brute a slow 60°/s turn rate, parryable hind kick, and post-disarm Charge.
- **Best programmer clarity:** Supplies concrete speeds, turn rates, damages, radii, part HPs, token caps ("at most 3 attack at once", "only 1 leap in air", "never more than 1 Dynamo"), and explicit D-002 contract notes—ready to translate directly into `tuning.tres` and "Done when" checks.

**Weaknesses**
- **Dynamo's "weakpoints shuttered + 5 m bullet dome" clashes with Pillar 1:** Disabling weakpoints and Rage gain on tethered allies temporarily suspends "Precision pays" rather than rewarding it, and pairing that with a bullet-blocking dome forces one mandatory response (enter dome or throw a satchel), risking DOOM Eternal's restrictive-counter criticism (`research.md` §4, §6). A 5 m translucent sphere can also muddy FMF2 comic outlines in dense waves. (Both are cleanly addressed by amendment `B-1`, and B's own cut list drops the dome if needed.)
- **Brute HP math and post-break stumps:** Keeping the draft's 600 HP dies in ~2.7 s of Pistol weakpoint fire (~7.7 s body), well under `BALANCE.md`'s ~6 s / ≥15 s targets, and it does not state whether destroyed Brute weakpoint stumps stay active at ×2.5 once HP is scaled up (addressed by `B-2`).
- **Minor overlaps & D-002 edge cases:** Ranged projectile parry appears on both Lantern and Brute; Pouncer instant-kill parry needs D-002 confirmation that it still pays weakpoint-kill Rage/drops; Lantern preset air points require a small `lane:levels` marker contract.

**Fit with NEFER's constraints & ~20-minute game:** Strongest overall fit—uses existing sculpts and modular Jackal parts faithfully, paces all five types cleanly across 20 minutes, and is the most realistically buildable to final comic quality.

---

## Proposal C — Scrap-Shrike & Wreck-Herald

**Strengths**
- **Best aerial sniper fairness:** The Scrap-Shrike's thin warning laser crossing the player's view (1.3 s total tell) directly solves *Forgive Me Father 2*'s unseen-sniper complaint (`research.md` §6), pairs with explicit ceiling-height clamping for Level 5, and debuts cleanly in Level 2 Arena 2 right after Grapple.
- **Strong art briefs and pacing:** Both AI briefs check every zone swatch in `kb/art-bible.md` with clear 20 m silhouette contrast, and debuts (`L1A1 → L2A1 → L2A2 → L3A1 → L4A1`) keep the ~20-minute campaign moving.
- **High-impact Herald weakpoint payoff:** Shattering the Resonance Bell triggers a 2.0 s Feedback Pulse staggering all tethered allies without disabling weakpoints beforehand; also the only proposal to give Fodder B a close-range backup swipe (`Quick Rake`).

**Weaknesses**
- **Critical Brute design hole and TTK mismatch:** Destroying the Brute's Gatling Feed-Drum permanently removes ranged fire, yet Proposal C gives the Brute **no Charge or melee gap-closer**—turning a disarmed Brute into a slow-walking non-threat with only a 4 m stomp. Its ~650 HP + 40% frontal armour hits ~15 s body TTK, but Pistol weakpoints kill it in ~2.9 s (half of `BALANCE.md`'s ~6 s target despite claiming to meet it).
- **Wreck-Herald bloat, stacking ambiguity, and counter contradiction:** Stacking a 3-target speed+DR tether, lobbed parryable mortar, 4 s burning floor pools, sub-pool Bell, 2 s AoE ally stagger, and panicked post-break state onto one enemy risks FMF2 visual/cognitive overload (`research.md` §6). Allowing up to **2 Heralds alive** without stating whether tethers stack or link each other leaves a balance gap, and leaving the 120 HP Bell fully exposed in the open lets two safe Pistol shots (0.67 s) shatter it from 20 m away—undermining its claim to force a Grapple-Volley dive.
- **Prowler hidden weakpoint vs. brief constraint:** Tucking the Dorsal Collar-Vent behind the brow-guard while circling means the Prowler has no exposed weakpoint outside its crouch/leap/stagger windows—tense with the brief's "Every enemy has exposed weakpoints" rule and Level 1's mask-aim habit.
- **Optimistic build cost & interaction friction:** Estimating ~20 tasks total (~3 art tasks for Brute colour + hero manual retopo + UniRig + anims, and 5 tasks for all 5 enemy AIs) undercounts real effort compared to A/B; the Shrike boost-repositioning when grappled near conflicts with its own Grapple-to-Volley counter, and parrying a fast sniper bolt off a 0.35 s pre-fire flash is harder to read across distances than a visible slow projectile.

**Fit with NEFER's constraints & ~20-minute game:** Strong pacing and visual briefs, but held back by the missing post-disarm Brute behaviour, Herald mechanical overload, and tucked Prowler weakpoint.

---

## Ballot

```json
{
  "voter": "nefer-gemini-3",
  "model": "neon",
  "authored": null,
  "scores": {
    "A": { "pillars": 5, "fit": 3, "fun": 4, "buildable": 4, "clarity": 3 },
    "B": { "pillars": 4, "fit": 4, "fun": 4, "buildable": 5, "clarity": 5 },
    "C": { "pillars": 4, "fit": 4, "fun": 3, "buildable": 3, "clarity": 3 }
  },
  "amendments": [
    {
      "id": "B-1",
      "to": "B",
      "change": "Change Dynamo's tether so tethered enemies take ~25% body/blast damage (with a dull armour hit sound) while weakpoints still deal full damage and build Rage, rewarding Pillar 1 precision instead of turning weakpoints off."
    },
    {
      "id": "B-2",
      "to": "B",
      "change": "Raise Brute starting HP from ~600 toward ~1200 to match BALANCE.md's ~6 s weakpoint / >=15 s body Pistol TTK, and keep destroyed Brute weakpoint stumps active at x2.5."
    },
    {
      "id": "A-1",
      "to": "A",
      "change": "Move Scrap Kite's debut from Level 4 Arena 1 to Level 2 Arena 2 with ceiling-height clamping for Level 5 and a positional audio + extended wind-up off-screen rule so Level 2's Grapple has an immediate aerial target."
    }
  ],
  "support": ["B-1", "B-2", "A-1"]
}
```
