# Result: D-008-combat-pacing

Counted 2026-12-13T21:24:16.390Z by `scripts/council-tally.mjs`. Ballots: 5 · Quorum: **degraded** (5 of 6 council seats voted: sonnet 5; machines 1).

## Winner: proposal A (83.5 / 100)


| Proposal | Score | Mean fit | Ballots counted |
|---|---|---|---|
| A | 83.5 | 4.6 | 5 |
| C | 68.5 | 3.8 | 5 |
| B | 61.5 | 3.2 | 5 |

Weights: pillars ×3, fit ×2, fun ×2, buildable ×2, clarity ×1. Self-scores dropped.

## Amendments
Pass with 3 of 5 supporting, and only on the winner.
- dropped `A-v1-1` → A (1/5, by nefer-voter-claude-1): In (c) replace the 0.2 s pre-impact crescendo press cue with a chime that rises and peaks at contact; ship tell length changes first.
- dropped `A-v1-2` → A (1/5, by nefer-voter-claude-1): In (d) hunt starts after 8 s without damage; the edge chevron appears only if hunting has failed for a further 6 s.
- dropped `A-v2-1` → A (1/5, by nefer-voter-claude-2): Threat check counts the current wave's survivors plus carried heavies, not every live enemy in the arena.
- dropped `A-v2-2 + A-v4-1` → A (2/5, by nefer-voter-claude-2, nefer-voter-claude-4): Ship order: Rage kill bonus, then tell constants, then threat advance with a static wave-file test, then hunt; chevron stays cut unless a playtest shows hunt failing.
- dropped `C-v3-1` → C (1/5, by nefer-voter-claude-3): Drop the overlap cap and the chevron toggle; reuse the existing LastEnemyMarker (ui/hud/last_enemy_marker.gd) and build only the hunt behaviour.
- dropped `A-v4-2` → A (1/5, by nefer-voter-claude-4): Threat advance sums only the current wave's enemies (keep current_wave_alive bookkeeping); drop the all-waves sum.
- dropped `A-v5-1` → A (1/5, by nefer-voter-claude-5): Hunt starts after 8 s without damage; chevron only after 12 s.
- dropped `A-v5-2` → A (1/5, by nefer-voter-claude-5): Ship Rage kill bonus and threat advance first; tell ladder is retune-only, applied where the change is 0.1 s or less.

