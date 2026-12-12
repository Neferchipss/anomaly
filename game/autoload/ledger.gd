extends Node
## Ledger autoload (`Ledger`): per-level tally of Salvage, Remnants, Secrets and Contraband
## (design D-006, proposal C). Other lanes only report finds here; the Ledger counts each id once
## per save, announces Marks on `Events` and saves to `user://ledger.json`.
## It does NOT pay the skill point (waits on the skill tree, #523): listen to `Events.ledger_first_mark`.

const SAVE_PATH := "user://ledger.json"
## Headless runs (tests, bots) save here, wiped at start, so they never touch the player's own ledger.
const HEADLESS_PATH := "user://ledger_headless.json"
const VERSION := 1

## Fixed counts per level (D-006 section 1-3).
const SALVAGE_TOTAL := 12
const SALVAGE_MARK := 10
const REMNANTS_TOTAL := 5
const REMNANTS_MARK := 3
const SECRETS_TOTAL := 2

## Levels that exist; save entries for other ids are dropped on load.
const LEVEL_IDS: Array[String] = ["level_1", "level_2", "level_3", "level_4", "level_5"]

const MARK_SALVAGE := &"salvage"
const MARK_REMNANTS := &"remnants"
const MARK_SECRET := &"secret"

## Contraband id of the 100% Ledger award (D-006 C section 4): every level's full Ledger.
const LEDGER_COMPLETE := &"ledger_complete"

## Where this instance saves. Empty = chosen in `_ready` (headless: HEADLESS_PATH, else SAVE_PATH).
## Tests set it before adding the node to the tree, or before `load_ledger` on a bare instance.
var save_path: String = ""
## When false nothing is written to disk.
var autosave: bool = true

## level_id (String) -> { "salvage": Array, "remnants": Array, "secrets": Dictionary id -> is_tool,
## "contraband": Array, "marks": Array of mark names, "first_mark": String ("" until one is done) }
var _levels: Dictionary = {}


func _ready() -> void:
	if save_path == "":
		var headless: bool = DisplayServer.get_name() == "headless"
		# Headless runs (tests, bots) must never touch the player's own save.
		if headless and FileAccess.file_exists(HEADLESS_PATH):
			DirAccess.remove_absolute(HEADLESS_PATH)
		save_path = HEADLESS_PATH if headless else SAVE_PATH
	load_ledger()


## Returns true if this prop was new.
func report_salvage(level_id: StringName, prop_id: StringName) -> bool:
	if _borrowed_time():
		return false
	var level: Dictionary = _level(level_id)
	if not _add_unique(level["salvage"], prop_id):
		return false
	_found(level_id, &"salvage", prop_id)
	if (level["salvage"] as Array).size() >= SALVAGE_MARK:
		_complete_mark(level_id, MARK_SALVAGE)
	_check_ledger_complete(level_id)
	_save_if_enabled()
	return true


func report_remnant(level_id: StringName, remnant_id: StringName) -> bool:
	if _borrowed_time():
		return false
	var level: Dictionary = _level(level_id)
	if not _add_unique(level["remnants"], remnant_id):
		return false
	_found(level_id, &"remnant", remnant_id)
	if (level["remnants"] as Array).size() >= REMNANTS_MARK:
		_complete_mark(level_id, MARK_REMNANTS)
	_check_ledger_complete(level_id)
	_save_if_enabled()
	return true


## The Secret Mark is the open (non-tool) Secret.
func report_secret(level_id: StringName, secret_id: StringName, is_tool_secret: bool) -> bool:
	if _borrowed_time():
		return false
	var level: Dictionary = _level(level_id)
	var secrets: Dictionary = level["secrets"]
	if secrets.has(String(secret_id)):
		return false
	secrets[String(secret_id)] = is_tool_secret
	_found(level_id, &"secret", secret_id)
	if not is_tool_secret:
		_complete_mark(level_id, MARK_SECRET)
	_check_ledger_complete(level_id)
	_save_if_enabled()
	return true


func report_contraband(level_id: StringName, id: StringName) -> bool:
	var level: Dictionary = _level(level_id)
	if not _add_unique(level["contraband"], id):
		return false
	_found(level_id, &"contraband", id)
	_save_if_enabled()
	return true


## True when every level in `Progress.LEVELS` has all its Salvage, Remnants and Secrets.
func is_ledger_complete() -> bool:
	for id: StringName in Progress.LEVELS:
		var level: Dictionary = _levels.get(String(id), {})
		if level.is_empty():
			return false
		if (level["salvage"] as Array).size() < SALVAGE_TOTAL or (level["remnants"] as Array).size() < REMNANTS_TOTAL \
				or (level["secrets"] as Dictionary).size() < SECRETS_TOTAL:
			return false
	return true


## Counts and Marks for one level (a fresh copy; safe to keep).
## Keys: salvage, remnants, secrets, contraband (ints), `*_total`, marks (Dictionary mark -> bool),
## mark_done (any Mark), items (ids found per kind).
func get_level(level_id: StringName) -> Dictionary:
	var level: Dictionary = _levels.get(String(level_id), _new_level())
	var marks: Array = level["marks"]
	return {
		"salvage": (level["salvage"] as Array).size(),
		"salvage_total": SALVAGE_TOTAL,
		"remnants": (level["remnants"] as Array).size(),
		"remnants_total": REMNANTS_TOTAL,
		"secrets": (level["secrets"] as Dictionary).size(),
		"secrets_total": SECRETS_TOTAL,
		"contraband": (level["contraband"] as Array).size(),
		"marks": {
			"salvage": marks.has("salvage"),
			"remnants": marks.has("remnants"),
			"secret": marks.has("secret"),
		},
		"mark_done": not marks.is_empty(),
		"items": {
			"salvage": (level["salvage"] as Array).duplicate(),
			"remnants": (level["remnants"] as Array).duplicate(),
			"secrets": (level["secrets"] as Dictionary).duplicate(),
			"contraband": (level["contraband"] as Array).duplicate(),
		},
	}


func save_ledger() -> bool:
	return SafeSave.write_text(save_path, JSON.stringify({"version": VERSION, "levels": _levels}))


## Replaces the in-memory state with the file's. A missing, broken or other-version file leaves an empty ledger.
func load_ledger() -> void:
	_levels = {}
	var parsed: Variant = SafeSave.read_json(save_path)
	if not (parsed is Dictionary) or not ((parsed as Dictionary).get("levels") is Dictionary):
		return
	var version: Variant = (parsed as Dictionary).get("version", VERSION)
	if not ((version is float or version is int) and int(version) == VERSION):
		return
	if int((parsed as Dictionary).get("version", -1)) != VERSION:
		push_warning("Ledger: %s is version %s, expected %d; starting empty." % [save_path, str((parsed as Dictionary).get("version")), VERSION])
		return
	var saved: Dictionary = (parsed as Dictionary)["levels"]
	for key: Variant in saved.keys():
		if not (saved[key] is Dictionary):
			continue
		if not (str(key) in LEVEL_IDS):
			continue
		var src: Dictionary = saved[key]
		var level: Dictionary = _new_level()
		for list_key: String in ["salvage", "remnants", "contraband", "marks"]:
			if src.get(list_key) is Array:
				for item: Variant in (src[list_key] as Array):
					if (item is String or item is StringName or item is int or item is float) \
							and (level[list_key] as Array).size() < _cap(list_key):
						_add_unique(level[list_key], StringName(str(item)))
		if src.get("secrets") is Dictionary:
			var secrets_src: Dictionary = src["secrets"]
			for secret_id: Variant in secrets_src.keys():
				if (level["secrets"] as Dictionary).size() >= SECRETS_TOTAL:
					break
				(level["secrets"] as Dictionary)[str(secret_id)] = secrets_src[secret_id] is bool and secrets_src[secret_id]
		var first: Variant = src.get("first_mark", "")
		level["first_mark"] = first if first is String else ""
		_levels[str(key)] = level
	_check_ledger_complete(Progress.LEVELS[Progress.LEVELS.size() - 1])


func _cap(list_key: String) -> int:
	match list_key:
		"salvage":
			return SALVAGE_TOTAL
		"remnants":
			return REMNANTS_TOTAL
		"marks":
			return 3
	return 1000000


## Wipes everything (new game).
func reset() -> void:
	_levels = {}
	_save_if_enabled()


func _new_level() -> Dictionary:
	return {"salvage": [], "remnants": [], "secrets": {}, "contraband": [], "marks": [], "first_mark": ""}


func _level(level_id: StringName) -> Dictionary:
	var key: String = String(level_id)
	if not _levels.has(key):
		_levels[key] = _new_level()
	return _levels[key]


func _add_unique(list: Array, id: StringName) -> bool:
	var s: String = String(id)
	if list.has(s):
		return false
	list.append(s)
	return true


## Reports the 100% Contraband once (never twice, in any level). Returns true if it was new.
func _check_ledger_complete(level_id: StringName) -> bool:
	if not is_ledger_complete():
		return false
	for level: Dictionary in _levels.values():
		if (level["contraband"] as Array).has(String(LEDGER_COMPLETE)):
			return false
	return report_contraband(level_id, LEDGER_COMPLETE)


func _found(level_id: StringName, kind: StringName, item_id: StringName) -> void:
	Events.ledger_item_found.emit(level_id, kind, item_id)


## Borrowed Time (Mercy Bad Ideas on): finds are not recorded at all, so a later honest run still
## finds them and completes the Mark.
func _borrowed_time() -> bool:
	var bad_ideas: Node = get_node_or_null(^"/root/BadIdeas") if is_inside_tree() else null
	return bad_ideas != null and bool(bad_ideas.call(&"borrowed_time"))


func _complete_mark(level_id: StringName, mark: StringName) -> void:
	if _borrowed_time():
		return
	var level: Dictionary = _level(level_id)
	var marks: Array = level["marks"]
	if marks.has(String(mark)):
		return
	marks.append(String(mark))
	Events.ledger_mark_completed.emit(level_id, mark)
	if String(level["first_mark"]) == "":
		level["first_mark"] = String(mark)
		Events.ledger_first_mark.emit(level_id, mark)


func _save_if_enabled() -> void:
	if autosave:
		save_ledger()
