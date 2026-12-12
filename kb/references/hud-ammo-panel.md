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
Gun icon (#1094) → flat bone-white silhouette of the held mode, left of the counts, made by `game/ui/hud/icons/render_icons.gd` (orthographic side render of the in-game Multi-F model; pistol/rifle/volley differ by the barrel the gun already shows). The mode word stays, 12 px, under it. Mode marker → three skewed slots (pistol / rifle / volley), the held one filled bone-white, the volley slot at 30% until `ToolUnlocks` allows it; the `mode_next` glyph from `InputGlyphs` sits beside it and swaps with the device. Count segments → still milestone 3. Font is Godot's default until NEFER picks one.

### Mode marker reference (measured)
| Source | Where | What we took |
|---|---|---|
| DOOM Eternal weapon wheel / HUD ammo block (ammo count with the held weapon's icon beside it, switch hint glyph) | DOOM Eternal gameplay, any HUD close-up; **timestamp not measured: this worker has no video access, a later pass should add one** | the held weapon is read from a filled/bright slot, others recede; the switch hint is a small glyph, not a word |

## Checklist
- [x] Magazine count is the largest, brightest element
- [x] Panel in the bottom-right, nothing in the centre third except the dot
- [x] Reads at 1280×720 and 2560×1440
- [x] No reserved gameplay colours
- [x] Gun icon (#1094)
- [x] Mode marker, three slots + switch glyph (#1094)
- [ ] Count segments (milestone 3)
