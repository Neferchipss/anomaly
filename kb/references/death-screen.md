# Death screen (comic FPS retry overlay)
Used by: #230

## References
| Game | Where | Why it's good |
|---|---|---|
| Hi-Fi RUSH | [Steam store page](https://store.steampowered.com/app/1817230/HiFi_RUSH/) | Bold comic-book / pop-art framing on defeat with zero visual bloat, punchy graphic typography, and immediate one-press retry back to the start of the combat encounter (*Chorus*). |
| ULTRAKILL | [Steam store page](https://store.steampowered.com/app/1229490/ULTRAKILL/) | Brutally crisp FPS defeat readout (`YOU ARE DEAD` + immediate restart prompt) that halts action immediately, kills momentum cleanly, and gets the player back into the arena with minimal friction. |
| Anomaly Pause Menu (ink style) | `kb/references/pause-menu.md`, `game/ui/pause/pause_menu.tscn` | Shared `#141012` ink outlines (`4–5 px`), hard offset ink drop shadows (`6–8 px`), skewed crimson/charcoal comic panels, `ComicHalftone` corner dots, and `#f4ecdf` high-contrast outlined lettering. |

## What makes it good (measured)
- **Timing (frames @60):** Action halts immediately on death; defeat screen snaps in within **6–10 frames (~0.10–0.16 s)** (no slow multi-second fade locking out inputs — fast retry is essential in an arena shooter). Restart closes the overlay in **0–2 frames** and drops straight back to the arena entry checkpoint.
- **Shape & layout:** Centered comic impact card (~520–560 px wide at `1280×720` design space, viewport-scaled via `_fit_to_viewport`) over a dark `#141012` dimmed scrim (~72–78% alpha) so the fatal moment stays faintly legible behind it without competing with the two buttons.
- **Hierarchy:** Unmistakable uppercase comic title banner (`YOU DIED` / `FLATLINED` in bold slanted placard with heavy `#141012` outline and hard offset shadow), brief crisp subtitle/hint strip (`RESTART AT ARENA ENTRY`), then **two** unmistakable full-width buttons in priority order:
  1. Primary focused by default: **RESTART ARENA** (one Enter / Space / A / Click returns to combat)
  2. Secondary below: **MAIN MENU**
- **Colour & value:** Matches `game/ui/pause/pause_menu.tscn` and `kb/art-bible.md`: `#141012` ink borders/shadows (never pure black), `#261e23` / `#1c161a` dark charcoal-plum card fill, `#3a0c20` deep crimson header bar with `#b8265a` magenta-crimson primary CTA fill, `#f4ecdf` warm off-white outlined typography, and `#d2bb8d` warm tan secondary hints. Strictly avoids the 4 reserved gameplay colours (`#ffb21f` weakpoint amber, `#36f0ff` parry cyan, `#ff2d3a` Rage red, `#9dff4a` grapple green) as decoration.
- **Layers:**
  1. Full-screen `#141012` dimmed scrim (blocks world clicks while open).
  2. Centered ink-outlined comic card with hard offset shadow and `ComicHalftone` 45° corner dot clusters.
  3. Slanted crimson header placard (`skew = 0.12`) with oversized outlined title text.
  4. Vertical action stack (`RESTART ARENA` primary, `MAIN MENU` secondary) with wrap-around keyboard/gamepad focus neighbors + visible focus frame (never drawing a solid box over button text — `StyleBoxEmpty` or hollow focus ring).
  5. Compact KBM + gamepad control-hint strip (`ENTER / A: SELECT · ↑↓ / D-PAD: NAVIGATE`).
- **Gameplay / UX:** Runs with `PROCESS_MODE_ALWAYS`, opens cleanly on `Events.player_died`, releases mouse capture (`Input.MOUSE_MODE_VISIBLE`), focuses **Restart arena** immediately, supports mouse click, keyboard (`ui_up`/`ui_down`/W/S + `ui_accept`), and gamepad (D-pad/left stick + A), blocks `PauseMenu` conflict while dead, and closes cleanly (hiding root, unpausing if paused) when Restart or Main menu runs.

## In our style
- Hi-Fi RUSH's punchy comic defeat placard + instant encounter retry → **Our slanted crimson header placard + `ComicHalftone` card** echoing `pause_menu.tscn`, restarting cleanly at the current arena entry checkpoint via the arena restart contract.
- ULTRAKILL's stark, zero-friction `YOU ARE DEAD` + immediate restart focus → **Oversized outlined uppercase header** with **RESTART ARENA** focused by default so one press of Enter / A / LMB puts the player back in the fight immediately.

## Checklist (a PR passes when all are true)
- [ ] Appears automatically on `Events.player_died` and releases mouse cursor
- [ ] Matches `pause_menu.tscn` comic ink language (`#141012` ink outlines, hard offset drop shadows, slanted header, `ComicHalftone` corners, `#f4ecdf` outlined text, zero reserved gameplay colours)
- [ ] **Restart arena** (focused by default) and **Main menu** work via mouse, keyboard, and gamepad
- [ ] **Restart arena** invokes the contracted arena restart path (no duplicate restart mechanism) and closes the death screen cleanly
- [ ] Crisp and readable at `1280×720` and scales cleanly to `2560×1440` via `_fit_to_viewport`
