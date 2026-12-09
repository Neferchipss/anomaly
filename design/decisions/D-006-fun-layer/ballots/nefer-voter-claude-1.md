# Ballot: nefer-voter-claude-1 (Claude Sonnet), D-006 fun layer

All three proposals use D-005's one currency, keep the fun layer out of arenas, and gate Easy cheats to protect the weakpoint pillar. They differ in how the point is earned, how revisits work, and how much content a level carries.

## Critique

### A: The Salvage Tally
- **Strong:** the clearest "Done when" material of the three (chalk marks, 3 m auto-collect, 70% meter, 3-of-5 Effects). The cheat classes are well argued: Looks are free, Easy is Return-only and forfeits the Tally, Hard earns a badge. A fall in a stash route resets to the last safe ledge, which answers the DOOM Eternal pace complaint.
- **Problem:** stashes are sealed dead-end rooms, which DESIGN forbids ("no dead ends"). A names the exception; the team still has to accept it.
- **Problem:** Return mode with *every* tool and the full tree trivialises revisit fights, and there is no stated rule for whether arenas replay.
- **Problem:** "Eulogy" (a deadpan epitaph per kill) runs during fights and adds text noise at Rage pace. Cut it or limit it to the kill-cam.
- **Gap:** no gag for living enemies; the brief asked for idle behaviour. Acceptable, since research found no source.

### B: The Ledger (with Bad Ideas)
- **Strong:** the best pace discipline. Junk, Salvage and Cover are three readable tiers. Cover is capped at 2 per arena and *replaces* an edge pickup, so it never adds loot to a fight. The Salvage meter is full before the last prop, so nobody hunts it.
- **Strong:** Revisit reloads the level with arenas already cleared (1-2 min), making a third run cheap and protecting tuned arena pacing. Easy Bad Ideas block only combat points and ranks, never the Ledger marks: the most coherent cheat policy, since collectibles shouldn't depend on combat skill.
- **Strong:** the echo of your own deaths on arena walls is cheap, in-tone and memorable. Tally Tags and the Wall of the Counted fit the dead-world tone and the assembling-set lesson.
- **Problem:** ~30 Salvage props per level is a heavy art and placement load (150 placements plus a 12-prop kit), and the meter threshold is 24, so most are filler. Cut to ~16.
- **Problem:** idle gags on *awake* enemies add animation work and could muddy readable silhouettes. B marks it as the first cut, which is right.
- **Problem:** a Revisit that always skips fights means replay value comes only from secrets and Bad Ideas, never from combat with a modifier. It needs an "arenas live" option.

### C: Ledger / Marks / Bad Ideas
- **Strong:** the three-class Bad Ideas rules with named per-class costs are clear. The shootable amber-weakpoint padlock ties a secret to the precision pillar. Dormant-enemy gags (a Brute shell as an oven) are cheap and keep awake enemies readable. Fixed small counts (12 / 5 / 2) are easy to build.
- **Problem:** **any one** Mark pays the point, so smashing 10 crates is enough and Remnants and Secrets become optional filler. 2-of-3 (A, B) keeps players touching more than one system.
- **Problem:** scope creep: "The Dump" micro-level, a diorama wall, Remnant pulses and ~30 UI one-liners. C itself calls the Dump a first cut.
- **Problem:** inconsistent counts (Contraband "7" on the menu, listed as 5 + 1 + 1), so tasks can't be written without asking.
- **Problem:** Revisits replay arenas as normal, so a 3-6 min revisit is mostly fight time, which undermines a quick secret hunt.

## Choice
B wins on pace discipline, the cleanest cheat policy and the in-tone death echo. A is a close second with the clearest written rules. C's one-mark point is its main weakness.

## Amendments (all to B)
- **nefer-voter-claude-1-B1:** cut Salvage to ~16 props per level, meter full at ~13 (not 30 / 24).
- **nefer-voter-claude-1-B2:** Revisit offers "arenas cleared" (fast) or "arenas live" (full level); Bad Ideas work in both.
- **nefer-voter-claude-1-B3:** idle gags on **dormant** enemies only (borrowed from C); awake enemies stay clean and readable.

```json
{
  "voter": "nefer-voter-claude-1",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 4, "buildable": 4, "clarity": 5, "fun": 4 },
    "B": { "pillars": 4, "fit": 5, "buildable": 4, "clarity": 4, "fun": 5 },
    "C": { "pillars": 4, "fit": 4, "buildable": 3, "clarity": 3, "fun": 3 }
  },
  "amendments": [
    { "id": "nefer-voter-claude-1-B1", "to": "B", "change": "Cut Salvage to ~16 props per level, meter full at ~13" },
    { "id": "nefer-voter-claude-1-B2", "to": "B", "change": "Revisit offers 'arenas cleared' or 'arenas live'; Bad Ideas work in both" },
    { "id": "nefer-voter-claude-1-B3", "to": "B", "change": "Enemy idle gags on dormant enemies only; awake enemies stay clean and readable" }
  ],
  "support": ["nefer-voter-claude-1-B1", "nefer-voter-claude-1-B2", "nefer-voter-claude-1-B3"]
}
```
