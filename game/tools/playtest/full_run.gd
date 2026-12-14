extends Node
## #2119: one run from the splash to the credits and back to the title, with nobody at the keyboard.
##   godot --path game res://tools/playtest/full_run.tscn -- [--fast] [--watch] [--out=<abs dir>]
## Without `--fast` the bot fights the arenas and the boss; with it each wave is killed through the
## normal damage path once it has spawned. `--watch` plays the opening instead of skipping it.
## Writes `full_run.md` (the table) and one picture per stage (not headless) into `--out`.
## A stage that makes no progress for 60 s stops the run, with its name, and exit code 1.
## Saves go to their own folder, wiped at the start: the player's own are never touched.

const LogScript := preload("res://tools/playtest/full_run_log.gd")
const WalkerScript := preload("res://tools/playtest/full_run_walker.gd")

const MENU_PATH := "res://ui/menu/main_menu.tscn"
const BOSS_PATH := "res://levels/boss/boss_stage.tscn"
const SAVE_DIR_NAME := "Godot/app_userdata/Anomaly_full_run"
const SKIP_HOLD_S := 1.0
const POPUP_EVERY_S := 0.8
const PICTURE_AFTER_S := 1.0
const KILL_EVERY_S := 0.5
const LETHAL := 1000000.0
const MIN_FRAMES := 10
const MARKER_M := 1.2
const DOORS_S := 2.0
## Route markers for the walks a straight line cannot do, by the arena walked to: the piece whose space
## the points are in, and the points (feet). Rigger's Gap: the grapple pickup, then over the take-off lip
## and out of the trench by its ramp, as a player who misses the swing does.
const ROUTES: Dictionary = {
	# Round the fallen tram, which is solid.
	&"l3_a2_overpass_plaza": ["A1SlantedBazaar", [Vector3(-4.0, -0.8, -17.8), Vector3(0.0, -1.2, -27.3)]],
	&"l2_a1_crusher_pit": ["RiggersGap", [Vector3(0.0, 0.0, -52.0), Vector3(0.0, 0.0, -66.0),
			Vector3(-6.0, 0.5, -72.0), Vector3(7.0, 0.0, -108.0),
			Vector3(7.0, -10.0, -119.0), Vector3(7.0, 0.0, -153.0)]],
}

## Once, with whether the chain reached the title again.
signal finished(ok: bool)

## Off when a test runs the chain inside its own tree.
var quit_when_done: bool = true
var log_book := LogScript.new()
var fast: bool = false
var watch: bool = false
var out_dir: String = "user://full_run_out"

var _walker := WalkerScript.new()
var _last_usec: int = 0
var _popup_left: float = 0.0
var _kill_left: float = 0.0
var _boss_dead: bool = false
var _deaths: int = 0
var _index: int = 0
var _real_dir_name: String = ""
## Keys to let go of, as keycode -> seconds left.
var _held: Dictionary = {}


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--fast":
			fast = true
		elif arg == "--watch":
			watch = true
		elif arg.begins_with("--out="):
			out_dir = arg.substr("--out=".length())
	if not _use_own_saves():
		get_tree().quit(1)
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = -20
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.player_died.connect(_on_player_died)
	log_book.hook()
	# Under the root, so it outlives every scene change.
	_start.call_deferred()


func _start() -> void:
	var tree: SceneTree = get_tree()
	if get_parent() != tree.root:
		get_parent().remove_child(self)
		tree.root.add_child(self)
	if tree.current_scene == self:
		tree.current_scene = null # started by its own scene: the first scene change would free it
	var ok: bool = await _run()
	_walker.release()
	_walker.free_map()
	log_book.unhook()
	_write_report(ok)
	get_tree().paused = false
	ProjectSettings.set_setting("application/config/custom_user_dir_name", _real_dir_name)
	# Deferred, so whoever awaits it may free this node.
	finished.emit.call_deferred(ok)
	if quit_when_done:
		get_tree().quit(0 if ok and log_book.total_errors() == 0 else 1)


func _on_boss_defeated() -> void:
	_boss_dead = true


func _on_player_died() -> void:
	_deaths += 1


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _last_usec != 0:
		log_book.frame(float(now - _last_usec) * 0.001)
	_last_usec = now


# --- The chain -------------------------------------------------------------------------------------------------

func _run() -> bool:
	var tree: SceneTree = get_tree()
	log_book.begin("splash")
	tree.change_scene_to_file(MENU_PATH)
	if not await _until(func() -> bool: return _scene_path() == MENU_PATH):
		return _give_up("the title never loaded")
	var splash: Node = get_node(^"/root/Splash").call(&"maybe_show", MENU_PATH)
	if splash == null:
		return _give_up("no splash")
	var splash_ref: WeakRef = weakref(splash)
	await _seconds(1.0)
	_picture()
	# A key after the splash has ended by itself would land on the title and press NEW GAME.
	if splash_ref.get_ref() != null:
		_tap(KEY_ENTER)
	if not await _until(func() -> bool: return splash_ref.get_ref() == null):
		return _give_up("the splash did not end on a key press")
	_end()

	log_book.begin("title")
	await _seconds(1.0)
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus == null:
		# A direction key puts the focus on the first button, as it does for a player.
		log_book.note("no button had the focus, pressed W")
		_tap(KEY_W)
		await _seconds(0.5)
		focus = get_viewport().gui_get_focus_owner()
	if not (focus is Button) or (focus as Button).text != "NEW GAME":
		return _give_up("the focused control is %s, not NEW GAME" % ("nothing" if focus == null else str(focus.get(&"text"))))
	_picture()
	_tap(KEY_ENTER)
	if not await _until(func() -> bool: return _opening() != null or _level_path() != ""):
		return _give_up("NEW GAME started nothing")
	_end()

	log_book.begin("opening (%s)" % ("watched" if watch else "skipped by holding a key"))
	await _seconds(PICTURE_AFTER_S)
	_picture()
	if not watch:
		_key(KEY_SPACE, true)
		await _seconds(SKIP_HOLD_S)
		_key(KEY_SPACE, false)
	if not await _until(func() -> bool: return _opening() == null and _level_ready(), Callable(),
			func() -> Variant: return _opening_panel()):
		return _give_up("the opening never handed over to Level 1")
	_end()

	log_book.begin("flyover")
	if not await _until(func() -> bool: return tree.current_scene.get_node_or_null(^"Flyover") == null):
		return _give_up("the flyover never landed")
	_end()

	var number: int = 1
	while _level_path() != BOSS_PATH:
		if not await _play_level("L%d" % number):
			return false
		number += 1
	return await _play_boss()


func _play_level(label: String) -> bool:
	var level: Node = get_tree().current_scene
	var path: String = level.scene_file_path
	var exit := level.get_node_or_null(^"LevelExit") as LevelExit
	var card := level.get_node_or_null(^"LevelClearScreen") as LevelClearScreen
	if exit == null or card == null:
		log_book.begin(label)
		return _give_up("%s has no LevelExit or LevelClearScreen" % path)
	_walker.bake(level)
	for arena_id: StringName in exit.required_arena_ids:
		var arena: Arena = _find_arena(level, arena_id)
		log_book.begin("%s walk to %s" % [label, arena_id])
		if arena == null:
			return _give_up("no arena %s in %s" % [arena_id, path])
		var trigger := arena.get_node_or_null(arena.trigger_volume_path) as Node3D
		if trigger == null:
			trigger = arena.get_node_or_null(^"TriggerVolume") as Node3D
		if not await _follow_markers(level, arena_id):
			return _give_up("cannot reach a route marker: player at %s" % _player_spot())
		if not await _walk(trigger.global_position, func() -> bool: return arena.is_active() or arena.is_cleared()):
			return _give_up("cannot reach the arena: player at %s, trigger at %s" % [_player_spot(), trigger.global_position])
		_end()
		if not await _fight(label, level, arena):
			return false
		# The doors take a moment to open, and the route map reads their colliders.
		await _seconds(DOORS_S)
		_walker.bake(level)
	log_book.begin("%s walk to the exit" % label)
	if not await _walk(exit.global_position, func() -> bool: return card.is_open()):
		return _give_up("cannot reach the exit: player at %s, exit at %s" % [_player_spot(), exit.global_position])
	_end()

	log_book.begin("%s level cleared" % label)
	await _seconds(2.0)
	_picture()
	_tap(KEY_ENTER)
	if not await _until(func() -> bool: return _level_ready() and _level_path() != path):
		return _give_up("NEXT LEVEL did not load the next level")
	_end()
	return true


func _fight(label: String, level: Node, arena: Arena) -> bool:
	log_book.begin("%s arena %s" % [label, arena.resolved_arena_id()])
	var bot: BotRunner = null
	var deaths: int = _deaths
	if not fast:
		bot = BotRunner.new()
		bot.attached_world = level
		bot.attached_arena = arena
		bot.max_duration_s = 600.0
		add_child(bot)
		bot.start_run()
	var done: bool = await _until(func() -> bool: return arena.is_cleared(),
			func(delta: float) -> void:
				if fast:
					_kill_wave(arena, delta),
			func() -> Variant: return [arena.get_current_wave(), arena.get_alive_enemy_count(), _enemy_health(arena)])
	if bot != null:
		bot.stop_run(false)
		bot.queue_free()
	if _deaths > deaths:
		log_book.note("died %d times" % (_deaths - deaths))
	if not done:
		return _give_up("wave %d of %d, %d enemies left" % [arena.get_current_wave(), arena.get_wave_count(),
				arena.get_alive_enemy_count()])
	_end()
	return true


func _play_boss() -> bool:
	var stage: Node = get_tree().current_scene
	var hall: Node = stage.get_node(^"BossHall")
	var trigger := hall.get_node(hall.get(&"fight_trigger_path") as NodePath) as Node3D
	log_book.begin("boss walk in")
	_walker.bake(stage)
	if not await _walk(trigger.global_position, func() -> bool:
			var heart: BossController = _find_boss(stage)
			return heart != null and heart.current_phase() >= 1):
		return _give_up("cannot reach the fight: player at %s" % _player_spot())
	_end()

	log_book.begin("boss")
	var bot: BossBot = null
	var deaths: int = _deaths
	if not fast:
		bot = BossBot.new()
		bot.hall_scene = BOSS_PATH
		bot.attached_world = stage
		bot.max_duration_s = 900.0
		add_child(bot)
		bot.start_run()
	var done: bool = await _until(func() -> bool: return _boss_dead,
			func(delta: float) -> void:
				if fast:
					_kill_boss(_find_boss(stage), hall, delta),
			func() -> Variant: return _boss_progress(stage))
	if bot != null:
		bot.stop_run(false)
		bot.queue_free()
	if _deaths > deaths:
		log_book.note("died %d times" % (_deaths - deaths))
	if not done:
		return _give_up("the Heart is still alive: %s" % str(_boss_progress(stage)))
	_end()

	var stage_id: int = stage.get_instance_id()
	log_book.begin("closing")
	if not await _until(func() -> bool: return _closing_second(stage_id) >= 0):
		return _give_up("no closing cinematic")
	await _seconds(8.0)
	_picture()
	if not await _until(func() -> bool: return _closing_second(stage_id) < 0, Callable(),
			func() -> Variant: return _closing_second(stage_id)):
		return _give_up("the closing never ended")
	_end()

	log_book.begin("credits")
	if not await _until(func() -> bool: return _scene_path() == MENU_PATH, Callable(),
			func() -> Variant: return _credits_place(stage_id)):
		return _give_up("the credits never returned to the title")
	_end()

	log_book.begin("title again")
	await _until(func() -> bool: return not bool(get_node(^"/root/SceneLoader").call(&"is_loading")))
	await _seconds(2.0)
	_end()
	return true


# --- Driving ---------------------------------------------------------------------------------------------------

## Ticks until `done`, answering whatever pops up. False once `progress` has not changed for 60 s.
func _until(done: Callable, tick: Callable = Callable(), progress: Callable = Callable()) -> bool:
	while not done.call():
		await get_tree().physics_frame
		var delta: float = 1.0 / Engine.physics_ticks_per_second
		_release_held(delta)
		_answer_popups(delta)
		if tick.is_valid() and not get_tree().paused:
			tick.call(delta)
		if not log_book.has_picture() and log_book.stage_seconds() >= PICTURE_AFTER_S:
			_picture()
		if log_book.stuck(progress.call() if progress.is_valid() else 0):
			return false
	return true


func _follow_markers(level: Node, arena_id: StringName) -> bool:
	if not ROUTES.has(arena_id):
		return true
	var piece := level.get_node_or_null(NodePath(String(ROUTES[arena_id][0]))) as Node3D
	if piece == null:
		return false
	for local: Vector3 in ROUTES[arena_id][1]:
		var marker: Vector3 = piece.global_transform * local
		if not await _walk(marker, func() -> bool: return _at(marker)):
			log_book.note("marker %s not reached" % str(marker.snapped(Vector3.ONE * 0.1)))
			return false
	return true


func _at(marker: Vector3) -> bool:
	var player: CharacterBody3D = _player()
	if player == null:
		return false
	var to: Vector3 = marker - player.global_position
	return Vector2(to.x, to.z).length() <= MARKER_M and absf(to.y) <= 2.0


## Walks until `done`. Progress is getting at least a metre nearer than before.
func _walk(goal: Vector3, done: Callable) -> bool:
	var best: Array[float] = [INF]
	var ok: bool = await _until(done,
			func(delta: float) -> void:
				var player: CharacterBody3D = _player()
				if player != null and player.get(&"input_enabled") != false:
					_walker.step(player, goal, delta),
			func() -> Variant:
				var player: CharacterBody3D = _player()
				if player != null and player.global_position.distance_to(goal) < best[0] - 1.0:
					best[0] = player.global_position.distance_to(goal)
				return best[0])
	_walker.release()
	return ok


func _seconds(seconds: float) -> void:
	var until: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	var frames: int = 0
	# Drawn frames too, not only the clock: input lands on the next frame, and one load frame can be seconds long.
	while Time.get_ticks_msec() < until or frames < MIN_FRAMES:
		await get_tree().process_frame
		frames += 1
		_release_held(get_process_delta_time())


## Entrance cards, tutorials and item screens close on a key; the death screen on its focused Restart;
## a pause card (the window lost focus) on Escape.
func _answer_popups(delta: float) -> void:
	_popup_left -= delta
	var tree: SceneTree = get_tree()
	if not tree.paused or _popup_left > 0.0 or tree.current_scene == null:
		return
	if bool(get_node(^"/root/SceneLoader").call(&"is_loading")) or _opening() != null:
		return
	for end_screen: String in ["LevelClearScreen", "EndingScreen"]:
		var card: Node = tree.current_scene.get_node_or_null(end_screen)
		if card != null and bool(card.call(&"is_open")):
			return
	_popup_left = POPUP_EVERY_S
	for node: Node in tree.get_nodes_in_group(&"pause_menu"):
		if bool(node.call(&"is_menu_open")):
			log_book.note("closed a pause card")
			_tap(KEY_ESCAPE)
			return
	_tap(KEY_ENTER)


func _kill_wave(arena: Arena, delta: float) -> void:
	_kill_left -= delta
	if _kill_left > 0.0:
		return
	_kill_left = KILL_EVERY_S
	for enemy: Node3D in arena.get_alive_enemies():
		var health: Damageable = arena.call(&"_find_damageable", enemy) as Damageable
		if health != null:
			health.apply_damage(LETHAL, _player(), true)


func _enemy_health(arena: Arena) -> int:
	var total: float = 0.0
	for enemy: Node3D in arena.get_alive_enemies():
		var health: Damageable = arena.call(&"_find_damageable", enemy) as Damageable
		if health != null:
			total += health.health
	return int(total)


## The live weakpoints of the running phase take a lethal hit each, and so do the adds.
func _kill_boss(boss: BossController, hall: Node, delta: float) -> void:
	_kill_left -= delta
	if boss == null or _kill_left > 0.0:
		return
	_kill_left = KILL_EVERY_S
	var adds: Node = hall.get_node_or_null(^"Enemies")
	if adds != null:
		for enemy: Node in adds.get_children():
			var health: Damageable = Damageable.find_on(enemy)
			if health != null:
				health.apply_damage(LETHAL, _player(), true)
	if boss.is_in_window():
		return
	var parts: Array[Node] = []
	match boss.current_phase():
		1:
			for arm: BossArm in boss.arms:
				if not arm.is_destroyed():
					parts.append(arm.joint_hurtbox)
		2:
			for i: int in 3:
				parts.append(boss.core.get_valve_hitbox(i))
		3:
			if boss.is_iris_stage():
				parts.append(boss.core.get_iris_hitbox())
			else:
				for cable: BossCable in boss.cables:
					if not cable.is_cut():
						parts.append(cable.anchor)
	for part: Node in parts:
		if part is Hurtbox:
			(part as Hurtbox).hit(LETHAL, _player())


func _boss_progress(stage: Node) -> Variant:
	var heart: BossController = _find_boss(stage)
	if heart == null:
		return -1
	return [heart.current_phase(), heart.remaining_in_phase(1), heart.remaining_in_phase(2),
			heart.remaining_in_phase(3), heart.is_iris_stage()]


## The closing cinematic's whole second, or -1 when there is none.
func _closing_second(stage_id: int) -> int:
	var stage := instance_from_id(stage_id) as Node
	var closing: Node = null if stage == null else stage.get_node_or_null(^"ClosingCinematic")
	return -1 if closing == null else int(closing.get(&"elapsed_s"))


## How far the credits have rolled, in hundreds of pixels.
func _credits_place(stage_id: int) -> int:
	var stage := instance_from_id(stage_id) as Node
	if stage == null:
		return -1
	var ending := stage.get_node_or_null(^"EndingScreen") as EndingScreen
	if ending == null or not ending.get_credits_screen().visible:
		return -2
	return int(ending.get_credits_screen().get_scroll().get_v_scroll_bar().value / 100.0)


# --- Input, scene and saves ------------------------------------------------------------------------------------

func _key(code: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = down
	Input.parse_input_event(event)
	# The headless display server never hands events on to the window, so screens would not see them.
	if DisplayServer.get_name() == "headless":
		Input.flush_buffered_events()
		get_tree().root.push_input(event)


## Down now, up a few ticks later (screens act on the release).
func _tap(code: Key) -> void:
	_key(code, true)
	_held[code] = 0.1


func _release_held(delta: float) -> void:
	for code: Key in _held.keys():
		_held[code] -= delta
		if _held[code] <= 0.0:
			_held.erase(code)
			_key(code, false)


func _scene_path() -> String:
	var scene: Node = get_tree().current_scene
	return scene.scene_file_path if scene != null else ""


func _level_path() -> String:
	var path: String = _scene_path()
	return path if path.begins_with("res://levels/") else ""


func _level_ready() -> bool:
	return _level_path() != "" and not bool(get_node(^"/root/SceneLoader").call(&"is_loading")) and _player() != null


func _opening() -> OpeningRun:
	return get_tree().root.get_node_or_null(^"OpeningRun") as OpeningRun


func _opening_panel() -> int:
	var run: OpeningRun = _opening()
	return -1 if run == null or run.player == null else run.player.index


func _player() -> CharacterBody3D:
	var scene: Node = get_tree().current_scene
	if scene == null:
		return null
	var player := scene.get_node_or_null(^"Player") as CharacterBody3D
	return player if player != null else scene.get_node_or_null(^"BossHall/Player") as CharacterBody3D


func _player_spot() -> String:
	var player: CharacterBody3D = _player()
	return "nowhere" if player == null else str(player.global_position.snapped(Vector3.ONE * 0.1))


func _find_arena(root: Node, arena_id: StringName) -> Arena:
	if root is Arena and (root as Arena).resolved_arena_id() == arena_id:
		return root as Arena
	for child: Node in root.get_children():
		var found: Arena = _find_arena(child, arena_id)
		if found != null:
			return found
	return null


func _find_boss(root: Node) -> BossController:
	if not is_instance_valid(root):
		return null
	if root is BossController:
		return root as BossController
	for child: Node in root.get_children():
		var found: BossController = _find_boss(child)
		if found != null:
			return found
	return null


## A fresh save folder of its own (`user://` is read from these settings on every use).
func _use_own_saves() -> bool:
	_real_dir_name = String(ProjectSettings.get_setting("application/config/custom_user_dir_name"))
	ProjectSettings.set_setting("application/config/custom_user_dir_name", SAVE_DIR_NAME)
	var root: String = OS.get_user_data_dir()
	if not root.ends_with("Anomaly_full_run"):
		printerr("[full_run] could not move the save folder, stopping: %s" % root)
		return false
	DirAccess.make_dir_recursive_absolute(root)
	for folder: String in [root.path_join("saves"), root.path_join("saves_headless"), root]:
		var dir: DirAccess = DirAccess.open(folder)
		if dir == null:
			continue
		for file: String in dir.get_files():
			dir.remove(file)
	return true


# --- Report ----------------------------------------------------------------------------------------------------

func _end() -> void:
	if not log_book.has_picture():
		_picture()
	var row: Dictionary = log_book.end()
	print("[full_run] %-44s %6.1f s  worst %5.0f ms  errors %d  %s" % [row["name"], row["seconds"], row["worst_ms"],
			row["errors"], row["note"]])
	_index += 1


func _give_up(reason: String) -> bool:
	_picture()
	log_book.end(reason)
	print("[full_run] %s" % log_book.failure)
	return false


func _picture() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var image: Image = get_viewport().get_texture().get_image()
	if image == null:
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var file: String = "%02d_%s.jpg" % [_index, log_book.stage_name().validate_filename().replace(" ", "_")]
	image.save_jpg(out_dir.path_join(file), 0.85)
	log_book.set_picture(file)
	# Writing it is this tool's own cost, not the game's frame.
	_last_usec = 0


func _write_report(ok: bool) -> void:
	var lines: PackedStringArray = ["# Full run (%s)" % ("fast" if fast else "bot"), "",
			"Result: %s" % ("reached the title again" if ok else log_book.failure), "", log_book.table(), ""]
	for text: String in log_book.counter.errors:
		lines.append("- ERROR: %s" % text)
	for text: String in log_book.counter.warnings:
		lines.append("- warning: %s" % text)
	var report: String = "\n".join(lines) + "\n"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	var file: FileAccess = FileAccess.open(out_dir.path_join("full_run.md"), FileAccess.WRITE)
	if file != null:
		file.store_string(report)
	print(report)
