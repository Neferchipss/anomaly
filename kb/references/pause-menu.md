# Pause menu (combat FPS + comic ink UI)
Used by: #102

## References
| Game | Where | Why it's good |
|---|---|---|
| DOOM Eternal | [Interface In Game — DOOM Eternal Pause Menu](https://interfaceingame.com/screenshots/doom-eternal/pause-menu/) | Instant full-action freeze over a dimmed live viewport, unmistakable Resume-first button hierarchy, fast access to sensitivity/FOV/restart without deep nested sub-menus. |
| Borderlands 3 | [Interface In Game — Borderlands 3 Pause](https://interfaceingame.com/screenshots/borderlands-3/pause/) | Stylised comic-FPS framing with angled panels, bold headers, thick dark borders, and strong figure-ground separation over a busy 3D arena. |
| Forgive Me Father 2 | [Steam store page & trailers](https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/) | Our rendering north star (`kb/art-bible.md`): hand-inked outlines (`#141012`), stark flat fills, high-contrast off-white typography that stays legible over atmospheric dark surfaces. |
| Our HUD mock-up (wins on palette/frame) | `design/refs/concept/slide-06-gdd-movement-weapon.png`, `game/ui/hud/hud.tscn` | Slanted deep-crimson/magenta frame, `#141012` ink border and drop shadow, `#f4ecdf` warm off-white text with heavy ink outline. |

## What makes it good (measured)
- **Timing (frames @60):** 0-frame input latency on `pause` (Escape / Start) to freeze gameplay and release the cursor immediately; zero transition blocking Resume or Restart.
- **Shape & layout:** Single centered card (~42% viewport width at 1280×720, ~540 px wide) over a ~65–70% opacity dark scrim so the paused arena remains recognizable behind it without competing with text.
- **Hierarchy:** Bold uppercase title ribbon (`PAUSED`) at top, compact inline quick-tuning sliders (Mouse Sensitivity, FOV) with large right-aligned numeric readouts, primary high-contrast `RESUME` button above secondary `RESTART` button.
- **Colour & value:** High contrast between `#f4ecdf` text + thick `#141012` ink outline against deep charcoal-plum panels (`#251d22` / `#3a0c20`); magenta-crimson (`#b8265a`) marks the active title banner, slider fill, and primary Resume CTA while strictly avoiding the 4 reserved gameplay colours (`#ffb21f` weakpoint amber, `#36f0ff` parry cyan, `#ff2d3a` Rage red, `#9dff4a` grapple green).
- **Gameplay UX:** Pauses `SceneTree` cleanly with `PROCESS_MODE_ALWAYS`, remembers and restores the previous `Input.mouse_mode` on Resume, updates `Tune.data` and the live `Camera3D.fov` immediately when dragging sliders, and supports full keyboard/gamepad focus navigation.

## In our style
- DOOM Eternal's clean centered FPS pause overlay + fast restart → **Our single centered comic card** (`540 px` wide in `1280×720` design space, viewport-scaled via `_fit_to_viewport`) with inline Sensitivity & FOV sliders so players tune feel without extra clicks.
- Borderlands 3's angled frames + Forgive Me Father 2's heavy ink linework → **Heavy `#141012` ink outlines (`4–5 px`), hard offset ink drop shadows (`6–8 px`), slanted crimson/magenta title ribbon (`skew = 0.12`) echoing `hud.tscn`, and subtle corner halftone dots.**
- Default engine slider circles → **Chunky ink-outlined off-white comic grabber thumbs** on thick ink-bordered tracks with magenta-crimson fill.

## Checklist (a PR passes when all are true)
- [x] Crisp and readable at 1280×720 (and scales cleanly to 2560×1440 via `_fit_to_viewport`)
- [x] Heavy `#141012` ink borders, flat fills, hard comic drop shadows, and high-contrast `#f4ecdf` text with ink outlines
- [x] Uses zero reserved gameplay colours (`#ffb21f`, `#36f0ff`, `#ff2d3a`, `#9dff4a`)
- [x] Instant `pause` toggle with `PROCESS_MODE_ALWAYS`, clean mouse capture release/restore, live `Tune.data` + camera FOV updates, and safe standalone operation

## Controller (#1088)
Console pause screens: A confirms, B backs out one level (confirm box, then Resume), focus returns to the button that opened a sub-screen. Ours acts on release so the press never reaches the game.
