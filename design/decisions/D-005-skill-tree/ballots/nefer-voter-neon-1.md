# D-005 Ballot: nefer-voter-neon-1

## Critique of Proposal A
**Strengths**
- **Strict pillar discipline:** Zero flat damage, health, or tax nodes (explicitly excludes run speed, air control, parry window, and health). Nearly every node is verb-triggered, keeping base-kit skill checks intact (`research.md` §4, §7).
- **Predictable economy:** Guaranteed points per level (L2 3, L3 6, L4 9, L5 12, boss 13) give `BALANCE.md` a clean tuning target, and gating forks behind Level 3 prevents early-game trivialising.
- **Solid balance guards:** Domino and Comet are fodder-only under 1 s, Return Charge shares the 15 s parry-drop limit, and Embers respects D-002's no-gain-during-Rage rule.

**Concrete problems**
- **Condition bloat and narrow triggers:** 18 nodes with 18 distinct conditional rules is heavy to parse in a ~20-minute game. Several triggers are finicky: *Quick Hands* only speeds up mode-switching for 1.5 s *after* a weakpoint kill; *Second Round* requires the Rage shot to *kill* by weakpoint, which makes the capstone dead against a solo boss; *Wind Loader* relies on detecting "airborne from a blast", which A itself flags as an engineering risk.
- **Rigid per-level feats:** Each level has one fixed feat (e.g. L4 "kill a Herald by weakpoint damage only", L5 "clear without dying"), which narrows playstyle freedom compared to flexible feats.
- **No death-screen respec:** Players stuck on an arena cannot adjust their build from the death screen.

---

## Critique of Proposal B
**Strengths**
- **Best fit for a ~20-minute run:** A 3×3 grid (12 purchases, 15 effects) with *Hades*-style toggleable forks (`research.md` §5) delivers high build variety and instant readability without RPG bloat. Buying a fork unlocks both sides with free toggling between fights, capping active power at 12 effects even on a 100% save.
- **Expressive, pillar-defining capstones:** *Cross Cut* (weakpoint mark → mode switch), *Air Supply* (airborne weakpoint kill → satchel on shared 15 s cooldown), and *Short Fuse* (early Rage at 70 without the Rage shot) reshape combat loops with real trade-offs rather than raw stat inflation.
- **Cleanest buildability and controller UX:** ~10 tasks (4 tuning, 7 event hooks, 4 new behaviours), explicit D-pad/stick bindings (`A` buy, `X` swap fork, `Y` refund), and an explicit expected vs. clears-only Marks table per level for balance testing.

**Concrete problems**
- **D-006 under-rewarded on run 1:** Locking L1–L3 D-006 secrets behind later tools means the fun layer pays 0 Marks for the first 60% of a first playthrough.
- **One-dimensional level bonus:** *Sharp finish* (50% weakpoint kills) is identical on all 5 levels and favours Deadeye over Momentum/Overdrive builds.
- **No death-screen respec:** Allowing respec on the death screen before retrying an arena would be a strong anti-frustration valve.

---

## Critique of Proposal C
**Strengths**
- **Best D-006 and feat economy:** 1-of-3 Level Feats (weakpoint kills, parry kills, or low damage taken) support all playstyles, and D-006 gets a clear budget (secrets + per-level smash meter) through a single `Events.mark_awarded` hook.
- **Death-screen Rig access:** Letting players open the Rig and respec on the death screen is a great anti-snowball valve.
- **Low per-node implementation risk:** 11 of 18 nodes are pure `Tune.data` overrides.

**Concrete problems**
- **Tax/crutch nodes and damage/duration creep:** *S1 Steady Hand* (+15% weakpoint hit radius) and *R2 Wide Window* (+0.03 s parry window) soften core skill checks rather than rewarding mastery (`research.md` §7). *S5a Crown Breaker* (×3.0 part weakpoints) and *R5b Glass Cannon* (750 Rage shot, +50% burst) push direct damage multipliers that risk violating `BALANCE.md`'s 25% TTK cap on elites/bosses, while *R5a Long Fury* (11 s Rage) stretches the "short power spikes" pillar.
- **More passive feel and padded completion cost:** With 11 tuning-only nodes, the tree feels closer to passive stat upgrades than verb-driven playstyles. Requiring 36 Marks to buy *both* sides of exclusive forks pads replay cost for effects that cannot be used together.

---

```json
{
  "voter": "nefer-voter-neon-1",
  "model": "Gemini Neon (low)",
  "authored": null,
  "scores": {
    "A": { "pillars": 5, "fit": 4, "fun": 4, "buildable": 4, "clarity": 4 },
    "B": { "pillars": 5, "fit": 4, "fun": 5, "buildable": 5, "clarity": 5 },
    "C": { "pillars": 3, "fit": 4, "fun": 3, "buildable": 4, "clarity": 4 }
  },
  "amendments": [
    {
      "id": "nefer-voter-neon-1-1",
      "to": "B",
      "change": "Allow at least one D-006 secret or smash-meter Mark to be earnable on a first run in Levels 1–3 (do not gate all L1–L3 D-006 Marks behind later tools)"
    },
    {
      "id": "nefer-voter-neon-1-2",
      "to": "B",
      "change": "Allow opening the Upgrades screen and free respec from the death screen before retrying an arena"
    }
  ],
  "support": ["nefer-voter-neon-1-1", "nefer-voter-neon-1-2"]
}
```

— nefer-voter-neon-1 (Gemini Neon (low))
