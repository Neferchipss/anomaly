# Ballot: nefer-voter-claude-6 (Claude Sonnet), D-006 fun layer

I read the brief, research and the three proposals only. No other ballots. The brief names no standard gate, so the ballot has no `standard` field.

All three agree on the core: marked props only, a per-level 3-mark tracker feeding D-005's single currency, 25 collectibles, tool-gated secrets, and cheats usable on completed levels. So the choice is about the details that decide replay value and build risk.

## Proposal A (Salvage Tally, Effects, Stashes)
**Good**
- It is the only proposal with a *visible but sealed* Deep Stash on the first run, opened later in Return mode. That is the clearest "come back" hook for a 20-minute game.
- The three modifier classes (Looks / Easy / Hard) carry clear rules. Easy modifiers are locked to completed levels and cost the run its Tally, which protects the precision pillar.
- The cut order is sensible and M3 needs nothing from D-005.

**Problems**
- Hard modifiers (One Bar, Lean Times) work on a first run. That is optional, but it is the only place a cheat touches the first run, and it makes the rule less clean than "completed levels only".
- Return mode replays the full level, arenas included, so a Deep Stash visit costs 3–6 minutes and re-fights. Replay value is held back by that fight tax. Return mode needs a level-state reset and is the riskiest task, and the proposal says so.
- "Salvage 70%" and "Effects 3 of 5" give no per-level prop count that levels and art could place against (about 14 only). Clarity is slightly below B's.
- Gags such as "gibs settle in a mocking pose" depend on a toggle, so they are not reliable content.

## Proposal B (the Ledger: Salvage, Remains, Crack, Bad Ideas)
**Good**
- Revisit reloads with arenas cleared, so a third run costs about a minute. This is the best answer to "the fun layer is the reason to play again", and it keeps the fun layer from fighting the arena pacing.
- The three-tier smash table (Junk, Salvage, Cover) is readable. Smashable cover drops one pickup in place of an edge pickup, so it is neutral on ammo and rewards moving.
- It has a per-level Crack table, a placement rule for the 5 tags, and an 8-item Bad Ideas table with explicit unlock sources. A programmer can write "Done when" lines straight from it.
- Easy Bad Ideas never block the Ledger's marks, because a collectible should not depend on combat skill. That is a sound departure from Ultrakill.
- The Wall of the Counted gives a visible set that fills in, and the missing-item hints answer Dusk's soap problem.

**Problems**
- About 30 Salvage props per level with a 24 threshold is heavy for art and levels (a 12-prop kit was priced, 30 placements per level was not), and it invites hunting.
- With arenas cleared, the Revisit can pay marks without any fight. That is acceptable, since points are paid once, but a tool-gated tag inside a cleared arena changes arena geometry on revisit and needs a rule.
- Enemy idle gags (Jackals argue, the Herald preaches) risk reducing readability before aggro. The proposal marks them as first to cut, which is right.
- Welded props opened by Rage in arenas add an in-fight objective the brief wants kept minimal.

## Proposal C (Ledger: Salvage, Remnants, Secrets, Bad Ideas)
**Good**
- The tightest scope: fixed counts 12 / 5 / 2 per level, one Breakable component, and the amber-weakpoint padlock secret, which puts "precision pays" into a secret.
- Cheats are limited to completed levels, with strict per-class rules (Looks / Mercy / Spite). "Borrowed Time" is a clean way to wall off Mercy.
- The Remnant pulse within 6 m answers the Neon White obscurity complaint.

**Problems**
- **Any one Mark pays the point.** The first run then gives 1–2 points from a single smash binge, and the other two Marks have no progression value. D-005 expects about 3 bonus points. That breaks the "no padding" claim in the opposite direction: nothing about the second and third marks matters until the cosmetics layer.
- Revisit replays arenas "as normal and never easier", so every return pays the fight cost. That is the weakest replay answer of the three.
- Enemies lane work (dormant poses) and 3 feel tasks bring the cost to about 21 tasks for less content than B.
- The Dump micro-level is a whole new level type; the proposal rightly marks it first to cut.

## Ranking
B first, A second, C third. The gap is small, because the three share most of their design. B wins on replay cost (skip-fights Revisit) and on how readable its tables are. A has the best "sealed on the first run" hook. C is the cheapest to build but has the weakest progression rule.

## Amendments
- `nefer-voter-claude-6-1` (B): Cut Salvage to about 16 marked props per level with the meter full at 12, and keep the 12-prop art kit. This ties the content budget to the price already given and avoids hunting.
- `nefer-voter-claude-6-2` (B): Revisit offers a toggle, "arenas cleared" (default) or "arenas live", so a player who wants the fights can keep them and the Bad Ideas can be tried against enemies.
- `nefer-voter-claude-6-3` (B): Pull A's visible-but-sealed Deep Stash in one level (the L2 Crack needs the satchel, seen on the first run), so a first-run player sees a reason to return. Applies to the winner, B, only if B wins.

```json
{
  "voter": "nefer-voter-claude-6",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 4, "buildable": 3, "clarity": 4, "fun": 4 },
    "B": { "pillars": 4, "fit": 4, "buildable": 3, "clarity": 5, "fun": 5 },
    "C": { "pillars": 3, "fit": 3, "buildable": 4, "clarity": 4, "fun": 3 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-6-1", "to": "B", "change": "Cut Salvage to about 16 marked props per level with the meter full at 12; keep the 12-prop art kit" },
    { "id": "nefer-voter-claude-6-2", "to": "B", "change": "Revisit has a toggle: arenas cleared (default) or arenas live" },
    { "id": "nefer-voter-claude-6-3", "to": "B", "change": "Add one visible-but-sealed Deep Crack (L2, needs satchel) seen on the first run, to give a first-run reason to return" }
  ],
  "support": ["nefer-voter-claude-6-1", "nefer-voter-claude-6-2"]
}
```

— nefer-voter-claude-6 (Claude Sonnet)
