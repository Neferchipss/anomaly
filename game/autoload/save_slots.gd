extends Node
## Autoload `SaveSlots` (#1952). One save holds the whole campaign at a checkpoint: the level, the arena the
## player was in, the arenas already cleared, the player's health, ammo, Rage and satchels there, play time, the
## date, and the save files of Skills, Progress, the Ledger, feats, Bad Ideas and the Codex. Options stay global.
##
## Slot 0 is the autosave: written on entering and on clearing an arena and on finishing a level, and on the
## first launch to take over the loose files of older builds. Slots 1 to 5 are the player's own (pause menu SAVE GAME).
## Loading never starts mid-fight: the player stands at the start of the arena they were in, with every earlier
## arena cleared and its doors open. Only a level scene that is the current scene counts, so tests and dev rooms
## never write a slot.

## A slot was written (autosave or manual). The HUD shows its SAVED mark on it.
signal saved(slot: int)

const AUTOSAVE := 0
## Manual slots are 1..SLOT_COUNT.
const SLOT_COUNT := 5
## Save format written by this build.
const FORMAT := 1
## In `dir` once the first launch check for loose files is done: a later launch never takes them over again.
const MIGRATED_MARKER := "loose_files_checked"
const DIR := "user://saves"
## Save key for the level's clock, so a resumed level keeps its real time (#2111, the boss stage #2127).
const LEVEL_TIME_KEY := "level_time_s"
## The scripts that time a level: each has `elapsed_s` and `time_known`.
const LEVEL_CLOCK_SCRIPTS: Array[String] = ["res://levels/level1/level_exit.gd", "res://levels/boss/boss_stage.gd"]
const HEADLESS_DIR := "user://saves_headless"
## The save files one slot carries, by key. Settings are not among them: options stay global.
const FILE_KEYS: Array[String] = ["skills", "progress", "ledger", "feats", "bad_ideas", "codex"]
const MENU_SCRIPT_PATH := "res://ui/menu/main_menu.gd"
## Its order is remembered for the whole run of the game, so NEW GAME clears it.
const ICED_TEA_SCRIPT_PATH := "res://levels/level3/l3_iced_tea.gd"
## Frames after a level scene arrives before its player is moved: the spawner and the health node's deferred
## first checkpoint run in the first one.
const SETTLE_FRAMES := 2

const ProgressScript := preload("res://player/progress.gd")
const FeatTrackerScript := preload("res://player/feats/feat_tracker.gd")
const ToolUnlocksScript := preload("res://player/tool_unlocks.gd")
const ToolPickupScript := preload("res://pickups/tool_pickup.gd")
## Saves written before the tools were stored (#1986): what Level 2 has handed out by the arena saved in.
const LEVEL_2_PATH := "res://levels/level2/level_2.tscn"
const LEVEL_2_TOOLS_BY_ARENA: Dictionary = {
	"l3_a1_slanted_bazaar": ["volley"], "l3_a2_overpass_plaza": ["volley", "satchel"],
}

## Folder of the slot files. Left empty it is `DIR` (`HEADLESS_DIR` in headless runs). Tests set their own.
var dir: String = ""
## The save files by key (`FILE_KEYS`). Left empty they are the running game's own. Tests set their own.
var file_paths: Dictionary = {}
## Called after a load or a new game puts the files back. Left invalid it reloads the autoloads that keep
## save state in memory (Skills, Ledger, Bad Ideas, Codex, Progress); feats are read by each level's tracker.
var reload_systems: Callable = Callable()
## Called with a level path to go there. Left invalid it is `SceneLoader.go`. Tests set their own.
var change_scene: Callable = Callable()

## Whether checkpoints write the autosave. Off in headless runs (tests, bots), so a test that walks through a
## level never leaves a save behind for the next one; tests of the autosave turn it on.
var autosave_enabled: bool = DisplayServer.get_name() != "headless"

## Seconds played, counted while a level is the current scene and the tree runs.
var play_time_s: float = 0.0
## The level scene being played, "" outside levels.
var level_path: String = ""
## The arena the player was last in, "" before the first one of this level.
var arena_id: String = ""
## Arenas cleared in this level, in the order they were cleared.
var cleared: Array[String] = []
## Player state at the last checkpoint (`health`, `ammo`, `rage`, `satchels`, `tools`, `spawn`).
var checkpoint: Dictionary = {}
## The last checkpoint as a full save: what SAVE GAME writes.
var last_capture: Dictionary = {}

var _pending: Dictionary = {}
## The manual slot loaded last, until a real autosave: the autosave does not hold its level and arena yet, so
## partial autosaves build on this instead. Empty otherwise.
var _loaded: Dictionary = {}
## True from choosing a level row behind the autosave's level (#2346): the autosave then keeps its place and
## clocks and only takes the files.
var _replaying: bool = false
## True while `apply_resume` clears the saved arenas again: their `arena_cleared` is not a new checkpoint.
var _resuming: bool = false
## True from an arena's start to its clear: a skill change then waits for the clear's autosave.
var _in_fight: bool = false
## True while a load or a new game swaps the files in, so the systems' own change signals don't save back.
var _swapping: bool = false
## Set by a confirmed RESTART LEVEL (`mark_restart`); the reloaded level's start writes the autosave (#2399).
var _restart_pending: bool = false


func _ready() -> void:
	var headless: bool = DisplayServer.get_name() == "headless"
	if dir == "":
		dir = HEADLESS_DIR if headless else DIR
		# Headless runs (tests, bots) never see the player's own saves, nor an earlier run's.
		if headless:
			for slot: int in range(SLOT_COUNT + 1):
				delete_slot(slot)
	if not headless:
		migrate_once()
	get_tree().scene_changed.connect(_on_scene_changed)
	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	Events.level_completed.connect(_on_level_completed)
	Events.skills_changed.connect(_on_skills_changed)
	BadIdeas.changed.connect(_on_bad_ideas_changed)


func _process(delta: float) -> void:
	if level_path != "":
		play_time_s += delta


# --- Slots -----------------------------------------------------------------------------------------------------

func slot_path(slot: int) -> String:
	return (dir if dir != "" else DIR).path_join("slot_%d.json" % slot)


## The slot's data. `{}` when the slot is empty; `{"damaged": true}` when its file cannot be read as a save.
func read_slot(slot: int) -> Dictionary:
	var path: String = slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = SafeSave.read_json(path)
	if not (parsed is Dictionary):
		return {"damaged": true}
	var data: Dictionary = parsed
	var format: Variant = data.get("format")
	var level: Variant = data.get("level")
	if not (format is float or format is int) or int(format) != FORMAT or not (level is String) \
			or not (data.get("files") is Dictionary):
		return {"damaged": true}
	return data


func is_empty(slot: int) -> bool:
	return not FileAccess.file_exists(slot_path(slot))


func is_damaged(slot: int) -> bool:
	return bool(read_slot(slot).get("damaged", false))


## What the slot lists show: `slot`, `empty`, `damaged`, `level_name`, `arena_name`, `play_time`, `date`.
func slot_info(slot: int) -> Dictionary:
	var info: Dictionary = {"slot": slot, "empty": true, "damaged": false, "level_name": "", "arena_name": "",
			"play_time": "", "date": ""}
	var data: Dictionary = read_slot(slot)
	if data.is_empty():
		return info
	info["empty"] = false
	if data.get("damaged", false):
		info["damaged"] = true
		return info
	info["level_name"] = level_name(String(data["level"]))
	info["arena_name"] = arena_name(str(data.get("arena", "")))
	info["play_time"] = play_time_text(float(data.get("play_time_s", 0.0)))
	info["date"] = date_text(int(data.get("saved_unix", 0)))
	return info


## The readable slot that was written last, or -1 when there is none.
func newest_slot() -> int:
	var best: int = -1
	var best_time: float = -1.0
	for slot: int in range(SLOT_COUNT + 1):
		var data: Dictionary = read_slot(slot)
		if data.is_empty() or data.get("damaged", false):
			continue
		var when: float = float(data.get("saved_unix", 0.0))
		if when > best_time:
			best = slot
			best_time = when
	return best


func has_any_save() -> bool:
	return newest_slot() >= 0


## `keep_clock` leaves the data's own play time instead of the running one.
func write_slot(slot: int, data: Dictionary, keep_clock: bool = false) -> bool:
	if slot < 0 or slot > SLOT_COUNT or data.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(dir if dir != "" else DIR)
	var stamped: Dictionary = data.duplicate(true)
	# Fractions too: two saves in one second still have an order for CONTINUE.
	stamped["saved_unix"] = Time.get_unix_time_from_system()
	stamped["play_time_s"] = play_time_s if level_path != "" and not keep_clock \
			else float(data.get("play_time_s", play_time_s))
	if not SafeSave.write_text(slot_path(slot), JSON.stringify(stamped, "\t")):
		return false
	saved.emit(slot)
	return true


func delete_slot(slot: int) -> void:
	var path: String = slot_path(slot)
	for file: String in [path, path + ".tmp", path + ".bak"]:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)


## SAVE GAME: writes the last checkpoint (or the start of the level before the first arena) to a manual slot.
func save_manual(slot: int) -> bool:
	if slot < 1 or slot > SLOT_COUNT or not can_save():
		return false
	return write_slot(slot, last_capture if not last_capture.is_empty() else capture())


## False outside a level: there is no checkpoint to save.
func can_save() -> bool:
	return level_path != ""


# --- Capture and load ------------------------------------------------------------------------------------------

## The campaign now, at the last checkpoint, as slot data.
func capture() -> Dictionary:
	var files: Dictionary = {}
	for key: String in FILE_KEYS:
		var path: String = _file_path(key)
		if path != "" and FileAccess.file_exists(path):
			files[key] = FileAccess.get_file_as_string(path)
	var data: Dictionary = {
		"format": FORMAT, "level": level_path, "arena": arena_id, "cleared": cleared.duplicate(),
		"checkpoint": checkpoint.duplicate(true), "play_time_s": play_time_s,
		"saved_unix": Time.get_unix_time_from_system(), "files": files,
	}
	var level_time: Variant = _level_time()
	if level_time != null:
		data[LEVEL_TIME_KEY] = level_time
	return data


## Puts the slot's files back, reloads the systems and goes to its level. The level then starts at the saved
## arena (`apply_resume`). Returns ERR_FILE_NOT_FOUND for an empty slot, ERR_FILE_CORRUPT for a damaged one.
func load_slot(slot: int) -> Error:
	var data: Dictionary = read_slot(slot)
	if data.is_empty():
		return ERR_FILE_NOT_FOUND
	if data.get("damaged", false) or not ResourceLoader.exists(String(data["level"])):
		return ERR_FILE_CORRUPT
	restore_files(data["files"])
	_swap_reload()
	play_time_s = float(data.get("play_time_s", 0.0))
	_replaying = false
	_pending = data
	_loaded = data.duplicate(true) if slot != AUTOSAVE else {}
	return _go(String(data["level"]))


## NEW GAME: an empty campaign from the start of Level 1. Manual slots are left alone; the autosave becomes the
## new game's, so CONTINUE never brings back the old one.
func start_new_game() -> Error:
	restore_files({})
	_swap_reload()
	play_time_s = 0.0
	_pending = {}
	_loaded = {}
	_replaying = false
	(load(ICED_TEA_SCRIPT_PATH) as GDScript).call(&"reset_run")
	var first: String = level_scene(ProgressScript.LEVELS[0])
	var data: Dictionary = capture()
	data["level"] = first
	data["arena"] = ""
	data["cleared"] = []
	data["checkpoint"] = {}
	data["play_time_s"] = 0.0
	data[LEVEL_TIME_KEY] = 0.0
	write_slot(AUTOSAVE, data)
	return _go(first)


## A level row on the title was pressed. A level before the autosave's (`Progress.LEVELS` order) is a replay,
## so CONTINUE stays where it was; the autosave's own level or a later one is played on as usual.
func choose_level(path: String) -> void:
	_replaying = false
	var data: Dictionary = read_slot(AUTOSAVE)
	if data.is_empty() or data.get("damaged", false):
		return
	var chosen: int = _level_index(path)
	_replaying = chosen >= 0 and _level_index(String(data["level"])) > chosen
	if _replaying:
		# The autosave on disk is the place to keep, not a slot loaded earlier.
		_loaded = {}
	else:
		# Playing on keeps the save's total play time; after a relaunch the running clock starts at 0 (#2391).
		play_time_s = maxf(play_time_s, float(data.get("play_time_s", 0.0)))


## Writes each file of `files` (key -> text) over the game's own; a key that is missing deletes that file.
func restore_files(files: Dictionary) -> void:
	for key: String in FILE_KEYS:
		var path: String = _file_path(key)
		if path == "":
			continue
		var text: Variant = files.get(key)
		if text is String:
			SafeSave.write_text(path, text)
		else:
			for file: String in [path, path + ".tmp", path + ".bak"]:
				if FileAccess.file_exists(file):
					DirAccess.remove_absolute(file)


## Starts `root` (a level that has just entered the tree) where `data` was saved: every arena in `cleared` is
## cleared with its doors open, and the player stands at the start of `arena` with its saved health, ammo, Rage
## satchels and tools, which is also where a death now returns them. An empty `arena` keeps the level's own start.
func apply_resume(root: Node, data: Dictionary) -> void:
	var tree: SceneTree = root.get_tree()
	var saved_cleared: Array = data.get("cleared", []) if data.get("cleared") is Array else []
	var target_id: String = str(data.get("arena", ""))
	var target: Node = null
	_resuming = true
	for arena: Node in tree.get_nodes_in_group(&"arena_checkpoint_source"):
		if not root.is_ancestor_of(arena) or not arena.has_method(&"restore_cleared"):
			continue
		var id: String = String(arena.call(&"resolved_arena_id"))
		if saved_cleared.has(id):
			arena.call(&"restore_cleared")
		if id == target_id:
			target = arena
	_resuming = false
	level_path = String(data.get("level", root.scene_file_path))
	arena_id = target_id
	cleared.assign(saved_cleared.map(func(e: Variant) -> String: return str(e)))
	checkpoint = (data.get("checkpoint", {}) as Dictionary).duplicate(true) if data.get("checkpoint") is Dictionary else {}
	last_capture = data.duplicate(true)
	_restore_level_time(root, data)
	var health: Node = _player_health(root)
	if health == null or target_id == "":
		return
	var player: Node3D = health.get_parent() as Node3D
	var spawn: Variant = _spawn_of(target)
	if spawn == null:
		spawn = _array_to_transform(checkpoint.get("spawn"))
	if spawn is Transform3D:
		player.global_transform = spawn
		if player is CharacterBody3D:
			(player as CharacterBody3D).velocity = Vector3.ZERO
		player.reset_physics_interpolation()
	_restore_player(player, health)
	_free_owned_pickups(root, player)
	health.call(&"save_checkpoint")


# --- Names ------------------------------------------------------------------------------------------------------

## The level scene for a `Progress.LEVELS` id, from the main menu catalog ("" if unknown).
func level_scene(level_id: StringName) -> String:
	var index: int = ProgressScript.LEVELS.find(level_id)
	var catalog: Array = _catalog()
	return String(catalog[index].get("path", "")) if index >= 0 and index < catalog.size() else ""


## "LEVEL 1 · Outskirts to the Junkyard" for a level scene, from the main menu catalog.
func level_name(path: String) -> String:
	var catalog: Array = _catalog()
	for i: int in range(catalog.size()):
		if String(catalog[i].get("path", "")) == path:
			var id: StringName = ProgressScript.LEVELS[i] if i < ProgressScript.LEVELS.size() else &""
			var number: String = "BOSS" if id == &"boss" else "LEVEL %d" % (i + 1)
			return "%s · %s" % [number, String(catalog[i].get("name", ""))]
	return path.get_file().get_basename().capitalize()


## "Windmill Basin" for "l1_a2_windmill_basin"; "Level start" before the first arena.
static func arena_name(id: String) -> String:
	if id == "":
		return "Level start"
	var regex := RegEx.create_from_string("^l\\d+_[a-z]+\\d*[a-z]?_")
	return regex.sub(id, "").replace("_", " ").capitalize()


## "1:02:05" or "12:05".
static func play_time_text(seconds: float) -> String:
	var total: int = maxi(int(seconds), 0)
	var hours: int = total / 3600
	var minutes: int = (total / 60) % 60
	var secs: int = total % 60
	return "%d:%02d:%02d" % [hours, minutes, secs] if hours > 0 else "%d:%02d" % [minutes, secs]


## "13 Dec 2026 14:02", local time.
static func date_text(unix: int) -> String:
	if unix <= 0:
		return ""
	var bias: int = int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(unix + bias)
	var months: PackedStringArray = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]
	return "%d %s %d %02d:%02d" % [d["day"], months[int(d["month"]) - 1], d["year"], d["hour"], d["minute"]]


# --- Taking over old saves --------------------------------------------------------------------------------------

## Builds the autosave from the loose files of builds before save slots (`skills.cfg`, `progress.cfg`,
## `ledger.json`, `feats.cfg`, `bad_ideas.json`, `codex.cfg`), once: only while there is no autosave. The save starts at the
## first level not finished yet. Returns true when it wrote one.
func take_over_loose_files() -> bool:
	if not is_empty(AUTOSAVE):
		return false
	var data: Dictionary = capture()
	var files: Dictionary = data["files"]
	if files.is_empty():
		return false
	data["level"] = level_scene(_first_open_level(str(files.get("progress", ""))))
	data["arena"] = ""
	data["cleared"] = []
	data["checkpoint"] = {}
	data["play_time_s"] = 0.0
	return write_slot(AUTOSAVE, data)


## The launch step (#2367): takes the loose files over on the first launch only, so a deleted autosave stays
## deleted. The marker is written whether or not that launch had anything to take over.
func migrate_once() -> void:
	var marker: String = (dir if dir != "" else DIR).path_join(MIGRATED_MARKER)
	if FileAccess.file_exists(marker):
		return
	take_over_loose_files()
	DirAccess.make_dir_recursive_absolute(marker.get_base_dir())
	SafeSave.write_text(marker, "1")


func _first_open_level(progress_text: String) -> StringName:
	var cfg := ConfigFile.new()
	if progress_text == "" or cfg.parse(progress_text) != OK:
		return ProgressScript.LEVELS[0]
	# A save from before the 3-levels cut carries the old ids: Progress maps them the same way when it loads.
	var old: bool = int(cfg.get_value("meta", "format", 1)) < ProgressScript.FORMAT
	var done: Dictionary = {}
	for section: String in cfg.get_sections():
		if bool(cfg.get_value(section, "completed", false)):
			done[ProgressScript.migrate_level_id(StringName(section)) if old else StringName(section)] = true
	for id: StringName in ProgressScript.LEVELS:
		if not done.has(id):
			return id
	return ProgressScript.LEVELS[ProgressScript.LEVELS.size() - 1]


# --- Checkpoints ------------------------------------------------------------------------------------------------

func _on_scene_changed() -> void:
	_in_fight = false
	var scene: Node = get_tree().current_scene
	var path: String = scene.scene_file_path if scene != null else ""
	if not _is_level(path):
		level_path = ""
		_pending = {}
		_restart_pending = false
		return
	if not _pending.is_empty() and String(_pending.get("level", "")) == path:
		var data: Dictionary = _pending
		_pending = {}
		_restart_pending = false
		_resume_when_settled(scene, data)
		return
	_pending = {}
	level_path = path
	arena_id = ""
	cleared.clear()
	checkpoint = {}
	_capture_level_start.call_deferred()


func _resume_when_settled(scene: Node, data: Dictionary) -> void:
	for i: int in range(SETTLE_FRAMES):
		await get_tree().process_frame
	if is_instance_valid(scene) and scene.is_inside_tree():
		apply_resume(scene, data)


## The pause menu calls this when RESTART LEVEL is confirmed, just before it reloads the level. The level's start
## then writes the autosave as a fresh start of that level, so CONTINUE doesn't bring back the old checkpoint.
func mark_restart() -> void:
	_restart_pending = true


func _capture_level_start() -> void:
	if level_path == "":
		_restart_pending = false
		return
	last_capture = capture()
	if _restart_pending:
		_restart_pending = false
		# Same rules as reaching a new level: nothing with autosave off, and a replay keeps CONTINUE where it was.
		_autosave_level_start(level_path)


func _on_arena_started(id: StringName) -> void:
	if level_path == "" or _resuming:
		return
	_in_fight = true
	arena_id = String(id)
	checkpoint = _player_state()
	var spawn: Variant = _spawn_of(_find_arena(id))
	if spawn is Transform3D:
		checkpoint["spawn"] = _transform_to_array(spawn)
	_autosave.call_deferred()


func _on_arena_cleared(id: StringName) -> void:
	_in_fight = false
	if level_path == "" or _resuming:
		return
	if not cleared.has(String(id)):
		cleared.append(String(id))
	var spawn: Variant = checkpoint.get("spawn") if arena_id == String(id) else null
	arena_id = String(id)
	checkpoint = _player_state()
	if spawn != null:
		checkpoint["spawn"] = spawn
	_autosave.call_deferred()


## Finishing a level saves the start of the next one (or, after the boss, the boss stage again).
func _on_level_completed(id: StringName, _time_sec: float) -> void:
	if level_path == "":
		return
	var index: int = ProgressScript.LEVELS.find(id)
	var next: String = level_scene(ProgressScript.LEVELS[index + 1]) if index >= 0 \
			and index + 1 < ProgressScript.LEVELS.size() else level_path
	_autosave_level_start.call_deferred(next if next != "" else level_path)


## Deferred: the systems that save on the same signal have written their files by then.
func _autosave() -> void:
	if level_path == "":
		return
	last_capture = capture()
	if not autosave_enabled:
		return
	if _replaying:
		refresh_autosave_files()
	else:
		_loaded = {}
		write_slot(AUTOSAVE, last_capture)


func _autosave_level_start(next_level: String) -> void:
	if not autosave_enabled:
		return
	if _replaying:
		if _level_index(next_level) <= _level_index(String(_autosave_base().get("level", ""))):
			refresh_autosave_files()
			return
		_replaying = false
	var data: Dictionary = capture()
	data["level"] = next_level
	data["arena"] = ""
	data["cleared"] = []
	data["checkpoint"] = {}
	data[LEVEL_TIME_KEY] = 0.0
	_loaded = {}
	write_slot(AUTOSAVE, data)


func _player_state() -> Dictionary:
	var scene: Node = get_tree().current_scene
	var health: Node = _player_health(scene) if scene != null else null
	if health == null:
		return {}
	var player: Node = health.get_parent()
	var state: Dictionary = {"health": float(health.get(&"health"))}
	var gun: Node = player.get_node_or_null(^"Camera/MultiF")
	if gun != null and gun.has_method(&"ammo_snapshot"):
		var ammo: Dictionary = {}
		var snapshot: Dictionary = gun.call(&"ammo_snapshot")
		for mode: Variant in snapshot:
			var pair: Vector2i = snapshot[mode]
			ammo[String(mode)] = [pair.x, pair.y]
		state["ammo"] = ammo
	var rage: Node = player.get_node_or_null(^"Rage")
	if rage != null and rage.has_method(&"snapshot"):
		state["rage"] = rage.call(&"snapshot")
	var satchel: Node = player.get_node_or_null(^"Abilities/Satchel")
	if satchel != null and satchel.has_method(&"get_satchel_count"):
		state["satchels"] = int(satchel.call(&"get_satchel_count"))
	var unlocks: Node = player.get_node_or_null(^"ToolUnlocks")
	if unlocks != null:
		var tools: Array[String] = []
		for tool: StringName in ToolUnlocksScript.ALL:
			if unlocks.call(&"is_unlocked", tool):
				tools.append(String(tool))
		state["tools"] = tools
	return state


func _restore_player(player: Node, health: Node) -> void:
	# Tools first: ammo and satchels belong to them.
	var unlocks: Node = player.get_node_or_null(^"ToolUnlocks")
	if unlocks != null:
		for tool: Variant in _saved_tools():
			unlocks.call(&"unlock", StringName(str(tool)), true)
	if checkpoint.has("health"):
		var cap: float = float(health.call(&"max_health"))
		health.set(&"health", clampf(float(checkpoint["health"]), 1.0, cap))
		Events.player_health_changed.emit(float(health.get(&"health")), cap)
	var gun: Node = player.get_node_or_null(^"Camera/MultiF")
	if gun != null and checkpoint.get("ammo") is Dictionary and gun.has_method(&"ammo_snapshot"):
		var have: Dictionary = gun.call(&"ammo_snapshot")
		var ammo: Dictionary = {}
		for mode: Variant in checkpoint["ammo"]:
			var pair: Variant = checkpoint["ammo"][mode]
			if StringName(str(mode)) in have and pair is Array and (pair as Array).size() == 2:
				ammo[StringName(str(mode))] = Vector2i(int(pair[0]), int(pair[1]))
		gun.call(&"restore_ammo", ammo)
	var rage: Node = player.get_node_or_null(^"Rage")
	if rage != null and checkpoint.has("rage") and rage.has_method(&"restore"):
		rage.call(&"restore", checkpoint["rage"])
	var satchel: Node = player.get_node_or_null(^"Abilities/Satchel")
	if satchel != null and checkpoint.has("satchels") and satchel.has_method(&"top_up_satchels"):
		satchel.call(&"top_up_satchels", int(checkpoint["satchels"]))


func _saved_tools() -> Array:
	if checkpoint.get("tools") is Array:
		return checkpoint["tools"]
	return LEVEL_2_TOOLS_BY_ARENA.get(arena_id, []) if level_path == LEVEL_2_PATH else []


## A tool the restored player already owns is not lying in the level to be found again.
func _free_owned_pickups(root: Node, player: Node) -> void:
	var unlocks: Node = player.get_node_or_null(^"ToolUnlocks")
	if unlocks == null:
		return
	for node: Node in root.find_children("*", "Area3D", true, false):
		if node is ToolPickupScript and unlocks.call(&"is_unlocked", node.get(&"tool")):
			node.queue_free()


# --- Helpers ----------------------------------------------------------------------------------------------------

func _go(path: String) -> Error:
	if change_scene.is_valid():
		return change_scene.call(path)
	return SceneLoader.go(path)


## Skills bought or refunded go into the checkpoint's copy at once, so SAVE GAME keeps them (#2337). Outside a
## fight (title, level clear, pause UPGRADES) they also go into the autosave's copy of the files, so CONTINUE keeps
## them; in a fight the autosave waits for the arena's clear.
func _on_skills_changed() -> void:
	if _swapping:
		return
	_update_captured_skills()
	if _in_fight or not autosave_enabled:
		return
	refresh_autosave_files.call_deferred()


## A Bad Idea switched on the title screen or between fights must survive CONTINUE. Only its own file goes into
## the autosave: finds made after the checkpoint stay out of it.
func _on_bad_ideas_changed() -> void:
	if _swapping or _in_fight or not autosave_enabled:
		return
	var data: Dictionary = _autosave_base()
	var path: String = _file_path("bad_ideas")
	if data.is_empty() or not FileAccess.file_exists(path):
		return
	var files: Dictionary = data["files"]
	var text: String = FileAccess.get_file_as_string(path)
	if files.get("bad_ideas") == text:
		return
	files["bad_ideas"] = text
	_write_autosave_from(data)


## Only the skills file: anything else found since the checkpoint stays out of it.
func _update_captured_skills() -> void:
	var path: String = _file_path("skills")
	if not last_capture.is_empty() and FileAccess.file_exists(path):
		last_capture["files"]["skills"] = FileAccess.get_file_as_string(path)


## Puts the game's files now into the autosave and makes it the newest save; its level, arena and checkpoint
## stay (after LOAD GAME, the loaded slot's). False when there is no readable autosave.
func refresh_autosave_files() -> bool:
	var data: Dictionary = _autosave_base()
	if data.is_empty():
		return false
	data["files"] = capture()["files"]
	return _write_autosave_from(data)


## What a partial autosave builds on: the loaded manual slot, else the readable autosave, else `{}`.
func _autosave_base() -> Dictionary:
	if not _loaded.is_empty():
		return _loaded.duplicate(true)
	var data: Dictionary = read_slot(AUTOSAVE)
	return {} if data.get("damaged", false) else data


func _write_autosave_from(data: Dictionary) -> bool:
	# The next partial write keeps this one's files.
	if not _loaded.is_empty():
		_loaded = data
	return write_slot(AUTOSAVE, data, _replaying)


func _swap_reload() -> void:
	_swapping = true
	_reload()
	_swapping = false


func _reload() -> void:
	if reload_systems.is_valid():
		reload_systems.call()
		return
	Skills.call(&"reload")
	Ledger.call(&"load_ledger")
	BadIdeas.call(&"load_state")
	EnemyCodex.call(&"load_from_disk")
	# Progress keeps one shared instance (player lane); refill it in place so its listeners stay one.
	var progress: RefCounted = ProgressScript.shared()
	(progress.get(&"_best") as Dictionary).clear()
	(progress.get(&"tools_shown") as Array).clear()
	(progress.get(&"hints_shown") as Array).clear()
	progress.call(&"_load")


func _file_path(key: String) -> String:
	if file_paths.has(key):
		return String(file_paths[key])
	var headless: bool = DisplayServer.get_name() == "headless"
	match key:
		"skills":
			return String(Skills.get(&"save_path"))
		"progress":
			return String(ProgressScript.shared().path)
		"ledger":
			return String(Ledger.get(&"save_path"))
		"feats":
			return FeatTrackerScript.HEADLESS_PATH if headless else FeatTrackerScript.PATH
		"bad_ideas":
			return String(BadIdeas.get(&"save_path"))
		"codex":
			return String(EnemyCodex.get(&"save_path"))
	return ""


## Place of a level scene in `Progress.LEVELS`, -1 for any other path.
func _level_index(path: String) -> int:
	for i: int in range(ProgressScript.LEVELS.size()):
		if path != "" and level_scene(ProgressScript.LEVELS[i]) == path:
			return i
	return -1


func _catalog() -> Array:
	var menu: GDScript = load(MENU_SCRIPT_PATH)
	return menu.get(&"LEVEL_CATALOG") if menu != null else []


func _is_level(path: String) -> bool:
	if path == "":
		return false
	for entry: Variant in _catalog():
		if String((entry as Dictionary).get("path", "")) == path:
			return true
	return false


func _find_arena(id: StringName) -> Node:
	for arena: Node in get_tree().get_nodes_in_group(&"arena_checkpoint_source"):
		if arena.call(&"resolved_arena_id") == id:
			return arena
	return null


## The arena's `CheckpointSpawn` (where a death restarts it), or null.
func _spawn_of(arena: Node) -> Variant:
	if arena == null:
		return null
	var marker: Node = arena.get_node_or_null(arena.get(&"checkpoint_spawn_path"))
	return (marker as Node3D).global_transform if marker is Node3D else null


## The level's clock in the current scene (seconds since the level started), 0 without one. Null when the run was
## resumed from a save without a clock: the new save then has none either, so it cannot turn into a best time.
func _level_time() -> Variant:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var clock: Node = _level_clock(tree.current_scene if tree != null else null)
	if clock == null:
		return 0.0
	return float(clock.get(&"elapsed_s")) if bool(clock.get(&"time_known")) else null


## Sets the level's clock back from the save. A save without one (made before #2111, or #2127 for the boss) makes
## the level send no time, so the resumed part of the run never counts as a best time.
func _restore_level_time(root: Node, data: Dictionary) -> void:
	var clock: Node = _level_clock(root)
	if clock == null:
		return
	var saved: Variant = data.get(LEVEL_TIME_KEY)
	var known: bool = saved is float or saved is int
	clock.set(&"elapsed_s", maxf(float(saved), 0.0) if known else 0.0)
	clock.set(&"time_known", known)


## `root` if it times the level (the boss stage), else the first level exit under it, or null.
static func _level_clock(root: Node) -> Node:
	if root == null:
		return null
	if _is_level_clock(root):
		return root
	for node: Node in root.find_children("*", "Area3D", true, false):
		if _is_level_clock(node):
			return node
	return null


static func _is_level_clock(node: Node) -> bool:
	var script: Script = node.get_script() as Script
	while script != null:
		if LEVEL_CLOCK_SCRIPTS.has(script.resource_path):
			return true
		script = script.get_base_script()
	return false


func _player_health(root: Node) -> Node:
	for node: Node in root.get_tree().get_nodes_in_group(&"player_health"):
		if root == node or root.is_ancestor_of(node):
			return node
	return null


static func _transform_to_array(t: Transform3D) -> Array:
	return [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z,
			t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z]


static func _array_to_transform(values: Variant) -> Variant:
	if not (values is Array) or (values as Array).size() != 12:
		return null
	var v: Array = values
	return Transform3D(Vector3(v[0], v[1], v[2]), Vector3(v[3], v[4], v[5]), Vector3(v[6], v[7], v[8]),
			Vector3(v[9], v[10], v[11]))
