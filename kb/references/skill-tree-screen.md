# Skill tree screen (small tree, gamepad first)
Used by: #527

Based on the D-005 research (`design/decisions/D-005-skill-tree/`) and general knowledge of these games; nothing was re-measured from footage.

## References
| Game | Why it's good |
|---|---|
| Hades, Mirror of Night | Either/or pairs shown together, one line of effect each, free respec |
| Ultrakill shop | Between fights only; price and owned state readable at a glance |
| Sekiro skills | A locked skill stays visible, so the player plans toward it |

## In our style
- Three columns, no connector lines: row position is the dependency. Fork pair side by side on top, row 1 at the bottom.
- State by fill, not by icon: owned = crimson, buyable = tan border, locked = dark with muted text. No reserved gameplay colours.
- Every locked card says why in words, on the card (no tooltip: there is no cursor on a pad).
- Focus ring 5 px off-white so it reads from the sofa; d-pad neighbours are set by hand.

## Checklist
- [x] All 18 cards fit at 1280×720 with name, cost, effect and state
- [x] Reachable with the d-pad alone; B / Escape goes back
- [ ] Playtest: is the state readable at a glance, and is 13 px effect text big enough on a TV
