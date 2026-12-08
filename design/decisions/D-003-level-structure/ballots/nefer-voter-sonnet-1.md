# Ballot: nefer-voter-sonnet-1 (Claude Sonnet, low) — D-003 level structure

I read the brief, research and the three proposals only. All three share one skeleton: 9 arenas, a boss stage, 20–25 s connectors, the same D-001 debuts and the same kit plan. So the differences are about arena identity, story through-line, and risk.

## Critique of A (Five-Zone Asymmetric Escalation)
- **Strengths:** The strongest hazard-based identities: Magnet Bowl (shredder chasm + steam updraft), derailed tram toll, stamping presses. The wreck's scale is staged well, with mooring chains in L4 as the story payoff. The Conn 3A overlook, where you watch the Brute smash the gate before dropping in, is a good survey-before-lock beat.
- **Problems:** Heaviest build (~42 tasks, ~25% above B and C) for the same 20.5 min. The wreck backdrop is the only wreck-linked prop through L1–L3 (cables appear, but the through-line is thinner than C's). The L2-A2 pit penalty (25 HP plus a launch) is a punishing hazard and should be tuned, not just stated. L5 boss budget is "3–4 min, 20:30+", so the total can drift past 20.5.
- **Standard gate:** passes. All 7 meaningful points and the well-designed checks are covered.

## Critique of B (Wreck-Axis Campaign)
- **Strengths:** Most explicit arena identities tied to the wreck itself (L2 Sky-Rib Yard with wreck ribs as grapple anchors, L1 tanker bridge). It has an exact 20:00 sum and a very programmer-ready template table, including pickup counts per tier. L4 gets an iconic overwatch vista over the Bastion Yard.
- **Problems:** The wreck angular sizes (15° → 70° → 100°) are claims without a camera test. L5 has only one regular arena before the boss, so tool mastery feels thinner than L4. The L4 optional Armory Vault is a whole extra bonus arena. L1 has three secrets crammed into a 3-minute level, including two revisit secrets in the connector.
- **Standard gate:** passes.

## Critique of C (Asymmetric Escalation, siphon-cable through-line)
- **Strengths:** The best story cohesion. Siphon cables run L1→L5 and converge on the furnace core, so the final level re-reads everything seen earlier (strongest answer to "journey points at the wreck" and to meaningful secrets/lore). Splitting Volley and Satchel across two L3 connectors gives each tool a clean "Ki" beat before the Brute. Every arena has a named hero landmark. Cheapest build (~31–36 tasks), with a reused-prop list (`BlastShutter`, `SpawnChute`, `SatchelWall`, `WreckBackdrop`) that is specific enough to write tasks from.
- **Problems:** L5-A1 stacks 4 waves with 2 Brutes + Herald + clamped Kites in 100 s; it is dense and risks breaking the 20-min budget. L1-A1 at 55 s is very short to teach weakpoints. The two optional Overclock Breach trials are scope risk (they are marked cuttable).
- **Standard gate:** passes.

## Ranking
C > B > A. C wins on story through-line and cost; B is the cleanest spec; A has the best hazards but costs the most.

```json
{
  "voter": "nefer-voter-sonnet-1",
  "model": "sonnet",
  "authored": null,
  "standard": { "A": true, "B": true, "C": true },
  "scores": {
    "A": { "pillars": 4, "fit": 4, "buildable": 3, "clarity": 4, "fun": 4 },
    "B": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 5, "fun": 4 },
    "C": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 4, "fun": 5 }
  },
  "amendments": [
    { "id": "C-1", "to": "C", "change": "Cap L5-A1 Furnace Foundry at 3 waves (second Brute joins in Wave 3 with the Herald), to keep the arena near 100 s and the run near 20 min" },
    { "id": "C-2", "to": "C", "change": "Lengthen L1-A1 Dry Cistern from 55 s to 65 s (add 1 Claw to Wave 2) so weakpoint teaching has room" }
  ],
  "support": ["C-1", "C-2"]
}
```

— nefer-voter-sonnet-1 (Claude Sonnet (low))
