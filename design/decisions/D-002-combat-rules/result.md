# Result: D-002-combat-rules

Counted 2026-12-08T04:37:10.805Z by `scripts/council-tally.mjs`. Ballots: 6 · Quorum: **full** (6 of 6 council seats voted: neon-low 3, sonnet 3; machines 1).

## Winner: proposal B (88.3 / 100)


| Proposal | Score | Mean fit | Ballots counted |
|---|---|---|---|
| B | 88.3 | 4.5 | 6 |
| C | 72.0 | 3.7 | 6 |
| A | 68.6 | 3.7 | 6 |

Weights: pillars ×3, fit ×2, fun ×3, buildable ×2, clarity ×1. Self-scores dropped.

## Amendments
Pass with 4 of 6 supporting, and only on the winner.
- dropped `nefer-voter-neon-1-B1` → B (1/6, by nefer-voter-neon-1): Lock Rage Burst for 0.25 s after Rage activation so an accidental double-tap of Q / L3+R3 cannot waste it.
- dropped `nefer-voter-neon-1-B2` → B (1/6, by nefer-voter-neon-1): Keep a short 0.25 s parry miss lockout during Rage (instead of zero lockout) so timing still matters.
- dropped `nefer-voter-neon-2-1` → B (1/6, by nefer-voter-neon-2): Add a 0.25 s accidental double-tap lockout after activating Rage before re-pressing rage can trigger Rage Burst.
- dropped `nefer-voter-neon-2-2` → B (1/6, by nefer-voter-neon-2): Narrow the base parry acceptance cone from 150° to 90° (widening to 130° during Rage) so players must face incoming threats.
- dropped `nefer-voter-neon-3-B-1` → B (1/6, by nefer-voter-neon-3): Add a 0.25 s lockout after activating Rage before re-pressing `rage` can trigger Rage Burst, preventing accidental double-tap casts.
- dropped `nefer-voter-neon-3-B-2` → B (1/6, by nefer-voter-neon-3): Keep a short miss lockout (0.25 s) on parry during Rage instead of zero lockout, so players still time parries inside the wider 0.30 s window rather than mashing RMB.
- dropped `nefer-voter-sonnet-1-1` → B (1/6, by nefer-voter-sonnet-1): Add C's crossfeed: a weakpoint kill with any gun adds a small amount of reserve ammo (+6 rifle rounds, +1 volley shell) to the limited modes not used for the kill, in place of B's pistol-only ammo drop.
- dropped `nefer-voter-sonnet-1-2` → B (1/6, by nefer-voter-sonnet-1): Cap the parry reward stack: the magazine refill from a parry applies only to the current mode, and the parry-kill satchel drop has a 15 s limit. Cut the refill first if playtests show parry is too generous.
- dropped `nefer-voter-sonnet-2-1` → B (1/6, by nefer-voter-sonnet-2): Each weakpoint kill during Rage adds 0.75 s to its duration, up to 11 s total (borrowed from C)
- dropped `nefer-voter-sonnet-2-2` → B (1/6, by nefer-voter-sonnet-2): The parry magazine refill can trigger at most once per 3 s
- dropped `nefer-voter-sonnet-3-1` → B (1/6, by nefer-voter-sonnet-3): On a chained second parry (within 1 s of a previous clean parry) grant only the reload refill or the Rage gain, not both, so parry chains can't print resources.
- dropped `nefer-voter-sonnet-3-2` → B (1/6, by nefer-voter-sonnet-3): Define the held-hit buffer as 0.05 s (matching A and C) and state that the attacker's damage resolves after the buffer if no parry.

