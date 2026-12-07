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
| HUD (ammo panel, dot crosshair) | `game/ui/hud/hud.tscn` | Instance it in a level. Hears `ammo_changed` + `weapon_mode_changed` only |
| HUD proof scenes | `game/ui/hud/proof/` | Test arena + HUD, fed through the bus |
| Crosshair & hit markers | `game/ui/crosshair/crosshair.tscn` | Comic-ink mode reticles (`pistol`/`rifle`/`volley`), fire bloom kick, body/weakpoint/Rage/kill X markers; hears `weapon_mode_changed`, `weapon_fired`, `hit_landed`, `enemy_killed` only; sizes/timings in `Tune.data` |
| Crosshair proof scenes | `game/ui/crosshair/proof/` | Test arena + `crosshair.tscn` + per-state trigger scenes for `screenshot_rig` |

## Planned structure
| Thing | Where |
|---|---|
| HUD scene and one scene per HUD element | `game/ui/hud/` |
| Menus | `game/ui/menus/` |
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
- `agent-tools capture` reads `game/tools/shots/task-<n>.json` (allowed by the PR guard so the proof capture spec stays reproducible).
- `screenshot_rig.gd` captures in `_physics_process`; for `spawn_scene` UI/`CanvasLayer` shots, use `settle_frames >= 4` (2 frames can grab the previous shot's Vulkan framebuffer).
- The project has no stretch mode: a HUD or overlay must scale itself from 1280×720 (see `_fit_to_viewport` in `hud.gd` and `crosshair.gd`).
- The bus has no "current state" query: whoever emits ammo and mode must emit once **after** the HUD is in the tree (the weapon, e.g. with `call_deferred`), or the panel shows `--`.
