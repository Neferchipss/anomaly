# D-003 Ballot — nefer-voter-neon-3

## Standard gate check

All three proposals (**A**, **B**, **C**) **PASS** NEFER's Meaningful & Well-Designed Level Standard:
- Every space has a clear teaching/testing/story/breather job with zero filler corridors.
- Every level delivers 2–3 in-motion environmental storytelling vignettes with no text-log stops.
- The colossal wreck scales continuously from horizon to interior across all five moodboard zones in exact order, solving `kb/art-bible.md`'s 40–180 m distance-fog tension via a fog-exempt backdrop proxy.
- Every arena has a distinct, non-swappable spatial identity, Figure-8 or dual-ring movement loops (`>=2` routes, zero dead-end corners), cover-as-maneuver (`1.1 m` / `2.2 m`), UI-free navigation avoiding all four reserved gameplay colours, fair out-of-sight spawns with tells, risk/reward pickups, revisit secrets, greybox-first gating, and a condensed ~20-minute runtime.

---

## Critique of Proposal A

**Strengths**
- **Strongest world-story arc:** Flight (L1) → greedy scavenging (L2) → garrison locking out civilians with downhill barricades (L3) → snapped containment chains (L4) → assembly lines waking up (L5) reads cleanly at `10.5 m/s`.
- **Memorable arena identities & containment math:** The Magnet Bowl (L2-A2) and Crossroad Toll (L3-A2) are immediately distinctive, and measuring outdoor containment walls as `>= 10 m` above the *highest walkable tier* (with inward overhangs) properly prevents satchel-jump escapes from mid-tier ledges.
- **Clear pacing curve:** Explicit `1–10` intensity ratings on every arena and connector make the accordion tension/breather rhythm easy to verify.

**Weaknesses**
- **Crowded Level 3 tool onboarding:** Unlocking both the **Volley Gun** and **Satchel Charge** in a single 25-second intro connector (`Smuggler's Breach`) compresses a new weapon and a new movement/knockback explosive into one beat instead of giving each its own *Kishōtenketsu* "Ki" room.
- **Higher build/physics risk (~42 tasks):** Moving stamping presses in L5-A1 introduce dynamic collision against AI `NavigationMesh` pathing (which A itself flags as a top risk), and the Magnet Bowl's custom steam-updraft recovery adds another one-off hazard script.

---

## Critique of Proposal B

**Strengths**
- **Disciplined 20:00 budget & containment:** Hits `20:00` cleanly (`2:55 + 3:30 + 4:00 + 4:15 + 5:20`), pairs survey-drop entries (`4–6 m`, no entry grapple, angled overhang lip in L3+) with `>= 12 m` walls above the highest launch floor, and keeps total build cost lean (~33 tasks).
- **Standout environmental storytelling:** L4's heavy artillery turrets aimed *at* the wreck with their concrete backs blasted *inward* is an instant 1-second environmental read.

**Weaknesses**
- **Same Level 3 dual-tool cramming:** Unlocks Volley Gun and Satchel Charge together in one 30-second intro (`Black-Market Alley`).
- **Over-compressed L1-A2 & overcrowded L5-A1:** Running 3 waves (20 Claws total) in 65 seconds in L1-A2 (`The Tanker Ditch`) is unrealistically tight for a first-run player's Rage debut and will likely push runtime past budget. In L5-A1 (`The Piston Foundry`), stacking a bottomless central chasm, two moving forge-press pistons, ceiling-clamped Kites, and 2 Brutes risks both visual clutter and dynamic-collision AI navmesh bugs.

---

## Critique of Proposal C

**Strengths**
- **Best tool-onboarding cadence:** The only proposal that splits Level 3's two unlocks across **C3A (Volley Gun)** and **C3B (Satchel Charge)**, giving each tool a dedicated safe "Ki" beat and arena test before L3-A2's Brute exam.
- **Smartest L5 hazard & lowest build risk (~31–36 tasks):** Replacing moving stamping presses/pistons with static perimeter **Furnace Exhaust Vents** (1.5 s shutter-slam + steam-roar tell; satchel/Rage Burst knockback incinerates enemies) delivers an equally memorable industrial knockback gimmick with zero dynamic collision blocking AI pathing.
- **Most programmer-ready specification:** The Standardized Arena Template (§3) gives directly testable "Done when" rules (`Area3D` landing-zone trigger, `0.7 s` `SpawnChute` tell, hard enemy caps, exact pickup counts, shared logic props `BlastShutter`/`SatchelWall`/`FurnaceVent`, and L1 Vertical Slice proving Kit 1 early).
- **Cohesive storytelling + wayfinding:** The continuous black **siphon cables** running from L1 → L5 into the Factory furnace manifolds double as both environmental storytelling and urban-planning wayfinding (*path + edge*) without touching any reserved gameplay colour.

**Weaknesses**
- **Outdoor containment height loophole:** Specifying outdoor perimeters as `>= 11 m` high (measured from ground floor) allows an `8 m` satchel blast-jump from a `6 m` rooftop or bunker roof (L3-A1, L4-A2) to reach `14 m` and vault out of a locked arena. Easily fixed via Amendment `C-1`.
- **Tight L1-A2 timing:** 3 waves in 60 s in L1-A2 (`The Windmill Basin`) may run ~15–20 s longer on a first run, though the `20:20` total has enough slack to stay inside the ~20-minute target.

---

## Ballot

```json
{
  "voter": "nefer-voter-neon-3",
  "model": "Gemini Neon (low)",
  "authored": null,
  "standard": {
    "A": true,
    "B": true,
    "C": true
  },
  "scores": {
    "A": { "pillars": 5, "fit": 5, "fun": 4, "buildable": 4, "clarity": 4 },
    "B": { "pillars": 4, "fit": 5, "fun": 4, "buildable": 4, "clarity": 4 },
    "C": { "pillars": 5, "fit": 4, "fun": 5, "buildable": 5, "clarity": 5 }
  },
  "amendments": [
    {
      "id": "C-1",
      "to": "C",
      "change": "Measure outdoor arena containment walls as >= 10 m above the highest walkable tier (with inward overhang lips where needed) rather than >= 11 m from the ground floor, so an 8 m satchel jump from a 6 m rooftop or bunker cannot vault out of a locked arena."
    }
  ],
  "support": ["C-1"]
}
```

— nefer-voter-neon-3 (Gemini Neon (low))
