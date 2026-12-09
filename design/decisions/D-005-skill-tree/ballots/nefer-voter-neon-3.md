# D-005 Ballot: nefer-voter-neon-3

## Critique of Proposal A
**Strengths**
- **Pure pillar discipline:** Zero flat damage, health, or tax nodes (explicitly excludes run speed, air control, parry window, and HP). Nearly every node is verb-triggered, so builds only "switch on" when the player executes weakpoints, airborne movement, or parries.
- **Strong economy guardrails:** 13 guaranteed points (9 arena clears + 4 level finishes) keep `BALANCE.md` tuning predictable, while 5 per-level feats and 5 D-006 points reward mastery and exploration without snowballing (`research.md` §2).
- **Expressive capstones:** Deadeye (3-hit pistol streak → piercing shot), Comet (airborne slam knockdown), and Second Round (Rage weakpoint kill loads a half-strength shot) create genuinely distinct rhythms.

**Weaknesses**
- **Redundant fork gate:** Locking forks until the start of L3 is unnecessary when requiring 3 nodes in a column already costs 4–5 points (naturally L2/L3); removing the artificial level lock simplifies the UI and rewards focused builds.
- **Higher new-behaviour surface:** 5 new-behaviour (`N`) nodes — including tracking "airborne from a blast" reliably and a bespoke Deadeye streak HUD — carry more implementation and feel-tuning risk than B or C.
- **Harsh L5 feat:** "Clear L5 without dying" is a sharp difficulty spike compared to L1–L4's mechanic feats.

## Critique of Proposal B
**Strengths**
- **Best build variety per node built:** Putting a Hades Mirror-style toggleable fork in Row II (buying unlocks both sides, one active at a time) plus a build-defining capstone in Row III gives players immediate playstyle experimentation without inflating the tree (12 purchases, 21 Marks total, ~10 tasks).
- **Standout pillar-bending nodes:** **Short Fuse** (trigger Rage at 70 for 5.5 s with Burst/dash/parry but no Rage shot) and **Cross Cut** (weakpoint mark + mode switch for +25% for 2 s, additive) directly reward core verbs while respecting D-002's no-chain rule and `BALANCE.md`'s 25% TTK cap.
- **Best balance & UX clarity:** Provides both "expected" and "clears-only" Mark curves per level for arena tuning, and defines exact controller bindings (A buy, X swap fork, Y refund) on a clean 3×3 grid.

**Weaknesses**
- **Restrictive D-006 rule:** Requiring L1–L3 D-006 secrets to be revisit-gated behind later tools prevents D-006 smashables/secrets from rewarding first-run exploration in the first three levels.
- **Repetitive bonus feat:** "Sharp finish" (50%+ weakpoint kills) on every level is less varied than A's per-level feats or C's 1-of-3 choice.
- **No death-screen respec:** Allowing Upgrades access on the death screen (as C does) would let struggling players pivot builds before retrying a tough arena.

## Critique of Proposal C
**Strengths**
- **Lowest engineering risk on node mechanics:** 11 of 18 nodes are `Tune.data` overrides and only 2 are new behaviours, keeping systems complexity low.
- **Great economy & anti-snowball UX:** The 1-of-3 Level Feat (50% weakpoints, 3 parry kills, or <100 damage) avoids locking out playstyles, death-screen Rig access is an excellent anti-frustration valve, and `Events.mark_awarded` + per-level smash meter integrates cleanly with D-006.
- **Hair Trigger (M5b):** Shooting your own live satchel in flight is a standout verb-interaction node.

**Weaknesses**
- **Passive / tax-node drift:** S1 Steady Hand (+15% weakpoint radius), R2 Wide Window (+0.03 s parry window), M2 Long Reach (passive grapple range/cone), and M4 Bandolier (passive satchel carry/cooldown) are passive stat/comfort buffs rather than verb-triggered payoffs (`research.md` §4, §7).
- **Flatter playstyle divergence:** With 11 tuning nodes and flat-multiplier capstones like S5a Crown Breaker (×2.5 → ×3.0 part weakpoints) and R5b Glass Cannon (750 Rage shot), builds feel more like stat-tuned variants than distinct playstyles.

## Ballot

```json
{
  "voter": "nefer-voter-neon-3",
  "model": "Gemini Neon (low)",
  "authored": null,
  "scores": {
    "A": { "pillars": 5, "fit": 4, "fun": 4, "buildable": 4, "clarity": 4 },
    "B": { "pillars": 5, "fit": 4, "fun": 5, "buildable": 4, "clarity": 5 },
    "C": { "pillars": 3, "fit": 4, "fun": 3, "buildable": 5, "clarity": 4 }
  },
  "amendments": [
    {
      "id": "nefer-voter-neon-3-B-1",
      "to": "B",
      "change": "Let D-006 place first-run-reachable secrets or smash-meter Marks in L1–L3 instead of forcing all L1–L3 D-006 Marks to be revisit-gated."
    },
    {
      "id": "nefer-voter-neon-3-B-2",
      "to": "B",
      "change": "Allow opening the Upgrades screen (and free respec) from the death screen so a player stuck on an arena can adjust their build before retrying."
    },
    {
      "id": "nefer-voter-neon-3-A-1",
      "to": "A",
      "change": "Remove the L3 story-lock on forks; the 3-node-in-column prerequisite already gates them naturally."
    }
  ],
  "support": [
    "nefer-voter-neon-3-B-1",
    "nefer-voter-neon-3-B-2",
    "nefer-voter-neon-3-A-1"
  ]
}
```

— nefer-voter-neon-3 (Gemini Neon (low))
