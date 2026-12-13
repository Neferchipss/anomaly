extends Node
## #1953: which enemies this save has met (autoload `EnemyCodex`), in its own small file.
## The save-slot task collects it with `export_data()` and restores it with `import_data()`.

signal changed()

const SAVE_PATH := "user://codex.cfg"
const HEADLESS_SAVE_PATH := "user://codex_headless.cfg"
const SECTION := "codex"
const BOSS_ID := &"boss_heart"

var save_path: String = SAVE_PATH
## Introductions pause the fight, which would stall headless bots and tests: tests turn this on.
var intros_in_headless: bool = false

var _seen: Dictionary = {} # StringName -> true


func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		save_path = HEADLESS_SAVE_PATH
		DirAccess.remove_absolute(save_path)
	load_from_disk()
	Events.boss_started.connect(func(_weakpoints: Array) -> void: mark_seen(BOSS_ID))


func has_seen(id: StringName) -> bool:
	return _seen.has(id)


func mark_seen(id: StringName) -> void:
	if id == &"" or _seen.has(id):
		return
	_seen[id] = true
	_save()
	changed.emit()


## Everything in the save, as plain values.
func export_data() -> Dictionary:
	var seen: Array[String] = []
	for id: StringName in _seen:
		seen.append(String(id))
	return {"seen": seen}


## Replaces everything with `data` (the shape `export_data()` returns) and writes it.
func import_data(data: Dictionary) -> void:
	_read(data)
	_save()
	changed.emit()


func load_from_disk() -> void:
	var cfg: ConfigFile = SafeSave.read_config(save_path)
	_read({"seen": cfg.get_value(SECTION, "seen", [])} if cfg != null else {})


func _read(data: Dictionary) -> void:
	_seen.clear()
	var seen: Variant = data.get("seen", [])
	if seen is Array:
		for id: Variant in seen:
			if id is String or id is StringName:
				_seen[StringName(id)] = true


func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION, "seen", export_data()["seen"])
	SafeSave.write_config(cfg, save_path)
