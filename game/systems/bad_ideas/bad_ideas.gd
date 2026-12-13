extends Node
## BadIdeas autoload (`BadIdeas`): dry modifiers you can switch on when you replay a finished level
## (D-006 proposal C section 4). This is the Looks class: harmless, they disable nothing, so they never
## block points, Marks or badges. Mercy and Spite classes come later.
##
## Unlock: each Contraband reported to the Ledger unlocks the next two ideas in `IDS` order, so
## `CONTRABAND_TOTAL` (4) unlock all of them (#1928); Contraband past that is still stored.
## Effects exist as child nodes only while the Bad Idea is active AND the run in play is on a level that
## was already finished when it started (checked again on every scene change); they hook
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
## Spite class (D-006 C section 4): harder on purpose; counts normally and earns a badge.
const DEAD_WEIGHT := &"dead_weight"
const PAPER_SKIN := &"paper_skin"
## Unlock order, proposal C's table order: Looks, Mercy, Spite. See `contraband_needed()`.
const IDS: Array[StringName] = [INK_ONLY, RED_INK, PINATA_DEAD, HOT_VOLLEY, SPARE_PARTS, DEAD_WEIGHT, PAPER_SKIN]
## Contraband that unlocks every idea: the total the menus count to.
const CONTRABAND_TOTAL := 4
## Mercy ideas make the run "Borrowed Time": no skill points, Marks or badges.
const MERCY: Array[StringName] = [HOT_VOLLEY, SPARE_PARTS]
const SPITE_IDS: Array[StringName] = [DEAD_WEIGHT, PAPER_SKIN]
## Display names for the level card badges.
const NAMES: Dictionary = {DEAD_WEIGHT: "Dead Weight", PAPER_SKIN: "Paper Skin"}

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

## Contraband "level:id" keys in the order they were found (all of them, also past `CONTRABAND_TOTAL`).
var _contraband: Array[String] = []
var _active: Array[StringName] = []
## Badges earned: level id -> Array of idea ids.
var _badges: Dictionary = {}
## The run in play, captured when it starts: its level, its scene and whether that level was finished then.
var _run_level: StringName = &""
var _run_scene: int = 0
var _run_finished: bool = false
var _effects: Dictionary = {}


func _ready() -> void:
	load_state()
	if not Events.ledger_item_found.is_connected(_on_ledger_item_found):
		Events.ledger_item_found.connect(_on_ledger_item_found)
	if not Events.level_completed.is_connected(_on_level_completed):
		Events.level_completed.connect(_on_level_completed)
	if not get_tree().scene_changed.is_connected(_on_scene_changed):
		get_tree().scene_changed.connect(_on_scene_changed)
	_refresh()


func unlocked(id: StringName) -> bool:
	if debug_override:
		return IDS.has(id)
	if not IDS.has(id):
		return false
	return _contraband.size() >= contraband_needed(id)


## How many Contraband unlock this idea (two ideas per Contraband); 0 for an unknown id.
static func contraband_needed(id: StringName) -> int:
	var index: int = IDS.find(id)
	return floori(index / 2.0) + 1 if index >= 0 else 0


## `&"looks"`, `&"mercy"` or `&"spite"` (empty for an unknown id).
func class_of(id: StringName) -> StringName:
	if [INK_ONLY, RED_INK, PINATA_DEAD].has(id):
		return &"looks"
	if MERCY.has(id):
		return &"mercy"
	if SPITE_IDS.has(id):
		return &"spite"
	return &""


## True while any active Mercy idea applies to the run in play. A first clear stays false to the end.
func borrowed_time() -> bool:
	for id: StringName in MERCY:
		if applies(id):
			return true
	return false


## Is this idea switched on AND allowed on the run in play?
func applies(id: StringName) -> bool:
	return _active.has(id) and _run_allows()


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
	# Same rule as `breakable.gd` `_level_id()`: `Level3` and `level_3` both read as `level_3` (#1585).
	var text: String = String(scene.name).to_snake_case()
	if text.begins_with("level_") and text.substr(6).is_valid_int() and Progress.LEVELS.has(StringName(text)):
		return StringName(text)
	return &""


## Starts a run on this level (tests and dev scenes; the game goes by the current scene).
func set_level(id: StringName) -> void:
	level_id = id
	_start_run()
	_refresh()
	changed.emit()


## Badges earned on a level, in the order they were earned.
func badges(for_level: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	var list: Variant = _badges.get(String(for_level), [])
	if list is Array:
		for entry: Variant in (list as Array):
			out.append(StringName(str(entry)))
	return out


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
	var active_names: Array = []
	for id: StringName in _active:
		active_names.append(String(id))
	var data: Dictionary = {"version": VERSION, "contraband": _contraband, "active": active_names, "badges": _badges}
	return SafeSave.write_text(save_path, JSON.stringify(data))


func load_state() -> void:
	_contraband.clear()
	_active.clear()
	_badges = {}
	var parsed: Variant = SafeSave.read_json(save_path)
	if not (parsed is Dictionary):
		_refresh()
		return
	var data: Dictionary = parsed
	var version: Variant = data.get("version", VERSION)
	if not ((version is float or version is int) and int(version) == VERSION):
		_refresh()
		return
	if data.get("contraband") is Array:
		for key: Variant in (data["contraband"] as Array):
			if (key is String or key is StringName) and not _contraband.has(str(key)):
				_contraband.append(str(key))
	if data.get("badges") is Dictionary:
		for key: Variant in (data["badges"] as Dictionary):
			var list: Variant = (data["badges"] as Dictionary)[key]
			if list is Array:
				_badges[str(key)] = (list as Array).map(func(e: Variant) -> String: return str(e))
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
	_badges = {}
	_save_if_enabled()
	_start_run()
	_refresh()
	changed.emit()


func _on_ledger_item_found(for_level: StringName, kind: StringName, item_id: StringName) -> void:
	if kind == &"contraband":
		on_contraband(for_level, item_id)


func _on_level_completed(finished: StringName, _time: float) -> void:
	_award_badges(finished)


## A badge per Spite idea that applied when the level was finished, unless a Mercy idea was on.
## Never points: badges are only a mark on the level card.
func _award_badges(finished: StringName) -> void:
	if not _run_allows() or _run_level != finished:
		return
	for id: StringName in MERCY:
		if _active.has(id):
			return
	var key := String(finished)
	var list: Array = _badges.get(key, [])
	var added := false
	for id: StringName in SPITE_IDS:
		if _active.has(id) and not list.has(String(id)):
			list.append(String(id))
			added = true
	if added:
		_badges[key] = list
		_save_if_enabled()
		changed.emit()


func _on_scene_changed() -> void:
	_start_run()
	_refresh()


func _start_run() -> void:
	_run_level = current_level()
	_run_scene = _scene_id()
	_run_finished = can_use(_run_level)


## Was the level in play already finished when this run started? Never re-read mid-run: `Progress` records
## a first clear before other `level_completed` listeners ask. A level or scene not captured yet (nodes
## ask from `_ready`, before `scene_changed`) starts its run here.
func _run_allows() -> bool:
	if current_level() != _run_level or _scene_id() != _run_scene:
		_start_run()
	return debug_override or _run_finished


func _scene_id() -> int:
	var scene: Node = get_tree().current_scene if is_inside_tree() else null
	return scene.get_instance_id() if scene != null else 0


func _save_if_enabled() -> void:
	if autosave:
		save_state()


## Adds or frees each effect node so it exists exactly while it should run.
func _refresh() -> void:
	if not is_inside_tree():
		return
	var usable: bool = _run_allows()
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
