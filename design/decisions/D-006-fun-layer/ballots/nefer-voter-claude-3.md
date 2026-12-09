# Ballot: nefer-voter-claude-3 (Claude Sonnet) — D-006 fun layer

Read: brief, research, proposals A, B, C. No other ballots read. The brief names no standard gate, so the ballot has no `standard` field. Weights from the brief: fit 3, fun 3, pillars 2, buildable 2, clarity 1.

All three proposals converge on the same skeleton: Salvage meter + 5 belongings per level + tool-gated secret + "2 of 3 / any 1 mark pays D-005's 1 point" + modifiers on completed levels only. So the vote is about the details that decide whether it plays well and stays in tone.

## Critique of A: The Salvage Tally

**Strengths**
- Tightest first-run rule: marks pay at 2 of 3, props capped at ~14 per level, 70% fills the mark. Skipping one costs nothing.
- Best-argued modifier policy: Looks free, Easy on completed levels only and off the Tally, Hard earns a badge. This matches the research's "one rule for all punishes cosmetics" warning (§4).
- "Deep Stashes" visible but sealed on the first run give a concrete reason for a second run. Safe-ledge retry on a failed stash route answers the DOOM Eternal pace complaint (§7).
- Clearest to build: lane table, M3/M4/M5 split, cut order.

**Problems**
- Stashes are sealed rooms, an acknowledged departure from DESIGN's "no dead ends". Cheap to accept, but it is a rule change the orchestrator must record.
- Return mode "with every tool and the current tree" while arenas replay: the proposal does not say whether arenas are in the replay at all. That decides whether a Return costs 3–6 min or 1.
- "2 of 3 marks" means a player who hates smashing must do Effects *and* a Stash, so the second mark can force a detour. The first-run time claim (30 s) is untested.
- Dark humour is signage and tableaux only, with no enemy-side gag. Fine for tone, but the least memorable of the three.
- Ink Only is flagged by the proposal itself as a second render path, and also gates a Look modifier.

## Critique of B: The Ledger (Salvage / Remains / Crack, "Bad Ideas")

**Strengths**
- The clearest placement rule for tags (2 side-track, 1 connector pocket, 1 tool-gated, 1 in the Crack), so levels have a spec.
- Smashable cover that replaces an edge pickup instead of adding one, and turtling loses cover: a real pillar-2 move.
- "Chalk tally mark" as the in-world secret signal fits the world and the colour bans.
- Wall of the Counted and Gun Charms give a visible set (research §2).

**Problems**
- **~30 Salvage props per level (meter full at ~24)** is the largest content load of the three (12 and 14 in the others), and ~150 breakable placements risks the "checklist formula" and Skywalker filler the research warns about, whatever the 24/30 rule says. It also needs a 12-prop art kit with broken variants plus 3 smash tiers.
- **Revisit with arenas already cleared**: cheap to replay, but it removes the game's main fun from every revisit. The fun layer then rewards walking, not playing; and a state load with arenas cleared is the riskiest task, as the proposal itself admits.
- Welded props, death-chalk marks, idle Jackal comedy, Hard/Easy modifiers, tag banking on `arena_cleared`: more systems than the others, and "tag banked on the next arena_cleared" adds a loss state to a pickup.
- Idle enemy gags on awake enemies (Jackals arguing, the Herald preaching) blur the readable behaviours the combat depends on; research found no support (§5 gap).
- Its Easy policy ("Easy Bad Ideas block combat points and ranks") is vague about which D-005 points exist and what "ranks" are, since no rank system is decided.
- "One Chance (1 HP)" gated behind all 25 tags: the grindiest unlock in the three.

## Critique of C: the Ledger (Salvage / Remnants / Secrets, "Bad Ideas")

**Strengths**
- Lowest counts: 12 / 5 / 2 per level. Marked props are fewer and richer, which is the research's cure for payout inflation.
- **The open Secret is a hidden padlock with an amber weakpoint.** It teaches the precision pillar with the colour the game already reserves, so it feels like part of the game and not a bolt-on. The best pillar fit of the three.
- Any **one** Mark pays the point, so a smasher, a searcher and an explorer each have a route and no mark is a chore. This is the best reading of "do not pad the first run".
- Revisits replay arenas normally and never get easier: the fun layer rewards play, and the 3–6 min cost is honest.
- Mercy class (no points, marks or badges) and Spite class (badge only) are the sharpest-drawn modifier policy; "Borrowed Time" is a good dry label.
- Humour rules (≤ 8 words, no cameos, never in a combat sight line) and dormant-only enemy gags protect readability. The ~30 dry UI one-liners go to NEFER for approval, as they should.
- Remnant pulse within 6 m and silhouettes with hints answer the Neon White and Dusk complaints.

**Problems**
- One Mark paying the point means the rest is cosmetic or a key. If a first run clears one mark in the first connector, the other two systems carry no reward until the replay; the proposal does not say what makes the second and third marks worth doing on run 1.
- Mercy blocking Marks as well as points means someone who uses Hot Volley to get through a hard level cannot also collect: collectibles should not depend on combat skill (B's point, and it is right).
- "Secret micro-level (The Dump)" is scope creep inside a 20-minute game, though it is rightly marked first-to-cut.
- Name clash: "Ledger" is also B's name. Not a problem in one game, but whichever wins, DESIGN should not carry two.
- Enemies lane work (dormant poses) is a new lane dependency for one task.

## Comparison

- **Fit (3):** C > A > B. C keeps arenas honest on revisit, uses the reserved amber weakpoint for the precision lesson, and keeps awake enemies readable. A is close and has the best points rule on modifiers. B's 30-prop count and cleared-arena Revisit pull away from the pace and from "no padding".
- **Fun (3):** C ≈ A > B. B has the most flavour ideas but the thinnest actual play on a revisit.
- **Buildable (2):** A and C ~21 tasks, B ~19, but B's content load per level is the heaviest; C's Mercy fence and A's second render path are the risks.
- **Clarity (1):** A is the best written; B and C are good.

## Amendments (to C, the proposal I would pick)

- `nefer-voter-claude-3-1`: In C's Mercy class, a run still counts Marks and finds items (only the new point and the badges are blocked), since collectibles should not depend on combat skill.
- `nefer-voter-claude-3-2`: Take A's instant retry: a fall in any secret route puts the player back on the last safe ledge at no cost.
- `nefer-voter-claude-3-3`: Drop "The Dump" from scope and the enemies-lane task; keep dormant gags as props the art lane places. (Keeps C to ~19 tasks and one fewer lane.)
- `nefer-voter-claude-3-4`: Everything in C's §6 hint text that names a tool ("Needs a hook") shows only after the tool is owned, so the hint is not a spoiler for tools the story has not yet given.

```json
{
  "voter": "nefer-voter-claude-3",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 5, "fun": 4 },
    "B": { "pillars": 4, "fit": 3, "buildable": 3, "clarity": 4, "fun": 3 },
    "C": { "pillars": 5, "fit": 5, "buildable": 4, "clarity": 4, "fun": 4 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-3-1", "to": "C", "change": "Mercy-class runs still count Marks and finds; only the new skill point and badges are blocked" },
    { "id": "nefer-voter-claude-3-2", "to": "C", "change": "A fall in any secret route puts the player back on the last safe ledge at no cost (instant retry)" },
    { "id": "nefer-voter-claude-3-3", "to": "C", "change": "Drop The Dump micro-level and the enemies-lane dormant-pose task; art places dormant gags as props" },
    { "id": "nefer-voter-claude-3-4", "to": "C", "change": "Ledger hints name a tool only once the player owns that tool" }
  ],
  "support": ["nefer-voter-claude-3-1", "nefer-voter-claude-3-2", "nefer-voter-claude-3-3", "nefer-voter-claude-3-4"]
}
```
