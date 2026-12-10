# Multi-phase boss rhythm (phases, damage windows, checkpoints)
Used by: #553 (`BossController`)

## References
Text sources collected for D-004 (`design/decisions/D-004-final-boss/research.md`). No clips were timed, so there are no frame measurements from these games.

| Game | Where | Why it's good |
|---|---|---|
| ULTRAKILL, Gabriel | https://ultrakill.wiki.gg/wiki/Gabriel | At half health Gabriel is launched and stunned: the phase gate is a damage window that rewards the player as the boss escalates |
| DOOM Eternal, Icon of Sin | https://www.shacknews.com/article/117086/icon-of-sin-boss-fight-doom-eternal | Armour first, then flesh: each phase ends on destroyed parts, so what you aim at changes |
| Furi | https://itch.io/blog/772886/game-analysis-of-core-systems-furi | Each phase is a clear mode change with its own cue, and attacks signal parry or dash |

## What makes it good
- Phase gate: the end of a phase is an event the player caused (stun, armour gone, health bar lost), not a timer.
- Window: a short safe stretch between phases gives free damage and time to read the change.
- Verbs: a new phase changes what the player attacks or how, not only attack speed.

## In our build
| Reference element | Our version |
|---|---|
| Gabriel's stun at the gate | `boss_window_s` (4 s): arms stop, the next phase's weakpoints open |
| Icon of Sin's armour then flesh | Strip (4 joints), Climb (3 valves), Cut (4 anchors, then the iris) |
| Furi's one readable attack at a time | one arm attacks at a time; a second joins after `boss_second_arm_after_s` |
| Cue per phase | `boss_phase_changed` / `boss_window` events for HUD, audio and stage (cues are built in their own lanes) |

The 4 s window and 6 s iris come from D-004 and #553, not from the references. Checkpoints at Phases 2 and 3 come from D-004 proposal A.

## Checklist
- [ ] Each phase ends only when its weakpoints are destroyed
- [ ] A window with no boss attacks separates the phases
- [ ] Each phase changes the target
