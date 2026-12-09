# Ballot: nefer-voter-claude-2 (Claude Sonnet) on D-006 fun layer

Weights from the brief: fit 3, fun 3, pillars 2, buildable 2, clarity 1. The brief has no standard gate. I have not read any other ballot.

All three proposals agree on a lot: marked props only, auto-collect, 5 collectibles per level, a small set of tool-gated secrets, three classes of modifiers on completed levels, one point per level through D-005. So the choice turns on the details below.

## Critique of A (Salvage Tally)
- **Strong:** the modifier table is the clearest of the three (Looks / Easy / Hard, with Easy limited to completed levels and costing the Tally). Deep Stashes that need a *later* tool (L1–L3) give the second run a concrete reason to exist, and it is the only proposal that makes this explicit. Cut order and the M3/M4/M5 split are sensible.
- **Problem 1 (replay):** Return mode gives every tool and the current tree. Stashes and modifiers are already unlocked by then, so a full-power Return run lets the player skip the challenge the stash was meant to pose. It needs a rule (for example the tool set at the level's own point in the story, plus tools that unlock stashes).
- **Problem 2 (fit):** "Any two of three marks pay" means a first run that ignores one mark still gets the point, which is fine, but the stash is a sealed dead end with no enemies. A says this openly as a departure from DESIGN's "no dead ends". It is a justified departure but one more thing Nefer has to accept.
- **Problem 3 (pace):** Hard modifiers (Lean Times, One Bar) are usable "anywhere once found", so a first-run Hard stack can sit on top of tuned arenas. Harmless but unplanned; C's rule (completed levels only for everything) is simpler.
- **Problem 4 (buildable):** Ink Only as a second render path is flagged as risky and I agree; B and C have it too, so it is not a differentiator.

## Critique of B (The Ledger, smash version)
- **Strong:** the three smash tiers (Junk / Salvage / Cover) are the best statement of "smash everything feels good without paying out". Cover that replaces an edge pickup instead of adding one is a good pace guard. "Your Tally" (chalk marks of your own deaths on an arena wall) is a cheap, on-tone gag that fits the dry-humour brief better than anything in A or C.
- **Problem 1 (scale):** about 30 Salvage props per level, 24 to fill the meter. That is 150 placed props in 5 levels in a ~20-minute game, against the research warning about payout volume and filler (§7). It is the most expensive art and levels cost of the three and the least likely to stay fun by prop 20.
- **Problem 2 (Revisit contradicts Bad Ideas):** Revisit loads the level with arenas already cleared and no enemies. Bad Ideas are meant for completed levels, but Easy and Hard ones (Thick Skin, One Chance, Famine) change nothing when there is nothing to fight. The game would need a second replay mode, or Bad Ideas would only be playable in a full replay that B does not describe.
- **Problem 3 (rule ambiguity):** Easy Bad Ideas "block the combat points and ranks only", but D-005 has no combat-only points and the proposal also says ranks are not in scope. A programmer cannot write the Done lines for this without asking.
- **Problem 4 (idle gags):** Jackals arguing over a can and the Herald preaching to empty chairs touch enemy behaviour that must stay readable (pillar 1). B itself says research has no source. C's dormant-only version is safer.
- **Problem 5 (Cracks):** L2–L5 Cracks need the tool the player has at that level, so there is no reason to come back later except the third mark.

## Critique of C (Marks, Remnants, Bad Ideas)
- **Strong:** the smallest fixed numbers (12 / 5 / 2 per level) and the clearest per-class rules for modifiers (Looks / Mercy / Spite, "no per-cheat exceptions"). Everything is for completed levels, so the first run keeps the weakpoint pillar. Revisit keeps arenas at normal difficulty, so Bad Ideas still mean something. Tool Secrets are visible but shut on the first run (the grapple pocket in L1 opens after L2), which is the "new access" hook from research §0 done without a separate mode. The level card is one readable line, and unfound items are silhouettes with hints (the Dusk soap fix). Remnants pulse within 6 m, a direct answer to the Neon White complaint. Dormant-only enemy gags avoid the readability risk.
- **Problem 1 (point rule):** *one* Mark pays the point. That is generous: a player who just walks the route gets it from the open Secret alone. The 2-of-3 rule in A and B gives the extra marks more weight. It is a tuning number (A says the same), but C's text then relies on cosmetics for everything after the first Mark, which makes the second and third marks weaker as goals.
- **Problem 2 (amber padlock):** the open Secret uses a "hidden padlock with an amber weakpoint". Amber is the reserved weakpoint colour, which is consistent, but it adds a new kind of weakpoint outside combat and needs a note in the art bible so players do not read it as an enemy target. This is a small fix, not a design flaw.
- **Problem 3 (the Dump):** a 60 s smash micro-level adds a rule set of its own; C already lists it as first to cut, which is right.
- **Problem 4 (smash feel):** like the others, no source; C names it as the riskiest item and says the feel lane studies references first. Fine.

## Verdict
C fits the brief best: smallest scope that still covers all seven systems, clearest rules, best fit with D-005 and D-003, and a Revisit that keeps fights real. A is a close second (best replay hook with Deep Stashes) and B is third because of the prop count and the Revisit/Bad Ideas contradiction. I score from the weights above.

## Amendments
- `nefer-voter-claude-2-1` (C): Marks pay the point at **2 of 3**, as in A and B, instead of any one. If a first run averages under the 3 bonus points D-005 expects, lower it back to any one (a number, not a rule).
- `nefer-voter-claude-2-2` (C): Add B's "Your Tally": chalk marks of the player's own deaths reappear on an arena's wall on re-entry. Costs one decal, no combat effect, fits the dry tone.
- `nefer-voter-claude-2-3` (C): Add to the art bible that the Secret padlock is a distinct static-prop glyph (not the enemy weakpoint shape), so amber on a padlock cannot be read as a combat target.
- `nefer-voter-claude-2-4` (C): Each Tool Secret needs a tool the player does **not** own at that level (a later one) for at least L1–L3, as A's Deep Stashes do, so a Revisit has something new to reach.

```json
{
  "voter": "nefer-voter-claude-2",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 3, "buildable": 3, "clarity": 4, "fun": 4 },
    "B": { "pillars": 3, "fit": 3, "buildable": 2, "clarity": 3, "fun": 3 },
    "C": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 4, "fun": 4 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-2-1", "to": "C", "change": "Marks pay the level's skill point at 2 of 3 instead of any one; lower back to any one if first runs fall short of D-005's expected bonus points" },
    { "id": "nefer-voter-claude-2-2", "to": "C", "change": "Add chalk marks of the player's own deaths that reappear on an arena wall on re-entry (cosmetic decal, dry gag)" },
    { "id": "nefer-voter-claude-2-3", "to": "C", "change": "Art bible note: the Secret padlock is a distinct static-prop glyph so its amber weakpoint is not read as an enemy target" },
    { "id": "nefer-voter-claude-2-4", "to": "C", "change": "Tool Secrets in L1-L3 need a tool the player does not own at that level, so a Revisit has something new to reach" }
  ],
  "support": ["nefer-voter-claude-2-1", "nefer-voter-claude-2-2", "nefer-voter-claude-2-3", "nefer-voter-claude-2-4"]
}
```

— nefer-voter-claude-2 (Claude Sonnet)
