# HUD ammo / weapon panel
Used by: #17

## References
| Source | Where | Why it's good |
|---|---|---|
| Our concept mock-up (wins) | `design/refs/concept/slide-06-gdd-movement-weapon.png` | slanted crimson panel, big white magazine count, small pink reserve under it |
| "Perceiving without looking" (HUDs in peripheral vision; Helldivers ammo as the bad case) | https://gamedeveloper.com/design/perceiving-without-looking-designing-huds-for-peripheral-vision | big stark shapes, state shown by brightness more than colour, nothing crowding the counter |

No game footage was measured yet (no timestamps): the milestone-3 art pass should add it, with the switch and low-ammo animations.

## What makes it good (from the mock-up, by eye)
Shape: parallelogram with a thick frame, gun silhouette left, numbers right, 3-way mode wheel, 5 green segments below.
Value: magazine count is the brightest and tallest thing (about twice the reserve's height). Gameplay: read from the corner of the eye.

## In our style
Concept panel → flat dark-crimson fill, magenta frame, ink edge; off-white magazine count (52 px at 720p), pink reserve (28 px), ink text outline.
Gun icon, mode wheel and segments → milestone 3; the mode is written as text for now. Font is Godot's default until NEFER picks one.

## Checklist
- [x] Magazine count is the largest, brightest element
- [x] Panel in the bottom-right, nothing in the centre third except the dot
- [x] Reads at 1280×720 and 2560×1440
- [x] No reserved gameplay colours
- [ ] Gun icon, mode wheel, segments (milestone 3)
