extends Node
## BadIdeas autoload (`BadIdeas`): dry modifiers you can switch on when you replay a finished level
## (D-006 proposal C section 4). This is the Looks class: harmless, they disable nothing, so they never
## block points, Marks or badges. Mercy and Spite classes come later.
##
## Unlock: the first three Contraband items reported to the Ledger unlock `ink_only`, `red_ink`,
## `pinata_dead` in that order; later Contraband is stored for the classes not built yet.
## Effects exist as child nodes only while the Bad Idea is active AND `can_use(level)`; they hook
## `Events.enemy_killed` and a CanvasLayer and never touch weapon, enemy or level scenes.
## Selection UI is a later task: call `set_active(id, on)`.

signal changed

const SAVE_PATH := "user://bad_ideas.json"
const HEADLESS_SAVE_PATH := "user://bad_ideas_headless.json"
const VERSION := 1

const INK_ONLY := &"ink_only"
const RED_INK := &"red_ink"
const PINATA_DEAD := &"pinata_dead"
const HOT_VOLLEY := &"hot_volley"
const SPARE_PARTS := &"spare_parts"
## Unlock order for the first Contraband items (proposal C table: Looks, then Mercy; Spite comes later).
const IDS: Array[StringName] = [INK_ONLY, RED_INK, PINATA_DEAD, HOT_VOLLEY, SPARE_PARTS]
## Mercy ideas make the run "Borrowed Time": no skill points, Marks or badges.
const MERCY: Array[StringName] = [HOT_VOLLEY, SPARE_PARTS]

const InkOnlyScript := preload("res://systems/bad_ideas/ink_only_effect.gd")
const RedInkScript := preload("res://systems/bad_ideas/red_ink_effect.gd")
const PinataScript := preload("res://systems/bad_ideas/pinata_effect.gd")

var save_path: String = HEADLESS_SAVE_PATH if DisplayServer.get_name() == "headless" else SAVE_PATH
var autosave: bool = true
## Level you are playing. Empty = look it up from the current scene (see `current_level`).
var level_id: StringName = &""
## Debug only (dev scene): unlock everything and allow every level; nothing is saved by it.
var debug_override: bool = false
## Where `can_use` reads finished levels. Null = `Progress.shared()`.
var progress: Progress = null

## Contraband "level:id" keys in the order they were found (all of them, also past the first three).
var _contraband: Array[String] = []
var _active: Array[StringName] = []
var _effects: Dictionary = {}


func _ready() -> void:
	load_state()
	if not Events.ledger_item_found.is_connected(_on_ledger_item_found):
		Events.ledger_item_found.connect(_on_ledger_item_found)
	if not Events.level_completed.is_connected(_on_level_completed):
		Events.level_completed.connect(_on_level_completed)
	_refresh()


func unlocked(id: StringName) -> bool:
	if debug_override:
		return IDS.has(id)
	var index: int = IDS.find(id)
	return index >= 0 and _contraband.size() > index


## `&"looks"`, `&"mercy"` or `&"spite"` (empty for an unknown id).
func class_of(id: StringName) -> StringName:
	if [INK_ONLY, RED_INK, PINATA_DEAD].has(id):
		return &"looks"
	if MERCY.has(id):
		return &"mercy"
	return &""


## True while any active Mercy idea applies (on a finished level).
func borrowed_time() -> bool:
	for id: StringName in MERCY:
		if applies(id):
			return true
	return false


## Is this idea switched on AND allowed on the level in play?
func applies(id: StringName) -> bool:
	return _active.has(id) and can_use(current_level())


func active() -> Array[StringName]:
	return _active.duplicate()


func is_active(id: StringName) -> bool:
	return _active.has(id)


## Turns a Bad Idea on or off. Returns false (and changes nothing) when turning on a locked one.
func set_active(id: StringName, on: bool) -> bool:
	if on:
		if not unlocked(id):
			return false
		if not _active.has(id):
			_active.append(id)
	else:
		_active.erase(id)
	_save_if_enabled()
	_refresh()
	changed.emit()
	return true


## True only when that level is completed in Progress.
func can_use(for_level: StringName) -> bool:
	if debug_override:
		return true
	if for_level == &"":
		return false
	var p: Progress = progress if progress != null else Progress.shared()
	return p.is_completed(for_level)


## The level in play: `level_id`, else `level_id` on the scene root, else a `level_N` root name.
func current_level() -> StringName:
	if level_id != &"":
		return level_id
	var scene: Node = get_tree().current_scene if is_inside_tree() else null
	if scene == null:
		return &""
	var from_scene: Variant = scene.get("level_id")
	if from_scene != null and str(from_scene) != "":
		return StringName(str(from_scene))
	if String(scene.name).to_lower().begins_with("level_"):
		return StringName(String(scene.name).to_lower())
	return &""


func set_level(id: StringName) -> void:
	level_id = id
	_refresh()
	changed.emit()


## Is this effect running right now?
func effect_running(id: StringName) -> bool:
	return _effects.has(id) and is_instance_valid(_effects[id])


## The running effect node for an id, or null.
func effect(id: StringName) -> Node:
	return _effects[id] if effect_running(id) else null


## Contraband found so far, as "level:id" keys in order.
func contraband_found() -> Array[String]:
	return _contraband.duplicate()


## Handler for a Contraband report (also callable straight from tests).
func on_contraband(for_level: StringName, item_id: StringName) -> void:
	var key: String = "%s:%s" % [for_level, item_id]
	if _contraband.has(key):
		return
	_contraband.append(key)
	_save_if_enabled()
	changed.emit()


func save_state() -> bool:
	var file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("BadIdeas: cannot write %s (error %d)" % [save_path, FileAccess.get_open_error()])
		return false
	var active_names: Array = []
	for id: StringName in _active:
		active_names.append(String(id))
	var data: Dictionary = {"version": VERSION, "contraband": _contraband, "active": active_names}
	file.store_string(JSON.stringify(data))
	return true


func load_state() -> void:
	_contraband.clear()
	_active.clear()
	if not FileAccess.file_exists(save_path):
		_refresh()
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not (parsed is Dictionary):
		push_warning("BadIdeas: %s is not a valid save; starting empty." % save_path)
		return
	var data: Dictionary = parsed
	if data.get("contraband") is Array:
		for key: Variant in (data["contraband"] as Array):
			if not _contraband.has(str(key)):
				_contraband.append(str(key))
	if data.get("active") is Array:
		for entry: Variant in (data["active"] as Array):
			var id := StringName(str(entry))
			if unlocked(id) and not _active.has(id):
				_active.append(id)
	_refresh()


## Wipes the save (new game).
func reset() -> void:
	_contraband.clear()
	_active.clear()
	_save_if_enabled()
	_refresh()
	changed.emit()


func _on_ledger_item_found(for_level: StringName, kind: StringName, item_id: StringName) -> void:
	if kind == &"contraband":
		on_contraband(for_level, item_id)


func _on_level_completed(_level: StringName, _time: float) -> void:
	_refresh()


func _save_if_enabled() -> void:
	if autosave:
		save_state()


## Adds or frees each effect node so it exists exactly while it should run.
func _refresh() -> void:
	if not is_inside_tree():
		return
	var usable: bool = can_use(current_level())
	_sync_effect(INK_ONLY, InkOnlyScript, usable and _active.has(INK_ONLY))
	_sync_effect(RED_INK, RedInkScript, usable and _active.has(RED_INK))
	_sync_effect(PINATA_DEAD, PinataScript, usable and _active.has(PINATA_DEAD))


func _sync_effect(id: StringName, script: GDScript, want: bool) -> void:
	var present: bool = effect_running(id)
	if want and not present:
		var node: Node = script.new()
		node.name = String(id)
		_effects[id] = node
		add_child(node)
	elif not want and present:
		var old: Node = _effects[id]
		_effects.erase(id)
		remove_child(old)
		old.queue_free()
