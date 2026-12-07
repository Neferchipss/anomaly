# Lane: UI

## What this lane is
Everything on screen that isn't the world: the HUD (segmented Rage bar, Multi-F Gun mode and ammo panel, health segments, satchel count, contextual button prompts), menus (main, pause, options, level select, death/restart), fonts and the UI theme.

## Read first
- `design/DESIGN.md` → UI and HUD; the HUD mock-ups in `design/refs/concept/slide-05-*` and `slide-06-*`
- `kb/art-bible.md` → UI section (font, colours, what never covers the crosshair)
- `kb/guides/image-generation.md` for UI art (icons, frames) made with Nano Banana

## What exists
| Thing | Where | Notes |
|---|---|---|
| HUD (health, Rage, ammo, crosshair, edge FX) | `game/ui/hud/hud.tscn` | Instance it in a level. Driven strictly by `Events` bus (`player_health_changed`, `player_damaged`, `rage_changed`, `rage_activated`, `rage_ended`, `ammo_changed`, `weapon_mode_changed`) |
| Health panel (4×25 segments + damage flash) | `game/ui/hud/health_panel.tscn` | Bottom-left slanted comic panel with partial segment fills |
| Rage bar (4 segments + 50% notch + prompts) | `game/ui/hud/rage_bar.tscn` | Bottom-center; flashes at 100, reads bound key from `InputMap`, active state between `rage_activated` and `rage_ended` |
| InputMap key/gamepad glyph helper | `game/ui/hud/input_glyphs.gd` | `InputGlyphs.get_action_label(&"action")` strips `(Physical)` and works headless |
| HUD proof scenes | `game/ui/hud/proof/` | Test arena + HUD + state emitters (`state_full`, `state_hurt`, `state_rage_ready`, `state_rage_active`), fed through the bus |
| Main menu + level select + options | `game/ui/menu/main_menu.tscn` | Comic-book title screen over a live 3D wasteland `SubViewport` (`wasteland_backdrop.tscn`) + `comic_page_overlay.gd`, KBM/mouse/gamepad navigation, **Play**, **Demos / Arenas** (playable test scenes), **Options** synced live to `Tune.data`, and **Quit** |
| Main menu proof drivers | `game/ui/menu/proof/` | `Node3D` drivers (`state_demos.tscn`, `state_options.tscn`) spawned by `screenshot_rig.tscn` to capture each menu subpanel |

## Planned structure
| Thing | Where |
|---|---|
| HUD scene and one scene per HUD element | `game/ui/hud/` |
| Menus (main menu, pause, death/restart) | `game/ui/menu/` |
| Theme, fonts, icons | `game/ui/theme/` |

## Rules
- **References first** (NEFER's quality standard): before building, check `kb/references/` or research games that do this really well, write the breakdown, match its quality in our style, compare side by side (`kb/guides/references.md`). The PR's References section is checked.
- Only change `game/ui/**`.
- The HUD **listens to the event bus**; it never reads player or enemy nodes directly.
- Every action shown as a prompt comes from the input map (`lane:core`), with keyboard and gamepad glyphs.
- **Damage numbers** (DESIGN → Mechanics, art bible → UI): world-space numbers from the `damage`/`weakpoint` events, merged per enemy for rapid fire, toggle and size in options.
- The **skill tree screen** (D-005) lives here: readable at a glance, previews what a node changes, works on controller.
- Options must include: mouse sensitivity, FOV, key rebinding, audio volumes, graphics quality.
- Scale: test at 1280×720 and 2560×1440; nothing overlaps, nothing covers the crosshair.
- Proof: a capture of the HUD in the test arena during combat, and each menu screen.

## Contracts this lane uses (to be defined by the orchestrator)
- `event-bus` (health, ammo, mode, Rage, satchels changed), `input-actions` (core).

## Gotchas
- `game/tools/shots/task-<n>.json` is allowed in PRs by `scripts/pr-guard.mjs` (`ALWAYS` list) so proof capture specs can stay committed with the PR.
- The project has no stretch mode: a HUD or menu must scale itself from 1280×720 (see `_fit_to_viewport` in `hud.gd` / `main_menu.gd`). Use `PRESET_TOP_LEFT` on a root `Control` if setting `size = view` directly in `_ready()` so Godot does not warn about non-equal opposite anchors.
- In Godot 4, `Button`'s `"focus"` stylebox draws **on top of button text**; keep `"focus"` as `StyleBoxEmpty` and swap `"normal"` in `focus_entered`/`focus_exited` so focused buttons stay readable with solid fill colours.
- The bus has no "current state" query: whoever emits ammo and mode must emit once **after** the HUD is in the tree (the weapon, e.g. with `call_deferred`), or the panel shows `--`.
- `project.godot` stores keyboard bindings in `InputEventKey.physical_keycode` (`keycode == 0`), so `ev.as_text()` returns `"Q (Physical)"`; use `InputGlyphs.get_action_label()` (falls back to `physical_keycode` when headless `DisplayServer` returns `KEY_NONE`).
