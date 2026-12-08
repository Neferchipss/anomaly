# D-003 Ballot — nefer-voter-neon-2 (Gemini Neon (low))

## Standard Gate Evaluation

All three proposals meet every point of NEFER's **Meaningful** standard (every space has a job, in-motion environmental storytelling, continuous wreck sightline progression, unswappable arena identities, mechanics-first layouts, UI-free navigation avoiding reserved colours, meaningful first-run and revisit secrets) and **Well-Designed** standard (≥2 routes, zero dead-end corners, out-of-sight spawns with tells, rim/perch pickups, breathers, greybox-first, ~20 min condensed runtime with no filler):

- **Proposal A:** `standard: true`
- **Proposal B:** `standard: true`
- **Proposal C:** `standard: true`

---

## Critiques

### Proposal A — Five-Zone Asymmetric Escalation (9 Signature Arenas + Boss Caldera)
**Strengths:**
- **Standout arena identity in L2-A2 (The Magnet Bowl):** The central shredder chasm with a 25 HP + steam-updraft recovery for the player and instant death for knocked-in enemies is a memorable, mechanics-driven gimmick that rewards Satchel/Rage Burst knockback without punishing player mobility.
- **Explicit high-mobility containment math:** Specifying perimeter walls `≥ 10 m` *above the highest walkable tier* plus inward scrap overhangs directly solves the `research.md` §8.5 edge case where an `8 m` satchel jump off a mid-tier catwalk could vault a ground-measured wall.
- **Cohesive environmental storytelling:** The five-beat progression (exodus → scavenging → garrison locking out civilians → snapped mooring chains → assembly lines inside the wreck) reads cleanly at `10.5 m/s` without text logs.

**Concrete problems:**
- **Compressed L3 tool onboarding:** Unlocking both the **Volley Gun** and **Satchel Charge** together in a single 25 s intro connector (`Smuggler's Breach`) forces the player to absorb two major mechanics at once before L3-A1.
- **Moving-collision AI risk in L5-A1:** Rhythmic overhead stamping presses introduce dynamic moving collision volumes into an active NavMesh arena with Dual Brutes and Heralds—high risk of AI pathing bugs or unfair crush deaths (acknowledged in Risks/Cut #3).
- **Highest build cost (~42 tasks):** Significantly heavier than B (~33) and C (~31–36), driven by extra bespoke hazard scripts (steam updraft, moving presses) and additional art passes.

### Proposal B — Escalating Wreck-Axis Campaign (9 Unswappable Arenas + Boss Crucible)
**Strengths:**
- **Tightest runtime arithmetic and landmark framing:** Hits `20:00` cleanly (`2:55 + 3:30 + 4:00 + 4:15 + 5:20`) and defines explicit angular FOV targets for the Wreck-North axis (`15° → 28° → 45° → 70° → 100%`), giving `lane:levels` and `lane:art` measurable staging targets.
- **Strong UI-free navigation & containment spec:** The per-level spatial guide table is immediately actionable, and combining `4–6 m` survey-drop entries, L3+ angled overhang lips, and `≥ 12 m` rims above the highest launch floor prevents containment leaks.
- **Grounded storytelling & lean scope (~33 tasks):** Details like L4 artillery turrets aimed *at* the wreck with their concrete backs blasted inward communicate the world's history in 1–2 seconds; the cut order is disciplined and preserves the Level Standard.

**Concrete problems:**
- **Same L3 double-tool bottleneck as A:** Both Volley Gun and Satchel Charge unlock together in the 30 s `Black-Market Alley` intro, losing the chance to give each tool its own focused Kishōtenketsu beat.
- **Moving forge-press pistons in L5-A1:** Although pushed to outer bays (safer than A's central presses), moving crusher geometry still adds avoidable dynamic-collision and AI-navigation complexity compared to static timed hazards.
- **Slightly less explicit encounter/prop wiring:** Compared to C, B leaves enemy concurrency caps and reusable prop signal hooks (`BlastShutter`, `SpawnChute`, `SatchelWall`) less explicitly enumerated for programmer "Done when" checks.

### Proposal C — Asymmetric Escalation (9 Distinct Arenas + Boss Stage on a Tight 20-Minute Arc)
**Strengths:**
- **Best tool-onboarding curve (L3 split):** Splitting Level 3's unlocks into **C3A (Volley Gun)** → L3-A1 (CQB street brawl) → **C3B (Satchel Charge)** → L3-A2 (Brute + broken overpass blast-jump exam) gives every single tool in the game its own dedicated Kishōtenketsu beat.
- **Smartest L5-A1 hazard design:** Replacing moving crushers with static perimeter **Furnace Exhaust Vents** (1.5 s shutter + steam roar tell; instant incineration for enemies knocked in via Satchel/Rage Burst) delivers the same room-as-character payoff with zero dynamic NavMesh/collision risk and zero movement-slowing penalties.
- **Unified navigation + storytelling thread:** Running the matte-black **siphon-cable network** continuously from L1's severed culvert conduit through L2's yard, L3's shanties, and L4's cordon into L5's furnace manifolds merges macro-wayfinding and environmental storytelling into one readable visual system.
- **Highest programmer clarity & lowest build risk (~31–36 tasks):** Explicitly defines enemy concurrency caps (`max 1 Herald`, `max 1 Brute` except L5-A1 Wave 4), `Area3D` landing-zone trigger placement, `0.7 s` `SpawnChute` tells, and exact reusable logic props (`BlastShutter`, `SatchelWall`, `FurnaceVent`, `WreckBackdrop`).

**Concrete problems:**
- **Containment wall height ambiguity:** Specifying outdoor perimeters as `≥ 11 m` high (without stating "above the highest walkable tier") leaves a containment gap in arenas with `6.5 m` rooftops/balconies (L3-A1, L3-A2, L4-A2), where an `8 m` satchel blast-jump could clear an `11 m` ground-measured wall. Addressed in amendment `C-1`.
- **Brisk L1 arena durations (`55 s` / `60 s`):** Slightly tight for onboarding new players, though easily adjusted during greybox playtesting within the 20-minute budget.

---

## Ballot

```json
{
  "voter": "nefer-voter-neon-2",
  "model": "Gemini Neon (low)",
  "authored": null,
  "standard": {
    "A": true,
    "B": true,
    "C": true
  },
  "scores": {
    "A": { "pillars": 4, "fit": 5, "fun": 4, "buildable": 3, "clarity": 4 },
    "B": { "pillars": 4, "fit": 5, "fun": 4, "buildable": 4, "clarity": 4 },
    "C": { "pillars": 5, "fit": 5, "fun": 5, "buildable": 5, "clarity": 5 }
  },
  "amendments": [
    {
      "id": "C-1",
      "to": "C",
      "change": "Measure outdoor containment perimeter height as >= 10 m above the highest walkable tier (with inward overhang lips from Level 3 onward), rather than >= 11 m from ground floor, so 8 m satchel blast-jumps from 6.5 m balconies cannot vault out of locked arenas."
    }
  ],
  "support": ["C-1"]
}
```

— nefer-voter-neon-2 (Gemini Neon (low))
