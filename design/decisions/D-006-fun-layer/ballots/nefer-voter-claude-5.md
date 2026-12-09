# Ballot: nefer-voter-claude-5 (Claude Sonnet), D-006 fun layer

All three proposals share one skeleton (marked props, 5 belongings per level, one tool-gated secret per level, class-based modifiers on completed levels, silent in-world humour, 1 point per level through D-005). The vote is about how each one pays the point, how heavy it is, and how it fits our grim tone and pillars. The brief names no standard gate, so the ballot has no `standard` field.

## Critique of A: Salvage Tally
- **Strong:** "any 2 of 3 marks" keeps a first run free of detours. The modifier policy is the clearest of the three: Easy modifiers run only on completed levels and void the Tally, Hard ones earn a badge. Deep Stashes are visibly shut on run one, which gives a concrete reason to return (research §3).
- **Problem:** two reward tracks (Tally plus Grim badge) and eight modifiers, three of them in "extra hidden spots" with no placement rule. The L3 Deep Stash (grapple-then-satchel chain in one jump) is a platforming gate, and the DOOM Eternal pace complaint (research §7) applies. Stashes are dead ends, which departs from DESIGN's "no dead ends". Ink Only needs a second render path, which A itself names as its biggest risk.
- **Problem:** Return mode never says whether arenas replay, so the revisit cost (3-6 min) is unclear.

## Critique of B: The Ledger (Salvage / Remains / Crack)
- **Strong:** Welded props and the "echo of your deaths" gag are good dark wit. Revisit with cleared arenas makes a third run cost about a minute, the cheapest replay of the three. The Bad Ideas table is complete and tied to levels.
- **Problem:** about 30 Salvage props per level is the heaviest art and level load (12-prop kit, 25 tag plates, 3-hit cover) for a 3-6 minute level. Filling the mark at ~24 smashes means a lot of stopping, against "never stand still". Cover that takes 3 hits slows the arena.
- **Problem:** revisit with the fights removed skips the part of the game that is fun, and makes grapple/satchel tags trivially safe, so the revisit reward is thin. "Ledger", "Counted", "Spiteful" and "Remains" add vocabulary the checklist must teach.

## Critique of C: the Ledger (Salvage / Remnants / Secrets)
- **Strong:** the smallest fixed counts (12 / 5 / 2) match research §2 and are the cheapest to build and test. Any single Mark pays the point, so a smasher, a searcher and an explorer each have a route and nothing becomes a chore. The shootable padlock secret serves the Precision pillar directly. The Ledger page with silhouettes and hints answers the Dusk "which soap is missing" failure best. The Mercy class ("Borrowed Time") is a clean rule: no new progress, saved progress untouched. The humour rules (8 words, never in a sight line, dormant enemies only) protect pace.
- **Problem:** because one Mark pays, a player who only smashes crates never needs the rest, so Remnants and Secrets have no reward past cosmetics, and the proposal gives no per-level cosmetic for a full set except the diorama.
- **Problem:** an amber padlock reuses the weakpoint colour on a prop, which could blur the combat read. "The Dump" is scope creep (marked first to cut). Dormant enemy poses add an enemies-lane task for flavour only. Revisit replays full arenas, so a third run is 3-6 min.

## Overall
All three are viable. C is the lightest, most readable and closest to the pillars; A has the best modifier rules; B has the best revisit idea and the heaviest build.

```json
{
  "voter": "nefer-voter-claude-5",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 4, "buildable": 3, "clarity": 4, "fun": 4 },
    "B": { "pillars": 3, "fit": 4, "buildable": 3, "clarity": 4, "fun": 4 },
    "C": { "pillars": 4, "fit": 5, "buildable": 4, "clarity": 4, "fun": 4 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-5-1", "to": "C", "change": "Give each level a cosmetic Gun Charm for completing its 5 Remnants (as A and B do), so the Remnants mark has a reward even when the point was already paid by Salvage." },
    { "id": "nefer-voter-claude-5-2", "to": "C", "change": "Add an optional Revisit toggle 'arenas already cleared' (from B), off by default, so a third run can cost about a minute; the point and Marks still count once." },
    { "id": "nefer-voter-claude-5-3", "to": "C", "change": "Give the amber padlock a unique shape and ink rim so it cannot be read as an enemy weakpoint, and make the dormant enemy poses a could-have, not part of M3-M5." }
  ],
  "support": ["nefer-voter-claude-5-1", "nefer-voter-claude-5-2", "nefer-voter-claude-5-3"]
}
```
