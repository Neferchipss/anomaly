# The council: how design decisions get made

No design decision rests on one agent's opinion. Every one goes through research, independent proposals, open critique and a scored vote, counted by a script. Nefer keeps a veto.

## What goes to council
| Council (`type:council`) | Not council (orchestrator settles, as before) |
|---|---|
| Anything that adds or changes **rules** in `design/DESIGN.md` or `kb/art-bible.md`: enemy roster and behaviour, weapons and modes, mechanic rules (Rage, parry, grapple…), level layouts and arena themes, progression, HUD layout, art direction choices | Technical choices, code structure, task order and splitting |
| Orchestrator drafts written before the council existed (marked "council: pending" in the doc) | **Tuning numbers** within approved rules (damage, cooldowns): changed from playtests |
| A `pending-ok` question big enough to shape several tasks | Questions the documents already answer |

If unsure, it's council. A council costs ~9 task-hours, so the orchestrator batches small related questions into one decision (e.g. "combat rules" covers Rage + parry + satchel).

## The six stages
Each decision has a folder `design/decisions/D-<nnn>-<slug>/` and one tracking issue labelled `type:council`. Every stage below is an ordinary task (claimed, branched, PR'd like any other). Council tasks have **no lane**: any worker may claim them, and they only write inside their decision folder (plus `kb/research/` for stage 2).

| # | Stage | Who | Output |
|---|---|---|---|
| 1 | **Brief** | orchestrator | `brief.md`: the question, hard constraints (from VISION/DESIGN), the rubric, what's out of scope, starting sources |
| 2 | **Research** | 1 worker, `type:research` | `research.md`: how other games solved it, what to steal, what to avoid, with sources. Facts and options, **no recommendation** |
| 3 | **Proposals** | up to 3 seated workers, blind | `proposals/<A\|B\|C>.md`, each a complete answer from `design/decisions/_TEMPLATE-proposal.md`. Written **before reading any other proposal**: all three tasks open at once, and proposals stay on their own branches until all three PRs exist |
| 4 | **Merge** | orchestrator | merges all three proposal PRs together, so nobody saw another's before writing |
| 5 | **Critique + ballot** | every seated worker | `ballots/<worker-id>.md`: a critique of each proposal, then the ballot block (below). Can include **amendments**: small changes to a proposal |
| 6 | **Tally** | orchestrator runs `node scripts/council-tally.mjs design/decisions/D-<nnn>-<slug>` | `result.md`: scores, the winner, amendments that passed. Then the orchestrator writes it into DESIGN.md + the decisions thread |

### Naming (the dashboard reads these)
- **D-numbers are shared** with the `swarm:decisions` thread: a council takes the next free `D-<nnn>`, and its decision comment uses the same id.
- Tracking issue title: `D-<nnn> Council: <topic>`. Stage task titles: `D-<nnn> Research: <topic>`, `D-<nnn> Proposal A: <topic>` (B, C), `D-<nnn> Ballot: <topic>` (one per voter; the claiming worker's `agent:` label is its seat).
- The first line of `brief.md` is `# D-<nnn> Brief: <topic>`; a proposal's is `# Proposal <letter>: <one-line summary>`. Both show on the dashboard.
- A brief that goes to round 2 is rewritten in place, with a line `Round: 2` under the title.
- `council-tally.mjs` writes `result.md` (for people) and `result.json` (for the dashboard). Commit both.

### Seats
**Seats follow the models, and models change.** A worker sits if its *current* model has `council: true` in `swarm/agents.json` → `models` (its heartbeat says which model it runs). Today that's the Sonnet and Neon workers; Hydrogen doesn't sit. The orchestrator runs councils but never votes. The runner, the tally and the dashboard all count seats from that file, so changing a model changes the council automatically.
- **Research:** any seated worker. It may also propose.
- **Proposers:** up to 3 different seated workers (`council.proposers`), one proposal each; fewer if fewer are seated. When seats span more than one model family, proposals should too, so they think independently. **At least 2 go to Claude-family workers** (`council.claude_proposers_min`, NEFER 2026-12-08): Sonnet or Opus, including Sonnet through agy. The runner stops other workers from taking a proposal once the non-Claude share is used. If no Claude worker can take the remaining proposals within a day, the orchestrator asks Nefer before lowering the minimum.
- **Voters (NEFER, 2026-12-07): a voter pool, so ballots fill fast without pulling builders off their tasks.** Each council opens `council.ballots` ballot tasks (6). Only **voter workers** (`"ballots_only": true` in `agents.json`) take them: at most `council.neon_voters_max` (3) on Gemini Neon at low effort, the rest on Claude Sonnet at low effort, both through agy. The orchestrator runner (`scripts/orchestrator.mjs`) starts its machine's voters by itself when unclaimed ballots are open (NEFER 2026-12-08; the cycle's model can't launch processes, so don't ask Nefer to); they take one ballot each per council and exit when none is left. Build workers never take ballots while voters exist. Nobody scores their own proposal (the tally drops self-scores).
- **Quorum** counts against `council.ballots`: all of them in and both model families voting = `full`; one short (at least 3) = `degraded`; fewer = `none`.
- **Fewer than 3 seats** (e.g. most workers moved to an execution-only model): there's no council; the orchestrator escalates design calls to Nefer as `pending-ok` instead.
- If the scores for the winner differ by more than 25 points, the result goes to Nefer as `pending-ok` with the critiques attached.
- A seated worker out of quota for > 2 h: the council continues with 3 ballots; the tally marks it `quorum: degraded`.

### The ballot
Each ballot ends with exactly one fenced `json` block:

```json
{
  "voter": "legion-claude",
  "model": "sonnet",
  "authored": null,
  "scores": {
    "A": { "pillars": 4, "fit": 5, "buildable": 3, "clarity": 4, "fun": 4 },
    "B": { "pillars": 3, "fit": 2, "buildable": 5, "clarity": 4, "fun": 3 },
    "C": { "pillars": 5, "fit": 4, "buildable": 4, "clarity": 3, "fun": 5 }
  },
  "amendments": [
    { "id": "C-1", "to": "C", "change": "Give the sniper a laser tell 1 s before firing" }
  ],
  "support": ["C-1"]
}
```

`model` is the model the voter ran (from its prompt). If the brief names a **standard gate** (NEFER's standards, `design/VISION.md` → Standards), the ballot also has `"standard": { "A": true, "B": false, … }`: a proposal a majority marks `false` is out, whatever it scores. `authored` is the voter's own proposal letter (or `null`). `support` lists amendment ids (anyone's, including its own) the voter wants applied to the winner.

### The rubric (score 1–5)
| Criterion | Weight | Question |
|---|---|---|
| pillars | 3 | Does it serve the three pillars in DESIGN.md? |
| fit | 2 | Does it fit what's already decided: VISION, existing assets, other decisions? |
| fun | 2 | Will it play well? Readable, varied, good decisions for the player? |
| buildable | 2 | Can this team build it to final quality with our tools, machines and schedule? |
| clarity | 1 | Could a programmer write "Done when" lines from it without asking? |

A brief may change the weights for its question (e.g. art decisions weight `fit` higher); the tally reads `weights` from `brief.md`'s json block if present.

### Counting (what `scripts/council-tally.mjs` does)
1. Drops each voter's score for its own proposal.
2. Each proposal's score = weighted mean across voters (0–100).
3. **Winner:** highest score. If the top two are within **3 points**, it's a tie: the winner is the one ranked above the other by more voters; if still tied, the one with the higher `fit`.
4. **Amendments** to the winning proposal pass if **a majority of all voters** support them. Amendments to losing proposals are dropped, unless they also apply to the winner and a majority supports them (the orchestrator applies those by hand).
5. **Weak result:** if the winner scores below **60**, nobody wins: `result.md` says so and the orchestrator writes a new brief with what the critiques said was missing (round 2). Max 2 rounds; after that it escalates to Nefer with the top two.

## After the vote
- The orchestrator writes the winning proposal plus the passed amendments into `design/DESIGN.md` (or the art bible), citing `D-<nnn>`, and adds a decision to `swarm:decisions` with `status=pending-ok` and a link to `result.md`.
- **Nefer's veto:** he sees it on the dashboard. Work starts on the winner immediately; if he overrules, it becomes `status=overruled` and the usual reopen rules apply (`swarm/PROTOCOL.md` → Decisions).
- The losing proposals stay in the folder. They're a backlog of ideas for later.

## Rules for agents in a council
- **Text only.** No generated images in proposals or ballots: not every seat can make them, and pictures sway votes. Concept art is made after the vote (`kb/guides/image-generation.md`).
- **Argue for the game, not for your proposal.** Critiques name concrete problems ("two melee rushers with the same counter = one enemy twice"), not taste.
- **Cite.** Claims about how other games work point to `research.md` or a source.
- **Stay in the brief.** Something outside the question goes in your status comment as a suggestion for a future brief.
- **No coordination.** Don't read other ballots before writing yours, and don't comment on the tracking issue during stages 3 and 5.
