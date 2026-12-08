# Result: D-007-arena-l1-music

Counted 2026-12-08T19:28:23.580Z by `scripts/council-tally.mjs`. Ballots: 5 · Quorum: **degraded** (5 of 6 council seats voted: neon-low 2, sonnet 3; machines 1).

## Winner: proposal A (82.0 / 100)


| Proposal | Score | Mean fit | Ballots counted |
|---|---|---|---|
| A | 82.0 | 4.2 | 5 |
| C | 63.5 | 4.0 | 5 |
| B | 52.0 | 3.6 | 5 |

Weights: fit ×3, loop ×3, clean ×2, layers ×2, clarity ×0. Self-scores dropped.

## Amendments
Pass with 3 of 5 supporting, and only on the winner.
- dropped `nefer-voter-neon-1-A-1` → A (1/5, by nefer-voter-neon-1): use ambience_2
- dropped `nefer-voter-neon-2-1` → A (1/5, by nefer-voter-neon-2): use ambience_2
- dropped `nefer-voter-sonnet-1-1` → A (1/5, by nefer-voter-sonnet-1): use ambience_2 (jitter 2.3 ms, seam 0.83 dB, stretch 0.01%) instead of ambience_1, whose 4.7 ms jitter is near the limit
- dropped `nefer-voter-sonnet-2-1` → A (1/5, by nefer-voter-sonnet-2): use ambience_2
- dropped `nefer-voter-sonnet-3-1` → A (1/5, by nefer-voter-sonnet-3): use ambience_2 (jitter 2.3 ms, seam 0.83 dB, darker 401 Hz centroid) instead of ambience_1

## Applied by NEFER (2026-12-09)
All five voters wrote the same amendment (use ambience_2) separately, because voters run in parallel and can't support each other's ids, so the tally counted each as 1/5. In substance it is 5/5. NEFER applied it: **the shipped set is A with ambience_2** (master_a1 → wave1–3, ambience_2, rage_1).

Quorum is degraded because the sixth ballot (#295) was closed unvoted: NEFER asked to keep both Google/agy accounts at rest, and every voter runs through agy.

