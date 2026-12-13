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
| Pause menu (sensitivity, FOV, resume/restart) | `game/ui/pause/pause_menu.tscn` | Instance in a level (`PROCESS_MODE_ALWAYS`, layer 20). Toggles pause on `pause` action, updates `Tune.data` + active `Camera3D.fov`, releases/restores mouse capture |
| Options menu (Controls, Bindings, Gameplay, Video, Audio) | `game/ui/options/options_menu.tscn` | Child of `PauseMenu` and of `MainMenu`; rows built from tables in `options_menu.gd`. Proof: `options/proof/` (shot camera x picks the tab) |
| Player settings | `game/ui/options/settings.gd` | `Settings.shared()`: `get_value`/`set_value`, `settings_changed(key)`, rebinding. Sections `options.*` in `user://settings.cfg` |
| Pause menu proof scene | `game/ui/pause/proof/pause_proof.tscn` | Test arena + HUD + `PauseMenu` opened via `call_deferred(&"pause")` |
| HUD (health, Rage, ammo, crosshair, edge FX) | `game/ui/hud/hud.tscn` | Instance it in a level. Driven strictly by `Events` bus (`player_health_changed`, `player_damaged`, `rage_changed`, `rage_activated`, `rage_ended`, `ammo_changed`, `weapon_mode_changed`) |
| Health panel (4×25 segments + damage flash) | `game/ui/hud/health_panel.tscn` | Bottom-left slanted comic panel with partial segment fills |
| Rage bar (4 segments + 50% notch + prompts) | `game/ui/hud/rage_bar.tscn` | Bottom-center; flashes at 100, reads bound key from `InputMap`, active state between `rage_activated` and `rage_ended` |
| Satchel counter and grapple prompt | `game/ui/hud/satchel_counter.tscn`, `grapple_prompt.tscn` | Children of `hud.tscn`; `satchels_changed` / `grapple_target_changed`. Hidden until the signal says otherwise |
| Enemy counter (`LEFT: N`, `WAVE 2/3`) | `game/ui/hud/enemy_counter.tscn` | `%EnemyCounter`, top right under the speedrun timer. `arena_started` to `arena_cleared`, hidden in the boss fight. The bus has no wave size or total, so it reads the matching `Arena`'s getters; without one it counts groups `enemy` / `enemies`. Proof: `hud/proof/enemy_counter_proof.tscn` |
| Device in use (for glyphs) | `game/ui/hud/input_device.gd` | `%InputDevice` in the HUD, signal `changed(gamepad)`; a new prompt gets a `set_gamepad()` call in `hud.gd` |
| InputMap key/gamepad glyph helper | `game/ui/hud/input_glyphs.gd` | `InputGlyphs.get_action_label(&"action")` strips `(Physical)` and works headless |
| HUD proof scenes | `game/ui/hud/proof/` | Test arena + HUD + state emitters (`state_full`, `state_hurt`, `state_rage_ready`, `state_rage_active`), fed through the bus |
| Main menu + level select + options | `game/ui/menu/main_menu.tscn` | Comic-book title screen over a live 3D wasteland `SubViewport` (`wasteland_backdrop.tscn`) + `comic_page_overlay.gd`, KBM/mouse/gamepad navigation, **Play**, **Level select** (5 rows, `level_row_button.gd`, reads `Progress`; scenes in `LEVEL_CATALOG` / `LEVEL_1_SCENE`, set `menu.progress` in tests and proofs), **Dev arenas** (playable test scenes, nodes still named `Demos*`), **Options** (instance of `options_menu.tscn`, `%OptionsMenu`; its `closed` returns focus to OPTIONS; `_ready` calls `Settings.shared()` so saved settings apply at launch), and **Quit** |
| Credits page | `game/ui/menu/credits_screen.tscn` (`CreditsScreen`) | **Credits** button beside Quit (`QuitRow`); `open_credits()`. Parses the `CREDITS.md` asset table at runtime (repo-root file first, else the export copy `game/CREDITS.md`, which `test_credits_screen.gd` requires to match the root file: copy it over when you edit CREDITS.md). Export preset `include_filter="CREDITS.md"`. Scrolls with wheel, arrows/stick (`ui_up/down`), PageUp/Down; B/Esc/Back closes |
| Main menu proof drivers | `game/ui/menu/proof/` | `Node3D` drivers (`state_demos.tscn`, `state_options.tscn`) spawned by `screenshot_rig.tscn` to capture each menu subpanel |
| Damage numbers | `game/ui/damage_numbers/damage_numbers.tscn` | `CanvasLayer` instanced by `hud.tscn`, so a level with the HUD already has it (don't add a second one). Hears `Events.hit_landed` only; merges rapid hits per target (0.4 s), weakpoint amber, Rage huge, honours `Tune.data.damage_numbers_enabled` / `_scale`. Engine default font (the HUD's) with a thick ink outline |
| Damage numbers proof | `game/ui/damage_numbers/proof/damage_numbers_proof.tscn` | `range_demo.tscn` + damage numbers; fires pistol and rifle at body and head by itself, for `agent-tools clip` |
| Death screen (restart arena / main menu) | `game/ui/death/death_screen.tscn` | Instance in a level (`PROCESS_MODE_ALWAYS`, layer 25, group `&"death_screen"`). Opens on `Events.player_died` (pauses tree + releases mouse), emits `Events.restart_requested` on Restart arena, closes on `Events.player_respawned`, or unpauses + keeps mouse visible and loads `main_menu.tscn` |
| Death screen proof scene | `game/ui/death/proof/death_proof.tscn` | Test arena + 0-HP HUD + `DeathScreen` opened via deferred `Events.player_died` |
| Level clear card | `game/ui/level_clear/level_clear_screen.tscn` | Instance in a level next to the death screen (layer 24). Opens on `Events.level_completed`, pauses, frees the mouse; skipped while the death screen is open. Shows the `level:`/`feat:` points paid since the last card (`%SkillPointsLabel`). Level names and next-level scenes are `const` maps in the script. Proof: `level_clear/proof/` |
| Ending screen | `game/ui/ending/ending_screen.tscn` | For Level 5 only, next to the death screen (layer 24). Opens once on `level_completed(&"level_5")`; times from `Progress` (tests set `progress`), line from `story_lines.tres` key `ending`, own `CreditsScreen` child. Also shows the last level's Ledger strip (tests set `ledger`) and the boss/level/feat points, since no card opens there. Pad B is not on `ui_cancel` in a level: handle `JOY_BUTTON_B` yourself (see Gotchas). Proof: `ending/proof/` |
| Upgrades screen (D-005 skill tree) | `game/ui/skills/upgrades_screen.tscn` | Child of `PauseMenu` (layer 21); `open()` / `close()` / `closed`. Reads only `SkillTree` + `Skills`; set `skills` before adding to use a private save (tests, `skills/proof/`) |

| Story captions | `game/ui/story/story_captions.tscn` | Instanced by `hud.tscn`. After load it scans for nodes with meta `story_beat`; within 7 m of the camera the beat's caption fades in top left (4 s, 0.3 s fades, queues, once per run). Text is `story_lines.tres` (`lines`: marker node name -> text, NEFER edits it), falling back to the marker's meta. Option `story_captions` (Gameplay). Proof: `story/proof/` |
| Story captions | `game/ui/story/story_captions.tscn` | Instanced by `hud.tscn`. After load it scans for nodes with meta `story_beat`; within 7 m of the camera the beat's caption fades in bottom-centre (4 s, 0.3 s fades, queues, once per run). Text is `story_lines.tres` (`lines`: marker node name -> text, NEFER edits it), falling back to the marker's meta. Option `story_captions` (Gameplay). Proof: `story/proof/` |
| Ledger toast | `game/ui/hud/ledger_toast.tscn` (`LedgerToast`, `%LedgerToast` in the HUD) | Top-left, 2.5 s each, max 2 shown, rest queue (cap 8). Hears `ledger_item_found` (all four kinds, `CONTRABAND` included), `ledger_mark_completed` (first Mark turns the newest matching toast into `MARK! +1 POINT`), `arena_started`/`arena_cleared` (holds while any arena runs), `player_respawned` (drops the toasts, keeps the fight hold: the arena restarts without a new `arena_started`), `boss_defeated`/`level_completed` (end every hold). Also holds while `StoryCaptions.is_showing()` (group `story_captions`; same corner). Off with `story_captions`. Reads counts from `Ledger.get_level` and name/`caption` from `remnant_catalog.gd` (no `caption` key yet: name only; NEFER adds it there). Tests/proofs set `toast.ledger`/`toast.catalog`. Proof: `hud/proof/state_ledger_toast_*.tscn` |
| Speedrun timer | `game/ui/hud/speedrun_timer.tscn` | Child of `hud.tscn` (`%SpeedrunTimer`, group `speedrun_timer`). Off by default (`Settings` key `speedrun_timer_enabled`, Options > Gameplay). Counts from HUD ready, stops on `level_completed` and adopts its `time_sec` (same value as the card). `arena_cleared` records splits `A1`, `A2`... and shows one for 2 s. Proof: `hud/proof/speedrun_proof.tscn`. In a proof driver, swap `Settings._shared` in `_init`, not `_ready` (children are ready first) |
| Reduce flashing accessibility option | `game/ui/options/settings.gd`, `options_menu.gd`, `hud/screen_edge_fx.gd`, `health_panel.gd`, `rage_bar.gd` | `Settings` key `reduce_flashing` (default `false`, Options > GAMEPLAY `REDUCE FLASHING`). When on, HUD damage and Rage-ready flashes fade in/out over >= 0.35 s, peak at <= 50% opacity, and screen-edge FX pulses at <= 1 Hz (capped <= 2 Hz); updates live via `settings_changed` |
| Quality Low also cheapens effects | `game/ui/options/settings.gd` (`apply_quality_to_vfx`, `apply_quality_to_compositor`) | `quality` "low" sets `low_quality` on every `ExplosionVfx`/`GoreVfx`/`GunfireVfx` (live and newly added), turns the comic grain pass off and the outline to `LOW_ROBERTS_CROSS` (outline stays on); High restores what the scene had (base kept in node/effect meta). Compositors are read from `WorldEnvironment` and `Camera3D`. Test: `test_options_quality.gd`; proof: `options/proof/quality_proof.tscn` (shot camera x 0 = high, 1 = low) |

## Structure
| Thing | Where |
|---|---|
| HUD scene and one scene per HUD element | `game/ui/hud/` |
| Main menu, comic buttons and page overlay | `game/ui/menu/` |
| Pause menu, death/restart screen | `game/ui/pause/`, `game/ui/death/` |

## Rules
- **References first** (NEFER's quality standard): before building, check `kb/references/` or research games that do this really well, write the breakdown, match its quality in our style, compare side by side (`kb/guides/references.md`). The PR's References section is checked.
- Only change `game/ui/**`.
- The HUD **listens to the event bus**; it never reads player or enemy nodes directly.
- Every action shown as a prompt comes from the input map (`lane:core`), with keyboard and gamepad glyphs.
- **Damage numbers** (DESIGN → Mechanics, art bible → UI): world-space numbers from the `damage`/`weakpoint` events, merged per enemy for rapid fire, toggle and size in options.
- The **skill tree screen** (D-005) lives here: readable at a glance, previews what a node changes, works on controller.
- Options must include: mouse sensitivity, FOV, key rebinding, audio volumes, graphics quality.
- Scale: test at 1280×720 and 2560×1440; nothing overlaps, nothing covers the crosshair. `game/tests/test_hud_layout.gd` enforces it: a new HUD panel goes into its `_panel_rects()` and into `hud/proof/crowded_hud.gd` (a CanvasLayer overlay must also scale itself from 1280×720).
- Proof: a capture of the HUD in the test arena during combat, and each menu screen.

## Contracts this lane uses (to be defined by the orchestrator)
- `event-bus` (health, ammo, mode, Rage, satchels changed, `player_died`), `input-actions` (core), `restart` (group `&"death_screen"`, `Events.restart_requested`, `Events.player_respawned`).

## Gotchas
- A Ledger Secret's id is `l<N>_tool`, not the tool's id: the page maps level -> tool in `ledger_page.gd` `SECRET_TOOLS`; keep it equal to the `tool` values in the level Ledger scenes.
- **Pad B / A:** Godot 4.6's built-in `ui_cancel` has only Escape and `ui_accept` only Enter/Space (no pad button; checked headless in #1087). On the title screen `MainMenu._enter_tree` adds A and B to them and `_exit_tree` removes them, so a screen under the title menu backs out on `ui_cancel` alone. In a level they are on no `ui_*` action: a screen there handles `JOY_BUTTON_B` / `JOY_BUTTON_A` itself (see below), and never add them to the input map globally (it breaks the pause card, death screen and level-clear card). A screen reachable from both (Options, Upgrades) handles both. Godot's `HSlider` ignores d-pad/stick events, so a screen with sliders steps them itself (`OptionsMenu._step_focused_slider`).
- Godot's geometric d-pad search can skip a whole page (down from the Options BINDINGS tab landed on BACK): wire `focus_neighbor_*` explicitly for any long or two-column list (`OptionsMenu._wire_page_focus`).
- Pad-only tests: `test_gamepad_title_menus.gd` pushes `InputEventJoypadButton` through `get_tree().root.push_input()`; flick the stick with `Input.parse_input_event` and a frame between (a pushed motion event does not move focus).
- `test_main_menu.gd` pins the main column's up/down order (Play, Dev arenas, Options, Quit), and the PR guard rejects edits to existing tests: a new main button goes beside one of them (as Level select does), unless the task has `guard:ok`.
- Headless d-pad tests: `get_tree().root.push_input()` an `InputEventAction` for `ui_*` to move focus synchronously (`Input.parse_input_event` waits a frame).
- `agent-tools capture` reads `game/tools/shots/task-<n>.json` (allowed by the PR guard so the proof capture spec stays reproducible).
- `screenshot_rig.gd` captures in `_physics_process`; for `spawn_scene` UI/`CanvasLayer` shots, use `settle_frames >= 4` (2 frames can grab the previous shot's Vulkan framebuffer).
- The project has no stretch mode: a HUD or overlay must scale itself from 1280×720 (see `_fit_to_viewport` in `hud.gd` and `crosshair.gd`).
- A new `class_name` is unknown to the headless tests until `godot --headless --path game --import` has run once. A proof that emits `level_completed` must swap `Progress._shared` for its own file first, or it writes the real save.
- `game/tools/shots/task-<n>.json` is allowed in PRs by `scripts/pr-guard.mjs` (`ALWAYS` list) so proof capture specs can stay committed with the PR.
- The project has no stretch mode: a HUD or menu must scale itself from 1280×720 (see `_fit_to_viewport` in `hud.gd` / `main_menu.gd`). Use `PRESET_TOP_LEFT` on a root `Control` if setting `size = view` directly in `_ready()` so Godot does not warn about non-equal opposite anchors.
- In Godot 4, `Button`'s `"focus"` stylebox draws **on top of button text**; keep `"focus"` as `StyleBoxEmpty` and swap `"normal"` in `focus_entered`/`focus_exited` so focused buttons stay readable with solid fill colours.
- `user://` is shared by every project named "Anomaly" on a machine: keep other content in `settings.cfg` (our sections are prefixed `options.`), and point tests and proofs at their own file.
- `game/tools/shots/task-<n>.json` is allowed in PRs by `scripts/pr-guard.mjs` (`ALWAYS`), so proof-shot specs stay committed with the PR.
- `ScreenshotRig` defaults to `PROCESS_MODE_INHERIT` (pausable): a proof scene that genuinely sets `get_tree().paused = true` must set `get_parent().process_mode = Node.PROCESS_MODE_ALWAYS` when hosted under `ScreenshotRig` (and mark world/HUD children `PROCESS_MODE_PAUSABLE`), or the rig freezes and never captures.
- The project has no stretch mode: a HUD or menu must scale itself from 1280×720 (see `_fit_to_viewport` in `hud.gd` and `pause_menu.gd`).
- The bus has no "current state" query: whoever emits ammo and mode must emit once **after** the HUD is in the tree (the weapon, e.g. with `call_deferred`), or the panel shows `--`.
- `project.godot` stores keyboard bindings in `InputEventKey.physical_keycode` (`keycode == 0`), so `ev.as_text()` returns `"Q (Physical)"`; use `InputGlyphs.get_action_label()` (falls back to `physical_keycode` when headless `DisplayServer` returns `KEY_NONE`).
- Full-screen pause/death overlays that save/restore `Input.mouse_mode` in `_exit_tree()` must clear their saved-mode flag before `change_scene_to_file(main_menu)` so tearing down the old level does not revert the cursor to `MOUSE_MODE_CAPTURED`; mark open-animation tweens `Tween.TWEEN_PAUSE_PROCESS` so they animate while `SceneTree.paused == true`.
- At game start only the `Master` audio bus exists (`project.godot` sets no bus layout). Anything in UI that sets `Music`/`SFX`/`UI` bus state must call `AudioBuses.ensure_loaded()` first, as `Settings.load_and_apply()` does, or it is silently skipped.
- `Settings.TUNE_FIELDS` values are in Tune units; a menu value in other units needs a `TUNE_SCALES` entry (`impact_feel` 100 = 1.0).
- The "Camera shake and hit-stop" slider only reaches code that reads `Tune.data.impact_feel_intensity`. As of #612, `Hurtbox.hit_stop` (weakpoint, parry) does not, and no level instances `vfx/impact_feel/camera_feel.tscn`.
- A GDScript runtime error inside a `test_*` method aborts it with `_failed` still empty, so `run_all.gd` prints PASS: when watching a new test fail, check the output for `SCRIPT ERROR` too.
- Footer hints: `MenuHints.line([[action, "VERB"]], gamepad)` and `MenuHints.track(self, settings, rebuild)` (`ui/menu/menu_hints.gd`) follow the last device and rebinds. Godot's built-in `ui_accept` / `ui_cancel` have no pad button in the map, so `MenuHints` falls back to A / B; the screen must answer pad A / B itself (the main menu now does for B).
- A `MenuHints.track` device starts as keyboard until it sees input. A screen opened by a pad player later must copy `using_gamepad` from another `input_device` group node in `open()` (see `upgrades_screen.gd`, #1853).
- Pad A and B are on no `ui_*` action here (`ui_accept` / `ui_cancel` are keyboard only): every screen handles them itself, or the button is dead on a controller. A screen that steps focus from `_input` must also require `Input.is_action_just_pressed` for stick motion, or one push moves several steps. `test_gamepad_level_menus.gd` walks the in-level screens with pad events only.
- `test_menus_fit_screens.gd` (#1273) lays out every full-screen menu in a `SubViewport` at 6 window sizes and checks bounds, button overlap, clipped text and default focus. A screen scaling by `min(x/1280, y/720)` must also take its content's minimum height into account (see `pause_menu.gd` `_fit_to_viewport`), or its last button falls off a 16:9 screen.
- `Settings` loads a damaged file by type and range (`_is_valid`): a wrong-typed or out-of-range value gets that setting's default, the rest load. Key codes are checked by a `find_keycode_from_string` round trip, because `OS.get_keycode_string()` returns garbage for an out-of-range code instead of an empty string. `ConfigFile.load` prints its own parse error on a garbage file; that is not a `push_error`.
- A `Settings.DEFAULTS` entry that has a `Tune` field must equal `game/core/tuning.tres`: `test_settings_defaults_match_tuning.gd` checks it after `reset_section`. The Options "Reset controls" once set the curve to Linear while the game plays Exponential (#1217).
- The HUD's overlays are their own `CanvasLayer`s, so hiding `%Root` misses them: a new one goes into `OVERLAY_PATHS` in `hud.gd` (and `test_hud_covered_toasts.gd`), or it shows through the pause menu and end cards (#1834).
- `SceneLoader` pauses during a load, and a focus or pad loss in the warm-up opens the new level's pause card. It stays paused only for nodes in group `pause_menu` whose `is_menu_open()` is true (#1902).
