# D-005 Ballot — nefer-voter-neon-2

## Proposal A: three pillar columns, verb-triggered nodes, one either/or capstone each

**Strengths**
- **Pillar discipline:** Almost every node is verb-triggered (weakpoint hit/kill, parry, grapple/blast jump, Rage) with zero flat damage, zero flat health, and zero tax nodes (no parry-window or base-speed upgrades).
- **D-002 & balance compliance:** Respects every D-002 guard (no Rage gain/extension while active, shared 15 s satchel cooldown, no i-frames, fodder-only sub-1 s CC) and stays under `BALANCE.md`'s 25% single-node TTK limit.
- **Predictable economy:** Whole skill points paid once per save (13 guaranteed by the boss, ~16 typical) give arena tuning a tight, non-farmable band.

**Weaknesses**
- **Heavier build cost:** 5 new-behaviour (`N`) nodes and 9 event-triggered (`E`) nodes (only 4 tuning nodes) make this the heaviest systems/feel lift, especially reliably tracking "airborne from a blast" across four Skyline nodes and building 5 bespoke level feats.
- **Late build identity:** Forks require 3 nodes in the column (4–5 points) plus an L3 gate, then cost 3 more points (7–8 points total). In a ~20-minute game, the biggest playstyle divergence arrives fairly late.
- **No death-screen respec:** Players stuck on an arena cannot adjust their build on the death screen before retrying.

---

## Proposal B: three pillar branches that upgrade what you do, with one either/or fork each and free respec between fights

**Strengths**
- **Best 20-minute pacing and fun:** 12 purchases (15 effects, 21 Marks total) with the either/or fork in Row II (cost 2, unlocks both sides, toggled for free like *Hades*' Mirror, `research.md` §5) puts a build-defining choice in the player's hands by Level 2 without needing 7–8 points first.
- **100% pillar-aligned, zero tax nodes:** Every node rewards executing a core verb (weakpoints, grappling/airborne kills, parries, Rage). Capstones (*Cross Cut*, *Air Supply*, *Short Fuse*) genuinely change combat rhythm without flat damage/HP inflation.
- **Fit & clarity:** Explicitly documents its two deliberate departures (*Short Fuse* trading the Rage Shot for 70-bar activation; level-end screen spending), gives `BALANCE.md` two exact Mark columns per level (expected vs. clears-only), defines exact controller bindings, and has the leanest build (~10 tasks) with a clean cut order.

**Weaknesses**
- **Over-constrains D-006 on L1–L3:** Requiring L1–L3 D-006 secrets to be tool-gated revisits dictates D-006's level design and leaves L1–L3 with zero first-run D-006 Mark payoff (addressed by amendment `nefer-voter-neon-2-B-2`).
- **No death-screen respec:** Like A, only opens between arenas and at level end; adding death-screen access is a low-cost anti-frustration valve (addressed by amendment `nefer-voter-neon-2-B-1`).
- **Minor watch item:** *Slow Burn* (70 Rage floor) + *Short Fuse* (activate at 70) lets a player hold a ready Short Fuse indefinitely between waves; since Rage still resets to 0 on activation, it doesn't chain, but playtests should verify it doesn't feel too frequent.

---

## Proposal C: Marks and three pillar columns, with a fork capstone each

**Strengths**
- **Cheapest to build:** 11 `Tune.data` nodes, 5 `Events` hooks, and only 2 new-behaviour nodes (*Hunter's Mark*, *Landing Slam*) make the core implementation fast and testable.
- **Strong UX & economy ideas:** Death-screen Rig access is a smart anti-snowball valve, 3-option Level Feats avoid forcing one playstyle, and `Events.mark_awarded(source, amount)` with a per-level smash meter gives D-006 a clean, non-farmable hook.

**Weaknesses**
- **Tax nodes and flat stat creep:** `S1 Steady Hand` (+15% weakpoint radius) and `R2 Wide Window` (+0.03 s parry window) put core feel/forgiveness in the tree (`research.md` §7 warns against tax nodes). With 11 of 18 nodes being passive `Tune` bumps, the tree plays more like a stat sheet than A or B's verb-triggered loops.
- **Violates or strains balance/pillar limits:** `S5b Hunter's Mark` (+30% weakpoint damage) exceeds `BALANCE.md`'s 25% single-node TTK cap on marked targets; `R5b Glass Cannon` (+50% Rage Shot to 300/750) creates a massive burst spike on Brute weakpoints (`research.md` §8); `R5a Long Fury` (11 s Rage) stretches Pillar 3's "short power spikes."

---

## Ballot

```json
{
  "voter": "nefer-voter-neon-2",
  "model": "Gemini Neon (low)",
  "authored": null,
  "scores": {
    "A": { "pillars": 5, "fit": 4, "buildable": 3, "clarity": 4, "fun": 4 },
    "B": { "pillars": 5, "fit": 5, "buildable": 4, "clarity": 5, "fun": 5 },
    "C": { "pillars": 3, "fit": 3, "buildable": 5, "clarity": 4, "fun": 3 }
  },
  "amendments": [
    {
      "id": "nefer-voter-neon-2-B-1",
      "to": "B",
      "change": "Allow opening the Upgrades screen (and free respec) from the death screen as well as between arenas and at level end, so a player stuck on an arena can adjust their build before retrying."
    },
    {
      "id": "nefer-voter-neon-2-B-2",
      "to": "B",
      "change": "Let D-006 decide which of its 5 level Marks (1 per level) are reachable on run 1 vs. tool-gated revisits, rather than requiring L1–L3 secrets to be revisit-only."
    }
  ],
  "support": ["nefer-voter-neon-2-B-1", "nefer-voter-neon-2-B-2"]
}
```

— nefer-voter-neon-2 (Gemini Neon (low))
