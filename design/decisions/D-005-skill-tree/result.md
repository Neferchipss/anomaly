# Result: D-005-skill-tree

Counted 2026-12-09T17:34:45.091Z by `scripts/council-tally.mjs`. Ballots: 6 · Quorum: **full** (6 of 6 council seats voted: sonnet 3, neon-low 3; machines 1).

## Winner: proposal A (79.2 / 100)
Top two within 3 points: decided head-to-head (3–3), then by fit.

| Proposal | Score | Mean fit | Ballots counted |
|---|---|---|---|
| A | 79.2 | 4.0 | 6 |
| B | 79.9 | 3.7 | 6 |
| C | 59.5 | 3.8 | 6 |

Weights: pillars ×3, fit ×2, fun ×3, buildable ×2, clarity ×1. Self-scores dropped.

## Amendments
Pass with 4 of 6 supporting, and only on the winner.
- dropped `nefer-voter-claude-1-A1` → A (1/6, by nefer-voter-claude-1): Free respec only at the level-end screen and on the death screen; between arenas inside a level, nodes can be bought but a chosen fork side cannot be swapped
- dropped `nefer-voter-claude-1-A2` → A (1/6, by nefer-voter-claude-1): Add a balance test that applies each node to the D-001 roster and fails if any single node changes an enemy's time-to-kill by more than 25%
- dropped `nefer-voter-claude-1-A3` → A (0/6, by nefer-voter-claude-1): If 'airborne from a blast' cannot be detected reliably, cut Wind Loader and Return Charge first; the HUD shows only Deadeye's streak and one active cooldown
- dropped `nefer-voter-claude-2-1` → A (1/6, by nefer-voter-claude-2): Let the player open the Upgrades screen from the death screen and rebuild before retrying the arena (the build locks again once the arena restarts). Borrowed from C.
- dropped `nefer-voter-claude-2-2` → A (1/6, by nefer-voter-claude-2): Event-triggered node cards show a one-line 'how it fires' hint, and the pause screen shows each node's last trigger, so the 18 conditions stay readable.
- dropped `nefer-voter-claude-2-3` → A (1/6, by nefer-voter-claude-2): Build the shared 'airborne from a grapple or blast' flag as one tested contract used by Hang Time, Wind Loader, Return Charge, Comet and Hawk, before any of those nodes.
- dropped `nefer-voter-claude-3-1` → A (1/6, by nefer-voter-claude-3): Add a per-node time-to-kill test over the D-001 roster to the balance guard; nodes that move a kill time by more than 25% fail
- dropped `nefer-voter-claude-3-2` → A (1/6, by nefer-voter-claude-3): Each fork card shows a one-line 'you give up X' for the locked side
- dropped `nefer-voter-claude-3-3` → A (0/6, by nefer-voter-claude-3): Replace one of the two L1 ammo/reload nodes in Marksman row 1 with a verb node so the first purchase is a real choice
- dropped `nefer-voter-neon-1-1` → B (1/6, by nefer-voter-neon-1): Allow at least one D-006 secret or smash-meter Mark to be earnable on a first run in Levels 1–3 (do not gate all L1–L3 D-006 Marks behind later tools)
- dropped `nefer-voter-neon-1-2` → B (1/6, by nefer-voter-neon-1): Allow opening the Upgrades screen and free respec from the death screen before retrying an arena
- dropped `nefer-voter-neon-2-B-1` → B (1/6, by nefer-voter-neon-2): Allow opening the Upgrades screen (and free respec) from the death screen as well as between arenas and at level end, so a player stuck on an arena can adjust their build before retrying.
- dropped `nefer-voter-neon-2-B-2` → B (1/6, by nefer-voter-neon-2): Let D-006 decide which of its 5 level Marks (1 per level) are reachable on run 1 vs. tool-gated revisits, rather than requiring L1–L3 secrets to be revisit-only.
- dropped `nefer-voter-neon-3-B-1` → B (1/6, by nefer-voter-neon-3): Let D-006 place first-run-reachable secrets or smash-meter Marks in L1–L3 instead of forcing all L1–L3 D-006 Marks to be revisit-gated.
- dropped `nefer-voter-neon-3-B-2` → B (1/6, by nefer-voter-neon-3): Allow opening the Upgrades screen (and free respec) from the death screen so a player stuck on an arena can adjust their build before retrying.
- dropped `nefer-voter-neon-3-A-1` → A (1/6, by nefer-voter-neon-3): Remove the L3 story-lock on forks; the 3-node-in-column prerequisite already gates them naturally.

