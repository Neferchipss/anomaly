class_name Progress
extends RefCounted
## Which levels are finished, saved to `user://progress.cfg`. One shared instance:
##   Progress.shared().is_unlocked(&"level_2")
## It hears `Events.level_completed` and saves at once. `Player` creates it, so it exists in every level.

const PATH := "user://progress.cfg"
const HEADLESS_PATH := "user://progress_headless.cfg"
const LEVELS: Array[StringName] = [&"level_1", &"level_2", &"level_3", &"boss"]
## Save format written by this build (`[meta] format`). A save without it is from before the 3-levels cut.
const FORMAT := 2
## Levels before the 3-levels cut (#1507) and where each one maps to now.
const OLD_LEVELS: Array[StringName] = [&"level_1", &"level_2", &"level_3", &"level_4", &"level_5"]
const NO_TIME := -1.0

static var _shared: Progress

var path: String
## Completed level id -> best time in seconds (NO_TIME if none).
var _best: Dictionary[StringName, float] = {}
## Tools whose "GOT THE ..." card has been shown (#833), saved with the rest.
var tools_shown: Array[StringName] = []
## First-use hints already shown (`parry`, `dash`, `satchel`, `blast`), saved with the rest.
var hints_shown: Array[StringName] = []


static func shared() -> Progress:
	if _shared == null:
		var headless: bool = DisplayServer.get_name() == "headless"
		# Headless runs (tests, bots) must never touch the player's own save.
		if headless and FileAccess.file_exists(HEADLESS_PATH):
			DirAccess.remove_absolute(HEADLESS_PATH)
		_shared = Progress.new(HEADLESS_PATH if headless else PATH)
	return _shared


func _init(file_path: String = PATH) -> void:
	path = file_path
	_load()
	Events.level_completed.connect(_on_level_completed)


## Maps an id from a pre-#1507 save to the current one: old 2 -> 1, 3 -> 2, 4 -> 3, 5 -> boss.
static func migrate_level_id(old_id: StringName) -> StringName:
	match String(old_id):
		"level_2":
			return &"level_1"
		"level_3":
			return &"level_2"
		"level_4":
			return &"level_3"
		"level_5":
			return &"boss"
	return old_id


func is_unlocked(level_id: StringName) -> bool:
	var index: int = LEVELS.find(level_id)
	return index == 0 or (index > 0 and is_completed(LEVELS[index - 1]))


func is_completed(level_id: StringName) -> bool:
	return _best.has(level_id)


## Seconds, or NO_TIME (-1.0) if there is none.
func best_time(level_id: StringName) -> float:
	return _best.get(level_id, NO_TIME)


func has_shown_tool(tool: StringName) -> bool:
	return tools_shown.has(tool)


func mark_tool_shown(tool: StringName) -> void:
	if tools_shown.has(tool):
		return
	tools_shown.append(tool)
	_save()


func has_shown_hint(hint: StringName) -> bool:
	return hints_shown.has(hint)


func mark_hint_shown(hint: StringName) -> void:
	if hints_shown.has(hint):
		return
	hints_shown.append(hint)
	_save()


func reset() -> void:
	_best.clear()
	tools_shown.clear()
	hints_shown.clear()
	_save()


func _load() -> void:
	# A damaged save is expected input: start over quietly.
	var cfg: ConfigFile = SafeSave.read_config(path)
	if cfg == null:
		return
	var shown: Variant = cfg.get_value("tools", "shown", [])
	if shown is Array or shown is PackedStringArray:
		for entry: Variant in shown:
			if (entry is String or entry is StringName) and not tools_shown.has(StringName(entry)):
				tools_shown.append(StringName(entry))
	var hints: Variant = cfg.get_value("hints", "shown", [])
	if hints is Array or hints is PackedStringArray:
		for entry: Variant in hints:
			if (entry is String or entry is StringName) and not hints_shown.has(StringName(entry)):
				hints_shown.append(StringName(entry))
	var format: Variant = cfg.get_value("meta", "format", 1)
	if format is int and format >= FORMAT:
		for id: StringName in LEVELS:
			var done: Variant = cfg.get_value(id, "completed", false)
			if not (done is bool and done):
				continue
			var time: Variant = cfg.get_value(id, "best_time", NO_TIME)
			_best[id] = float(time) if (time is float or time is int) and time > 0 else NO_TIME
		return
	# Pre-#1507 save: 5 levels. Completions carry over under the mapped id; old best times are dropped.
	for old_id: StringName in OLD_LEVELS:
		var old_done: Variant = cfg.get_value(old_id, "completed", false)
		if old_done is bool and old_done:
			_best[migrate_level_id(old_id)] = NO_TIME


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "format", FORMAT)
	for id: StringName in _best:
		cfg.set_value(id, "completed", true)
		cfg.set_value(id, "best_time", _best[id])
	var shown: PackedStringArray = PackedStringArray()
	for tool: StringName in tools_shown:
		shown.append(String(tool))
	cfg.set_value("tools", "shown", shown)
	var hints: PackedStringArray = PackedStringArray()
	for hint: StringName in hints_shown:
		hints.append(String(hint))
	cfg.set_value("hints", "shown", hints)
	SafeSave.write_config(cfg, path)


func _on_level_completed(level_id: StringName, time_sec: float) -> void:
	if not LEVELS.has(level_id):
		push_warning("Progress: unknown level %s" % level_id)
		return
	var best: float = best_time(level_id)
	if time_sec > 0.0 and (best == NO_TIME or time_sec < best):
		best = time_sec
	_best[level_id] = best
	_save()
