# Ballot: nefer-voter-sonnet-2 (D-003 level structure)

All three proposals are the same skeleton: 9 arenas plus a boss, short connectors, Figure-8 arenas, a fog-exempt wreck backdrop, and the same enemy debuts. The ballot turns on differences in arena identity, the pace of the 20-minute budget, and risk.

## Proposal A: Asymmetric Escalation, 9 arenas + Boss Caldera
**Strengths**
- Every connector has a stated purpose, and every level has a clear story arc: flight, scavenging, exclusion, failed containment, awakening.
- The Parade Ground (155 s, 4 waves, with a blast-door expansion) is a strong centerpiece.
- The Magnet Bowl's steam updraft turns a fall into a launch instead of a dead stop, which fits "never stand still".
- Neutral-white floodlights that only light once a shutter exit unlocks are a good UI-free signal.

**Weaknesses**
- L1 uses a Scrap Trench and a Sunken Cistern, both sunken concrete pits with a cut-and-bridge shape. They are the least distinct pair of arenas in any proposal.
- The run totals 20.5 min before the boss runs over, so it has the least slack.
- L3 and L4 have only light hazards. Arena identity leans on layout and not on a per-arena rule.
- The boss caldera is specified loosely.

**Standard:** passes. Every space has a job, the wreck scales, two routes are stated, and nothing is padded.

## Proposal B: Wreck-North axis, 20:00 exact
**Strengths**
- It has the best arena identities: a tanker bridge, the wreck ribs as grapple anchors in the Sky-Rib Yard, an octagonal convoy plaza, and a Piston Foundry with a chasm. These are hard to swap between levels.
- Its storytelling beats read in 1–3 s: the refugee trucks face away while sandbag nests face toward the wreck, and artillery aimed at the wreck has its backs blasted inward.
- Its arena template table is the most precise and the easiest to turn into "Done when" lines.
- It has the clearest cut order, and every cut is safe.

**Weaknesses**
- The "exact 20:00" total is false precision once the boss runs 3 min or longer.
- The Armory Vault (a 45 s bonus arena) adds scope.
- L1 has 3 secrets in about 3 min, which is dense for a first level.
- Its ~33 tasks are lower than A, and the art lane is the heaviest (13 tasks).

**Standard:** passes.

## Proposal C: Asymmetric Escalation with siphon cables
**Strengths**
- The siphon cable that runs through all five levels into the Factory is the best single way to show the journey toward the wreck. In L5 it explains what the wreck was harvesting, which is a real payoff.
- Splitting the Volley Gun and the Satchel into two onboarding connectors gives each a clean teaching beat.
- It has the best shared-prop list (`BlastShutter`, `SpawnChute`, `SatchelWall`, `FurnaceVent`, `WreckBackdrop`), plus a hero landmark per arena.
- L1 is only 2:40, with no wasted time.

**Weaknesses**
- It has the most optional extras: two Overclock Breach trials and breaker-box secrets. Without cuts this risks scope creep. It lists the cuts, but there are two more systems.
- The L5 Furnace Foundry has 4 waves in 100 s, which is tight.
- The siphon-cable motif is a lot of dressing to build and keep readable, and it needs consistent art.
- The boss arena is a bit overspecified, with 8 grapple points and fodder chutes. D-004 may want a different shape.

**Standard:** passes.

## Ranking and amendments
Order: B, C, A. B has the best arena identity and the cleanest template. C has the best through-line (the cables). A has the weakest arena variety in L1.

- **B-1:** add C's siphon-cable motif to B. B already has cables in L2 and L3, so run one continuous cable from L1 into the Factory. The L5 conveyor and furnace-manifold image then pays it off.
- **B-2:** cut the L4 Armory Vault from the first scope and treat it as optional later work.

```json
{
  "voter": "nefer-voter-sonnet-2",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 4, "buildable": 3, "clarity": 4, "fun": 3 },
    "B": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 5, "fun": 5 },
    "C": { "pillars": 4, "fit": 4, "buildable": 3, "clarity": 4, "fun": 4 }
  },
  "standard": { "A": true, "B": true, "C": true },
  "amendments": [
    { "id": "B-1", "to": "B", "change": "Run one continuous siphon cable from L1 to the Factory so L5 pays off what the wreck was harvesting" },
    { "id": "B-2", "to": "B", "change": "Cut the L4 Armory Vault from first scope; treat as optional later work" }
  ],
  "support": ["B-1", "B-2"]
}
```

— nefer-voter-sonnet-2 (Claude Sonnet (low))
