# Godot rules

Verified for Godot 4.6.x, 2026-12-06. Fix anything that turns out wrong for our version.

## Gotchas that bite immediately
- **Check APIs against 4.6, not memory.** Recent changes: D3D12 is the default renderer backend on Windows; glow is applied before tonemapping (4.6); Shader Baker, SMAA 1x and the stencil buffer arrived in 4.5; shader texture types moved from `Texture2D` to `Texture` (4.4); variadic arguments (`...`) and `@abstract` exist. Unsure an API exists? Check the docs for 4.6 before using it.
- **`--headless` does not render.** It runs with a dummy renderer: viewport textures are null and `save_png` fails silently while the log still looks fine. Use `--headless` for logic and tests only. For screenshots see `proof-capture.md`.
- **Searching code with ripgrep:** there is no `gdscript` file type. Use a glob (`-g "*.gd"`).
- **Headless export on Windows may not set an exit code.** Check that the output file exists instead of trusting the exit code.
- **Paths:** always `res://` paths in code and scenes, never absolute OS paths. Folder and file names in `snake_case`.
- **Custom `class_name` in autoloads on fresh checkouts (Godot 4.6.2):** running `--headless --script` before the editor builds `.godot/global_script_class_cache.cfg` fails to resolve custom `class_name` types referenced directly in autoload scripts (and in tests/scenes referencing newly added scripts). Type cross-file references via `const MyClass := preload("res://path/to/my_class.gd")` instead.
- **Headless dummy renderer shader inspection (Godot 4.6.2):** `Shader.get_shader_uniform_list()` returns `[]` under `--headless` (dummy renderer); validate uniform declarations against `shader.code` in headless tests.
- **Auto-generated `.uid` sidecars (Godot 4.6.2):** running non-headless Godot (e.g. `screenshot_rig` / `agent-tools capture`) creates `.uid` files next to loaded scripts/shaders across `game/`; headless runs do not. Keep `.uid` cleanup/ignore rules in mind so `git add -A` does not pull out-of-lane `.uid` files into a PR.
- **Commit `.uid` files** (Godot writes one next to every script and shader) in the same commit as the file they belong to. Never delete or regenerate another lane's `.uid`. When you move or rename a script or shader, move its `.uid` with it.
- **Stray `.uid` files (#976):** main carries a `.uid` for every script and shader, so a new `.uid` next to a script that already exists on main is Godot noise. `agent-tools precheck` removes those (and resets other lanes' generated files); only `.uid` files for scripts your PR adds are kept. Self-check: `node scripts/agent-tools.mjs uid-selfcheck`.
- **Custom `class_name` on fresh checkouts or stale caches (Godot 4.6.2):** running `--headless --script` (including `tests/run_all.gd`) before `--import` refreshes `.godot/global_script_class_cache.cfg` fails to resolve newly added `class_name` types referenced directly in autoloads or other scripts (e.g. `Hurtbox`, `Damageable`). In autoloads and cross-file references that headless tests execute, alias via `const MyClass := preload("res://path/to/my_class.gd")` (valid for types, `@export`, `is`/`as`, and static calls).
- **Typed arrays & `Object.set()` / `Dictionary.assign()` (Godot 4.6.2):** calling `obj.set("typed_array", [item])` with an untyped Array literal is rejected on `@export var typed_array: Array[T]`; append to `(obj.get("typed_array") as Array)` or pass a typed array instead, and use `target_dict.assign(source_dict)` when copying typed `Dictionary[K, V]` values.
- **Creating a shared manager from a child's `_ready()` (Godot 4.6):** for nodes saved in a level, `current_scene.add_child()` fails ("Parent node is busy setting up children"). Use `add_child.call_deferred()` and cache the pending instance in a `static var`, or each caller makes its own orphan. Tests that build enemies after the level is in the tree miss this.
- **Nullable `Variant` with `bool()` (Godot 4.6.2):** calling `bool(node.get(&"prop"))` when `prop` does not exist (`null`) fails at runtime with `Invalid call. Nonexistent 'bool' constructor`. Compare with `== true` instead.
- **`_ready()` in tests (#1686):** a test file's first `tree.root.add_child()` can run before the root is ready, so `_ready()` has not run yet and the node looks empty. `await tree.process_frame` after adding it.
- **Aim checks in tests (#1295):** the player camera shakes (`CameraFeel`, #650), also from the shot being tested. Measure shot angles from the `weapon_fired` origin and direction, never from `camera.global_position` after the shot.
- **Freeing a listener while its signal is being emitted (#832):** a node removed from the tree during an `emit` still gets that emission, because Godot calls a copy of the connection list; disconnecting in `_exit_tree` is too late. Guard the handler with `is_inside_tree()`.
- **`NOTIFICATION_PREDELETE` on a `RefCounted`/`Resource` (#1822):** its own script methods can't be called any more ("on a null instance"), but member variables still read. Do the cleanup (free RIDs) directly inside `_notification`.

- **A coloured omni near a flat surface, in the comic shader (#2036):** the light bands turn its falloff into a hard-edged disc on the table. To tint only the subject, give the light a `light_cull_mask` and the subject that layer.

## GDScript style
- Static typing everywhere: `var hp: float = 100.0`, `func hit(amount: float) -> void:`, typed arrays `Array[Enemy]`.
- One `class_name` per file; file name is the class in snake_case.
- Order inside a file: `class_name`, `extends`, consts/enums, signals, `@export` vars, public vars, private `_vars`, `@onready` vars, built-in callbacks, public methods, private methods, `_on_` signal handlers.
- `@onready var x: Type = %UniqueName`. Never look up nodes inside `_process`.
- `@export` tunables with ranges (`@export_range`), grouped with `@export_group`.
- `await` for async; no more than ~3 chained awaits.
- Names: `PascalCase` classes, `snake_case` functions and variables, `SCREAMING_SNAKE` constants, signals in past tense (`health_changed`, `died`).

## Architecture
- Composition over inheritance (max ~3 levels). Behaviour lives in child component nodes (`Health`, `Hitbox`).
- Scenes are self-contained and reusable; one root, one job; shallow trees.
- **Signals go up, method calls go down.** Connect signals in code in `_ready()`, never in the editor (editor connections are invisible in diffs and reviews).
- Autoloads only for the event bus, game state, save data and audio. No scene-specific references in them. Adding or changing one is a `lane:core` task.
- Data-driven content (weapon stats, enemy stats, wave tables) goes in custom `Resource` classes saved as `.tres`, not dictionaries or hard-coded numbers.
- Cross-lane communication only through what the **Contracts** issue defines.
- State machines: `enum` + `match` for simple ones; node-per-state for complex ones.

## Scenes and merges
- `.tscn` files merge badly. Prefer building variation in code or `.tres` resources over large hand-edited scenes.
- Never edit a scene owned by another lane; instance it instead.
- Keep `project.godot` changes to `lane:core` tasks.

## Performance
- Keep `_process` / `_physics_process` light; `set_process(false)` when idle. Movement in `_physics_process`, visuals in `_process`.
- Pool frequently spawned things (projectiles, impacts, fodder enemies).
- `Tween` for interpolation; `VisibleOnScreenNotifier3D` to cull; `MultiMeshInstance3D` for many identical meshes.
- `StringName` (`&"name"`) for hot string comparisons.
- Frame budget at 60 fps is ~16.6 ms. Rough GPU split: geometry 4–6, lighting 2–3, shadows 2–3, VFX 1–2, post 1–2, UI under 1.

## Rendering and shaders
- Web builds (the Play button) use the **Compatibility** renderer: no compute shaders, simpler post. Anything that must work in the web build has to work there.
- In a web build, `Decal` nodes draw nothing (use a flat quad, as `vfx/gore/gore_vfx.gd` does), and sounds use sample playback, so bus effects such as limiters don't apply to them; `AudioStreamSynchronized` stays on stream playback and goes silent while the main thread hitches (measured in Edge, #797).
- Shader names `<type>_<category>_<name>.gdshader`. Use `uniform` hints (`source_color`, `hint_range`) and `group_uniforms`.
- GPU particles for large counts, CPU particles under ~50 or for Compatibility. Set `visibility_aabb`.
- A code-made one-shot `CPUParticles3D`: set `emitting = false`, set `position` **before** `add_child`, then `emitting = true`. Setting `global_position` after it has started can leave the whole burst at the world origin (verified 4.6.2, 2026-12-14).
- Avoid texture reads in loops, per-pixel branching (use `mix`/`step`), and unsorted transparent overdraw.

## Review will flag
Untyped code · node lookups in `_process` · deep inheritance · editor-connected signals · string compares where an enum or `StringName` fits · dictionaries for structured data · god-object autoloads · forgetting `queue_free()`.

## Time limits
A limit kept with `Time.get_ticks_msec()` runs on while the game is paused. Count it down from a pausable node's `_physics_process` delta.

## Skeleton-driven nodes
A `BoneAttachment3D` only catches up with its bone at the end of the frame. To place something on a posed part in the same frame (a hitbox after a manual `AnimationTree.advance`), build the transform from `Skeleton3D.get_bone_global_pose()`, as `BruteVisual._follow_hitbox` does.

## Giving the player a tool in a test
`ToolUnlocks.unlock()` emits `Events.tool_unlocked`, which opens the ITEM OBTAINED card and pauses the tree until a key is pressed: the player then stands still and every check reads as "nothing happened". Use `start_with()`, which emits nothing.

## Meshes built in code
Godot's front faces are **clockwise** seen from outside. A code-built tube wound the other way still lights plausibly but shows only its far inside (rings around it look like empty hoops).

## Thin glowing parts and the ink outline
The comic outline compositor runs after the opaque pass, so a tube or wire only a few pixels wide is inked solid black, emissive or not. Draw it in the transparent pass (an unshaded shader that writes `ALPHA`), as `art/props/title_sign/title_arc.gdshader` does.

## Keeping only the player out
Bullets, the grapple and several enemy sight lines ray-cast with every layer, so no collision layer is "player only": a blocker body stops shots too. Move the player back from a script instead (`levels/props/chute_keep_out.gd`, #2221).

## Freezing the player
`PROCESS_MODE_DISABLED` on the player also stops `Camera/CameraFeel` (no shake at all), while `Player/Look` sets itself to ALWAYS and keeps turning the view. For a watch-only moment also set `input_enabled = false` and give `CameraFeel` `PROCESS_MODE_PAUSABLE` (`levels/boss/boss_death_sequence.gd`, #2329).
