# Comic / FPS Main Menu & Level Select
Used by: #128, #334

## Level select (#334)
ULTRAKILL's hierarchy (below) in our cards: every level is one row, always listed, with its state readable without hovering. Mark on the left (play triangle, check, padlock), state badge on the right (`READY`, `BEST m:ss`, `LOCKED`, `NOT BUILT YET`). Locked rows are dark and dimmed; focus on them shows only a red border, so red fill always means "press to play".

## References
| Game | Where | Why it's good |
|---|---|---|
| Forgive Me Father 2 | https://store.steampowered.com/app/2272250/Forgive_Me_Father_2/ | Bold graphic-novel title framing: heavy dark ink borders, halftone shadow texture, stark high-contrast red accents over a moody comic backdrop |
| Borderlands (series) | https://store.steampowered.com/app/397540/Borderlands_3/ | Live sun-scorched wasteland backdrop behind left-aligned rugged placard buttons; comic ink outlines, scuffed/angled panels, bold warm desert ochre & sunset orange framing |
| ULTRAKILL | https://store.steampowered.com/app/1229490/ULTRAKILL/ | Zero-bloat retro FPS front-end: instant Play / Level Select / Options / Quit hierarchy, stark uppercase labels, crisp keyboard/gamepad focus state, scannable arena cards with clear tags |
| Persona 5 | https://interfaceingame.com/games/persona-5/ | Asymmetric oblique comic-panel framing (10–20° skews), layered paper-cutout depth with thick black ink drop shadows, sharp high-contrast signal-red active focus bands that lead the eye immediately |

## What makes it good (measured)
- **Timing (frames @60):** Focus transitions snap in **4–6 frames (~0.08 s)** — immediate response on arrow keys, D-pad, or mouse hover, with zero floaty fade lag. Subpanel open/switch settles in **8–10 frames (~0.15 s)** so navigating between Main, Demos / Arenas, and Options feels razor-sharp like ULTRAKILL and Persona 5.
- **Shape & Composition:** Asymmetric 35% / 65% split at 1280×720. Left column anchors the bold **ANOMALY** masthead placard + skewed vertical button stack (`skew = 0.18`–`0.20`, matching our HUD panels in `hud.tscn`). Right 65% stays open on the landing screen so the live wasteland vista and the colossal wrecked spider-machine silhouette breathe unimpeded; selecting **Demos / Arenas** or **Options** slides an angled comic panel into the right half without hiding the masthead or left navigation spine.
- **Layers:**
  1. **Live 3D wasteland backdrop** (`SubViewport` with warm sunset orange `#d96743` → teal `#397d8a` sky, dusty sand `#c1ac91` / tan `#b2956d` ground, rust `#956544` scrap towers, and the colossal wrecked spider-machine silhouette in `#281819` dark maroon-brown on the horizon, with subtle camera drift).
  2. **Comic page treatment overlay:** heavy `#141012` ink outer page border, diagonal Persona-5-style ink slash gutter separating the left nav spine, and screen-space 45° halftone dot clusters in the dark shadow edges (never soft blurred gradients).
  3. **Hero masthead placard:** double-framed angled comic title block (`ANOMALY` in oversized bold uppercase with thick `#141012` outline and hard offset drop shadow, warm cream `#f4ecdf` lettering, subtle issue stamp `"SCRAP WASTELAND // ISSUE #01"`).
  4. **Interactive panels & buttons:** dark charcoal `#312b2d` / maroon `#281819` flat fills with 4 px `#141012` ink borders at rest; active focus switches cleanly to signal red `#ff2d3a` fill/border + off-white `#f4ecdf` text + bold angled focus wedge and horizontal punch shift (+10 px) so keyboard/gamepad focus is unmistakable from across the room.
  5. **Bottom control-hint strip:** compact ink bar showing KBM + gamepad glyphs (`W/S / ARROWS / D-PAD`, `ENTER / A`, `ESC / B`).
- **Colour / value:** Strictly `kb/art-bible.md`: ink `#141012` (never pure black), sunset orange `#d96743`, sky teal `#397d8a`, dusty sand `#c1ac91`, warm cream `#d2bb8d` / `#f4ecdf`, rust `#956544`, charcoal `#312b2d`, maroon `#281819`, and signal red `#ff2d3a` reserved strictly for active focus / selected state (avoiding gameplay-reserved `#ffb21f`, `#36f0ff`, and `#9dff4a` as decoration).
- **Motion:** Slow, heavy atmospheric drift on the 3D wasteland camera (subtle horizontal sway, no dizzying pans); crisp stepped/tweened horizontal kick on focused buttons; zero idle jitter.
- **Gameplay / UX:** Opens straight to playable action (**Play** focused by default — one Enter/A/Click drops into the arena), keeps playable dev/test scenes one click away in **Demos / Arenas**, exposes **Options** (Mouse Sensitivity + Vertical FOV synced live to `Tune.data`) without burying them in nested tabs, and supports seamless Keyboard + Mouse + Gamepad (`ui_up`/`ui_down`/`ui_left`/`ui_right`/`ui_accept`/`ui_cancel` plus WASD/arrows/stick).

## In our style
- **Forgive Me Father 2 graphic-novel frame & halftones** → outer `#141012` comic page border + crisp 45° halftone dot shadow vignette along the left spine and corners.
- **Borderlands wasteland title backdrop** → live 3D scrap-wasteland vista in a dedicated `SubViewport` featuring our sun-scorched `#d96743` / `#397d8a` sunset sky, dusty sand mesas, scrap pylons, and the colossal wrecked spider-machine silhouette (`kb/art-bible.md` → World and shapes).
- **Persona 5 oblique angled panels & red focus slash** → `skew = Vector2(0.18, 0.0)` ink-bordered buttons and right-hand subpanel card with hard `#141012` offset shadows and unmistakable `#ff2d3a` active-focus state.
- **ULTRAKILL clean FPS hierarchy** → 4 primary actions (**PLAY**, **DEMOS / ARENAS**, **OPTIONS**, **QUIT**) with instant keyboard/mouse/gamepad navigation and scannable arena cards with zone tags and descriptions.

## Checklist (a PR passes when all are true)
- [x] `res://ui/menu/main_menu.tscn` opens on the bold **ANOMALY** masthead over a live/styled wasteland backdrop with the colossal wreck silhouette clearly readable at 1280×720
- [x] Primary menu buttons (**Play**, **Demos / Arenas**, **Options**, **Quit**) are fully navigable via keyboard, mouse, and gamepad with `#ff2d3a` signal-red active focus
- [x] **Demos / Arenas** subpanel lists existing playable test scenes cleanly with one-click/confirm launch and Back (`Esc`/B) return
- [x] **Options** subpanel edits Mouse Sensitivity and Vertical FOV synced live to `Tune.data` (`player_mouse_sensitivity_deg`, `player_fov_deg`) with Reset Defaults
- [x] Palette strictly obeys `kb/art-bible.md` (`#141012` ink, warm ochre/burnt-orange/teal sky, `#ff2d3a` active focus; no soft PBR blur or off-palette decoration)
- [x] Layout scales cleanly from 1280×720 (and up to 2560×1440) with zero clipped or overlapping elements
