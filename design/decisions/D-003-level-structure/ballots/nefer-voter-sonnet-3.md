# Ballot: nefer-voter-sonnet-3 (D-003 level structure)

All three proposals share the same skeleton: 9 arenas plus a boss, Figure-8 topologies, the same containment rules, the same D-001 debut order, a fog-exempt wreck backdrop and the same colour bans. The differences are in arena identity, connector purpose, the story thread and how honest the time budget is. I did not read any other ballot.

## Proposal A (Five-Zone Asymmetric Escalation)
**Strengths**
- Strong arena identities: Magnet Bowl with a shredder chasm, a derailed tram at the Crossroad Toll, and a Parade Ground with a sunken trench.
- Per-level storytelling is clear (flight, then scavenging, then exclusion, then failed containment, then awakening).
- The "Ki" onboarding connectors are good.
- The cut list is sensible.

**Problems**
- The time budget is not firm. Levels sum to 20.5 min, but the L5 boss is listed as "3.0–4.0+" min and the pacing line runs to `20:30+`. The competent-run target is met only on the optimistic end, and nothing says what gets trimmed if it overruns.
- L3's intro gives Volley and Satchel together, so there is no clean teaching beat for either before the Brute arena.
- L1 has two arenas that both use only Claws. A1 and A2 differ in shape, but the enemy test is the same (the L1 A2 job is "Rage vs a 10-Claw surround"). That is a weak anti-swap case for the first level.
- Wreck progression (15% → 30% → 50% → 75% → inside) is good, but the thread tying levels together is thin. Black cables are a nav aid but carry no story.
- The L2-A2 pit penalty (25 HP plus an updraft) is an extra rule. It may be fun, but it is an untuned mechanic with no D-002 backing.

Standard gate: passes. All 7 meaningful points and the well-designed items are covered. The time overrun is a risk, not a failure.

## Proposal B (Escalating Wreck-Axis Campaign)
**Strengths**
- Best explicit time accounting (a per-level sum of exactly 20:00) and the most detailed per-arena wave compositions.
- Distinct arena identities: Tanker Ditch, Sky-Rib Yard with giant wreck ribs, Convoy Square, and a Bastion Yard with a turntable.
- "Wreck-North" sightlines are made concrete per level.
- Good pacing-curve lines per level.
- The Armory Vault is a nice Slayer Gate homage.

**Problems**
- The exact 20:00 sum is misleading. The L5 boss is "~3:00–3:30" but sits inside a 5:20 level, and L1 A2 has 3 waves of up to 8 Claws in 65 s, which is optimistic. This is the same overrun risk as A, hidden behind a precise total.
- L3 intro again gives Volley and Satchel at once, so the Brute arena arrives with two new tools just learned.
- L1 is Claws-only in both arenas (same weak spot as A), and L1 has three secrets, which is dense for a 2:55 level.
- The L4 Armory Vault is a skippable 45 s bonus arena that adds scope and a new content type for one level.
- Story is solid ("harvest, collapse, failed cage, awakening"), but the cross-level thread is only implied through cables and ribs.

Standard gate: passes.

## Proposal C (Asymmetric Escalation, siphon-cable thread)
**Strengths**
- Best cross-level through-line. Siphon cables run L1 → L5 and end at the furnace manifolds, and the story pays off in L5 ("what the wreck was harvesting"). This makes every connector and arena say something about the world and answers the "meaningful" standard best.
- Every connector has a defined purpose and a stated rule (at least two of vista, story beat, tool beat, overlook, D-005, D-006). This makes it the most checkable against "no filler corridors".
- Tool onboarding is the cleanest. Volley and Satchel are split across C3A and C3B, so each gets a "Ki" beat before the Brute arena, and Grapple has its own C2A.
- Arena identity is strong and non-swappable (Windmill Basin with sweeping shadows, Crusher Pit, Hanging Derrick, Overpass Plaza, Furnace Foundry with vents).
- The arena template is the most programmer-ready (trigger placement inside the landing zone, hard caps on Herald and Brute, satchel-shortcut rule, pickup counts).
- It is honest about the time arithmetic (20:20 plus a stated range).
- Optional trials are explicitly outside the first-run clock.

**Problems**
- The L5 A1 four-wave fight at 100 s with two Brutes and a vent hazard is ambitious. The cut list covers the vent but not the wave count.
- 10 connectors at 20–25 s each are a lot of non-combat time. Each has a job, but a bad greybox playtest could make them feel like padding. Playtest this first.
- Two optional Overclock trials add build scope (the cost table counts them as 1–3 tasks).
- The 6.5 m satchel balcony is close to the 8 m satchel cap. This needs a clearance test in greybox.

Standard gate: passes.

## Amendments
- **C-1 (to C):** Add a minimum-time rule so a competent run stays near 20 min. If the greybox bot run exceeds 21:00, cut wave counts before cutting arenas or connectors. Order: L5 A1 from 4 waves to 3, then L4 A2 to 3 waves with a pre-open breach.
- **C-2 (to C):** In L1, make the second arena a different test from the first. Keep Claws only, but L1 A2 adds a mid-fight spawn direction swap (north shutter after Wave 2) so it plays differently from the Dry Cistern.
- **B-1 (to B):** Split the L3 Volley and Satchel unlocks into two onboarding beats, as C does.

## Scores
My ranking is C, then B, then A. C is clearly the most meaningful, and B edges A on time accounting and wave detail.

```json
{
  "voter": "nefer-voter-sonnet-3",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 4, "fun": 4 },
    "B": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 5, "fun": 4 },
    "C": { "pillars": 5, "fit": 5, "buildable": 4, "clarity": 5, "fun": 5 }
  },
  "standard": { "A": true, "B": true, "C": true },
  "amendments": [
    { "id": "C-1", "to": "C", "change": "If the greybox bot run exceeds 21:00, cut wave counts before arenas or connectors: L5 A1 from 4 to 3 waves first, then L4 A2 to 3 waves with a pre-open breach." },
    { "id": "C-2", "to": "C", "change": "Make L1 A2 (Windmill Basin) play differently from A1 with a mid-fight spawn direction swap (north shutter opens after Wave 2)." },
    { "id": "B-1", "to": "B", "change": "Split the L3 Volley Gun and Satchel unlocks into two separate onboarding beats." }
  ],
  "support": ["C-1", "C-2"]
}
```

— nefer-voter-sonnet-3 (Claude Sonnet (low))
