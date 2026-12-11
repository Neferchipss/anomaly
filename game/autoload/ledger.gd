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

const MARK_SALVAGE := &"salvage"
const MARK_REMNANTS := &"remnants"
const MARK_SECRET := &"secret"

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
	var level: Dictionary = _level(level_id)
	if not _add_unique(level["salvage"], prop_id):
		return false
	_found(level_id, &"salvage", prop_id)
	if (level["salvage"] as Array).size() >= SALVAGE_MARK:
		_complete_mark(level_id, MARK_SALVAGE)
	_save_if_enabled()
	return true


func report_remnant(level_id: StringName, remnant_id: StringName) -> bool:
	var level: Dictionary = _level(level_id)
	if not _add_unique(level["remnants"], remnant_id):
		return false
	_found(level_id, &"remnant", remnant_id)
	if (level["remnants"] as Array).size() >= REMNANTS_MARK:
		_complete_mark(level_id, MARK_REMNANTS)
	_save_if_enabled()
	return true


## The Secret Mark is the open (non-tool) Secret.
func report_secret(level_id: StringName, secret_id: StringName, is_tool_secret: bool) -> bool:
	var level: Dictionary = _level(level_id)
	var secrets: Dictionary = level["secrets"]
	if secrets.has(String(secret_id)):
		return false
	secrets[String(secret_id)] = is_tool_secret
	_found(level_id, &"secret", secret_id)
	if not is_tool_secret:
		_complete_mark(level_id, MARK_SECRET)
	_save_if_enabled()
	return true


func report_contraband(level_id: StringName, id: StringName) -> bool:
	var level: Dictionary = _level(level_id)
	if not _add_unique(level["contraband"], id):
		return false
	_found(level_id, &"contraband", id)
	_save_if_enabled()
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
	var file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	if file == null:
		push_warning("Ledger: cannot write %s (error %d)" % [save_path, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify({"version": VERSION, "levels": _levels}))
	return true


## Replaces the in-memory state with the file's. A missing, broken or other-version file leaves an empty ledger.
func load_ledger() -> void:
	_levels = {}
	if not FileAccess.file_exists(save_path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if not (parsed is Dictionary) or not ((parsed as Dictionary).get("levels") is Dictionary):
		push_warning("Ledger: %s is not a valid ledger file; starting empty." % save_path)
		return
	if int((parsed as Dictionary).get("version", -1)) != VERSION:
		push_warning("Ledger: %s is version %s, expected %d; starting empty." % [save_path, str((parsed as Dictionary).get("version")), VERSION])
		return
	var saved: Dictionary = (parsed as Dictionary)["levels"]
	for key: Variant in saved.keys():
		if not (saved[key] is Dictionary):
			continue
		var src: Dictionary = saved[key]
		var level: Dictionary = _new_level()
		for list_key: String in ["salvage", "remnants", "contraband", "marks"]:
			if src.get(list_key) is Array:
				for item: Variant in (src[list_key] as Array):
					_add_unique(level[list_key], StringName(str(item)))
		if src.get("secrets") is Dictionary:
			var secrets_src: Dictionary = src["secrets"]
			for secret_id: Variant in secrets_src.keys():
				(level["secrets"] as Dictionary)[str(secret_id)] = bool(secrets_src[secret_id])
		level["first_mark"] = str(src.get("first_mark", ""))
		_levels[str(key)] = level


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


func _found(level_id: StringName, kind: StringName, item_id: StringName) -> void:
	Events.ledger_item_found.emit(level_id, kind, item_id)


func _complete_mark(level_id: StringName, mark: StringName) -> void:
	# Borrowed Time (Mercy Bad Ideas on): the run completes no Marks.
	var bad_ideas: Node = get_node_or_null(^"/root/BadIdeas") if is_inside_tree() else null
	if bad_ideas != null and bool(bad_ideas.call(&"borrowed_time")):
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
