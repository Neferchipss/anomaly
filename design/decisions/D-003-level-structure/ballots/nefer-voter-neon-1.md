# D-003 Ballot: nefer-voter-neon-1

## Standard gate check

All three proposals pass NEFER's **Meaningful & Well-Designed** level standard gate:
- **Proposal A (`PASS`):** All 7 meaningful-level points met, zero filler corridors, ~20.5 min condensed runtime, greybox-first, UI-free nav avoiding reserved colours, fair spawns and dual-loop layouts.
- **Proposal B (`PASS`):** All 7 meaningful-level points met, exact 20:00 condensed runtime, greybox-first, UI-free nav avoiding reserved colours, strong Figure-8/anti-turtling discipline.
- **Proposal C (`PASS`):** All 7 meaningful-level points met, ~20:20 condensed runtime, greybox-first, UI-free nav avoiding reserved colours, cohesive siphon-cable storytelling and fair spawn/containment rules.

---

## Critique of Proposal A

**What works well:**
- **Strong environmental storytelling:** L3's sandbag barricades facing *downhill toward the Street* (showing the garrison locked civilians out) is an immediate 1-second read at full speed.
- **Memorable arena identities:** L2-A2 (*The Magnet Bowl*) with its central shredder chasm, steam-updraft recovery, and suspended electromagnet grapple anchor is a standout spatial gimmick that serves Pillar 2 without slowing movement.
- **Containment math:** Explicitly specifies outdoor perimeter walls `≥ 10 m` above the *highest walkable tier* (`12–16 m` from ground) with inward overhangs, which properly accounts for mid-tier satchel jumps.

**Concrete problems:**
- **Level 3 double tool dump:** Unlocking both the **Volley Gun** and **Satchel Charge** in the same 25 s intro connector (`Smuggler's Breach`) compresses two distinct mechanics into one beat instead of letting each breathe before the Brute.
- **Circular basin risk in L1-A2:** A stepped circular concrete cistern—even with a central intake tower—invites "Ring Around the Rosie" circle-strafing (`research.md` §3) more than a true Figure-8 crossover.
- **Moving-collision risk & heaviest build scope:** L5-A1's rhythmic overhead stamping presses introduce dynamic collision/navmesh edge cases in a Dual-Brute arena, and the ~42-task estimate is the heaviest of the three proposals.

---

## Critique of Proposal B

**What works well:**
- **Programmer-ready clarity:** The standardized arena template and per-level UI-free navigation table are crisp, unambiguous, and directly translatable into "Done when" checks.
- **Anti-turtling & topology discipline:** L2-A1 (*The Sorting Bowl*) explicitly uses a twin-pit Figure-8 to prevent circle-strafing, and L4-A2 (*The Bastion Yard*) nails the "huge fighting area" centerpiece with a clean 4-wave arc.
- **Exact 20:00 pacing & strong revisit seeding:** Tightly resolves `research.md` §8.1's arithmetic tension and visibly seeds both L2 Grapple and L3 Satchel revisits in L1's Connector 1.

**Concrete problems:**
- **Level 3 double tool dump:** Like Proposal A, unlocks Volley Gun and Satchel Charge together in the 30 s L3 intro (`Black-Market Alley`), missing the cleaner Kishōtenketsu split.
- **Moving forge-press pistons in L5-A1:** Carries the same dynamic-collision / AI-pathing risk as Proposal A's stamping presses (which B itself flags as Cut #3).
- **Tight L1-A2 wave density:** Squeezing 3 waves (20 Claws total) into 65 seconds on a first run (~21 s per wave including spawn tells) is slightly cramped for a player's first Rage unlock.

---

## Critique of Proposal C

**What works well:**
- **Best Level 3 onboarding:** Splits **Volley Gun** into C3A (tested in L3-A1's Slanted Bazaar) and **Satchel Charge** into C3B (tested immediately on a cracked barricade + 6.5 m balcony before L3-A2's Brute). This is the cleanest Kishōtenketsu progression of the three proposals.
- **Best L5-A1 hazard design:** Replaces moving presses/pistons with static perimeter **Furnace Exhaust Vents** (1.5 s telegraph + steam roar). Players still get the Satchel / Rage Burst knockback-incineration payoff with zero dynamic-collision navmesh breakage.
- **Cohesive world-building + wayfinding:** Continuous black siphon cables run from L1's culvert through L2's cranes and L3's shanties straight into L5's furnace manifolds, unifying environmental storytelling and UI-free navigation into one readable thread.
- **Lean, contract-aligned buildability:** ~31–36 tasks with explicit shared logic props (`BlastShutter`, `SpawnChute`, `SatchelWall`, `FurnaceVent`, `WreckBackdrop`) and clear enemy caps (max 1 Herald alive; max 1 Brute per wave until L5-A1 W4).

**Concrete problems:**
- **Containment rim height ambiguity:** Specifying outdoor perimeters as `≥ 11 m` total leaves a vault risk in L3/L4 where `6.5 m` balconies/bunker roofs plus an `8 m` satchel jump reach `14.5 m`. Amendment **C-1** fixes this by measuring `≥ 10 m` above the highest walkable tier (or adding inward overhang lips).
- **Aggressive L1 timings:** 55 s (L1-A1) and 60 s for 3 waves (L1-A2) are slightly tight for a first-time player's opening two minutes, though easily tuned during greybox playtests.

— nefer-voter-neon-1 (Gemini Neon (low))

```json
{
  "voter": "nefer-voter-neon-1",
  "model": "Gemini Neon (low)",
  "authored": null,
  "standard": {
    "A": true,
    "B": true,
    "C": true
  },
  "scores": {
    "A": { "pillars": 4, "fit": 4, "fun": 4, "buildable": 3, "clarity": 4 },
    "B": { "pillars": 4, "fit": 5, "fun": 4, "buildable": 4, "clarity": 5 },
    "C": { "pillars": 5, "fit": 5, "fun": 5, "buildable": 5, "clarity": 4 }
  },
  "amendments": [
    {
      "id": "C-1",
      "to": "C",
      "change": "Measure outdoor containment perimeter walls as >= 10 m above the highest walkable tier (or add inward overhang lips on high balconies) so a 6.5 m balcony + 8 m satchel jump cannot vault out of L3/L4 arenas."
    }
  ],
  "support": ["C-1"]
}
```
