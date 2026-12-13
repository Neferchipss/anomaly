extends Node
## D-005 skill tree state (autoload `Skills`), contract `skills` (#5): points, owned nodes,
## the spending window and the save. Node effects live in other lanes and ask `owns(id)` at trigger time.
## Saved to `user://skills.cfg` (headless runs use `user://skills_headless.cfg`, deleted at start).

const SkillTreeScript := preload("res://core/skill_tree.gd")
const PATH := "user://skills.cfg"
const HEADLESS_PATH := "user://skills_headless.cfg"
const SECTION := "skills"
## DESIGN.md Points (Decided 2026-12-11): the first clear of the final boss pays the 4 points once
## meant for the cut hard mode. `award` keeps it to once per save and refuses it under Borrowed Time.
const BOSS_CLEAR_POINTS := 4
## Levels 1-3 and the boss (#1507): the boss is level 4 for progression and tools.
const LEVEL_COUNT := 4
## The first two levels pay a second point for their second Ledger Mark (DESIGN.md fun layer, #1507).
const SECOND_MARK_LEVELS: Array[StringName] = [&"level_1", &"level_2"]
## Save format written by this build (`[skills] format`). Missing = pre-#1507 (5 levels).
const FORMAT := 2

## Where this instance saves. Tests set it before adding the node to the tree.
var save_path: String = ""

## Owned node id -> true.
var _owned: Dictionary = {}
## Source id -> points it paid (each pays once per save).
var _paid: Dictionary = {}
var _open: bool = true
## Highest level reached (the level before it was completed). Arena ids do not tell the level.
var _level_reached: int = 1
## Tools the story has given this save (`grapple`, `volley`, `satchel`, `rage`) -> true. Used when no player is in
## the scene (title screen), so Upgrades shows nodes locked for tools not given yet (D-005).
var _tools_given: Dictionary = {}
## level id -> Mark names seen this save (`_on_ledger_mark_completed`).
var _marks_seen: Dictionary = {}
## Picks held at the last `arena_started` / `boss_started`; only valid while that fight is running.
var _arena_picks: Array[StringName] = []
var _arena_picks_valid: bool = false


func _ready() -> void:
	if save_path == "":
		var headless: bool = DisplayServer.get_name() == "headless"
		# Headless runs (tests, bots) must never touch the player's own save.
		if headless and FileAccess.file_exists(HEADLESS_PATH):
			DirAccess.remove_absolute(HEADLESS_PATH)
		save_path = HEADLESS_PATH if headless else PATH
	_load()
	Events.arena_started.connect(_on_arena_started)
	Events.arena_cleared.connect(_on_arena_cleared)
	Events.level_completed.connect(_on_level_completed)
	Events.boss_started.connect(_on_boss_started)
	Events.boss_defeated.connect(_on_boss_defeated)
	Events.restart_requested.connect(_on_restart_requested)
	Events.tool_unlocked.connect(_on_tool_unlocked)
	Events.ledger_first_mark.connect(_on_ledger_first_mark)
	Events.ledger_mark_completed.connect(_on_ledger_mark_completed)


func owns(id: StringName) -> bool:
	return _owned.has(id)


func owned_ids() -> Array[StringName]:
	var out: Array[StringName] = []
	for id: StringName in _owned:
		out.append(id)
	return out


func points_earned() -> int:
	var total: int = 0
	for source: StringName in _paid:
		total += int(_paid[source])
	return total


func points_free() -> int:
	return points_earned() - _points_spent()


func is_open() -> bool:
	return _open


## Forks open from the start of Level 3 (A §3).
func forks_open() -> bool:
	return _level_reached >= SkillTreeScript.FORKS_OPEN_FROM_LEVEL


func can_buy(id: StringName) -> bool:
	var def: Dictionary = SkillTreeScript.get_def(id)
	if def.is_empty() or not _open or owns(id):
		return false
	if points_free() < int(def["cost"]):
		return false
	var column: StringName = def["column"]
	var row: int = int(def["row"])
	if row == 2 and not _owns_row(column, 1):
		return false
	if row == SkillTreeScript.FORK_ROW:
		if not forks_open() or _owned_in_column(column) < SkillTreeScript.FORK_NEEDS_OWNED:
			return false
		var other: StringName = def["fork_with"]
		if other != &"" and owns(other):
			return false
	# The story has not handed over this node's tool yet: it shows locked.
	return is_tool_available(def["needs_tool"])


func buy(id: StringName) -> bool:
	if not can_buy(id):
		return false
	_owned[id] = true
	_save()
	_announce_change()
	return true


## Gives every point back. Only while the tree is open.
func refund_all() -> void:
	if not _open or _owned.is_empty():
		return
	_owned.clear()
	_save()
	_announce_change()


## Pays `amount` points for `source_id` once per save. False if it already paid (or amount <= 0).
func award(source_id: StringName, amount: int) -> bool:
	if amount <= 0 or _paid.has(source_id) or _borrowed_time():
		return false
	_paid[source_id] = amount
	_save()
	Events.skill_point_awarded.emit(source_id, amount)
	_emit_points()
	return true


## Borrowed Time (Mercy Bad Ideas on): nothing pays and nothing is marked as paid.
func _borrowed_time() -> bool:
	var bad_ideas: Node = get_node_or_null(^"/root/BadIdeas") if is_inside_tree() else null
	return bad_ideas != null and bool(bad_ideas.call(&"borrowed_time"))


## Whether a tool-gated node can be used right now (A §2: otherwise it is shown locked).
## `grapple` and `satchel` come from the player's `ToolUnlocks` (contract `tool-unlocks`);
## `rage` is available while the player's `Rage` node is processing (a level that does not give Rage
## yet turns it off). With no player in the scene (menus), the saved record of tools the story has given
## decides. An empty tool means no gate.
func is_tool_available(tool: StringName) -> bool:
	if tool == &"":
		return true
	var player: Node = _find_player()
	if player == null:
		return _tools_given.has(tool)
	if tool == &"rage":
		var rage: Node = player.get_node_or_null(^"Rage")
		# Not `can_process()`: the pause menu, terminals and level-clear card pause the tree before
		# Upgrades shows, and that must not read as "Needs Rage" (#1584). A locked Rage also turns
		# its physics processing off; that flag does not change with pause (test stand-ins use it).
		if rage == null or not rage.is_physics_processing():
			return false
		return not rage.has_method(&"is_unlocked") or bool(rage.call(&"is_unlocked"))
	var unlocks: Node = player.get_node_or_null(^"ToolUnlocks")
	if unlocks == null:
		return true
	return bool(unlocks.call(&"is_unlocked", tool))


func _find_player() -> Node:
	var tree: SceneTree = get_tree()
	if tree == null:
		return null
	var grouped: Node = tree.get_first_node_in_group(&"player")
	if grouped != null:
		return grouped
	var scene: Node = tree.current_scene
	if scene == null:
		return null
	var found: Array[Node] = scene.find_children("*", "Player", true, false)
	return found[0] if not found.is_empty() else null


func _points_spent() -> int:
	var total: int = 0
	for id: StringName in _owned:
		total += int(SkillTreeScript.get_def(id).get("cost", 0))
	return total


func _owned_in_column(column: StringName) -> int:
	var count: int = 0
	for id: StringName in _owned:
		if SkillTreeScript.get_def(id).get("column") == column:
			count += 1
	return count


func _owns_row(column: StringName, row: int) -> bool:
	for id: StringName in _owned:
		var def: Dictionary = SkillTreeScript.get_def(id)
		if def.get("column") == column and int(def.get("row", 0)) == row:
			return true
	return false


func _announce_change() -> void:
	Events.skills_changed.emit()
	_emit_points()


func _emit_points() -> void:
	Events.skill_points_changed.emit(points_earned(), points_free())


## Opens the tree again. The main menu calls it: this autoload outlives a locked arena fight
## when the player leaves through the death screen.
func reopen() -> void:
	# Leaving a fight for the menu ends it: its entry picks must not come back later (#1584).
	_arena_picks_valid = false
	_set_open(true)


## RESTART LEVEL: the traversal before arena 1 again, with the saved tree (stale arena picks dropped).
func restart_level() -> void:
	_on_restart_requested()
	_arena_picks_valid = false
	reopen()


func _set_open(value: bool) -> void:
	if _open == value:
		return
	_open = value
	Events.skills_open_changed.emit(_open)


func _reach_level(level: int) -> void:
	level = mini(level, LEVEL_COUNT)
	if level > _level_reached:
		_level_reached = level
		_derive_tools_from_level()
		_save()


func _derive_tools_from_level() -> void:
	if _level_reached >= 2:
		_tools_given[&"rage"] = true
		_tools_given[&"grapple"] = true
	if _level_reached >= 3:
		_tools_given[&"volley"] = true
		_tools_given[&"satchel"] = true


## The level (1-3, or 4 = boss) whose start gives `tool`; 0 for a tool no level gives.
func _level_needed_for(tool: StringName) -> int:
	match tool:
		&"rage", &"grapple":
			return 2
		&"volley", &"satchel":
			return 3
	return 0


func _give_tool(tool: StringName) -> void:
	if _tools_given.has(tool):
		return
	_tools_given[tool] = true
	_save()


func _on_tool_unlocked(tool: StringName) -> void:
	if tool in [&"grapple", &"volley", &"satchel"]:
		_give_tool(tool)


func _on_arena_started(arena_id: StringName) -> void:
	if arena_id != &"l1_a1_dry_cistern":
		_give_tool(&"rage")
	_lock_for_fight()


func _on_arena_cleared(arena_id: StringName) -> void:
	_arena_picks_valid = false
	_set_open(true)
	award(StringName("arena:" + String(arena_id)), SkillTreeScript.arena_points(arena_id))


func _on_level_completed(level_id: StringName, _time_sec: float) -> void:
	_arena_picks_valid = false
	_set_open(true)
	# Finishing level N is standing at the start of level N + 1.
	var digits: String = String(level_id).trim_prefix("level_")
	if digits.is_valid_int():
		_reach_level(digits.to_int() + 1)
	award(StringName("level:" + String(level_id)), SkillTreeScript.level_points(level_id))


## D-006 fun layer: a level's first Ledger Mark pays one point (`award` keeps it to once per save).
func _on_ledger_first_mark(level_id: StringName, _mark: StringName) -> void:
	award(StringName("fun:" + String(level_id)), 1)


## #1507: in levels 1 and 2 the second Mark pays one more point. Counts the Marks this save has seen.
func _on_ledger_mark_completed(level_id: StringName, mark: StringName) -> void:
	if not SECOND_MARK_LEVELS.has(level_id):
		return
	var marks: Array = _marks_seen.get(String(level_id), [])
	if not marks.has(String(mark)):
		marks.append(String(mark))
	_marks_seen[String(level_id)] = marks
	if marks.size() == 2:
		award(StringName("fun2:" + String(level_id)), 1)


## The boss fight locks the tree like an arena but sends no `arena_started`, and pays nothing (D-005).
func _on_boss_started(_weakpoints_per_phase: Array[int]) -> void:
	_lock_for_fight()


## DESIGN.md Points: the final boss pays once (the boss itself pays no arena points, D-005).
func _on_boss_defeated() -> void:
	_arena_picks_valid = false
	_set_open(true)
	award(&"boss_clear", BOSS_CLEAR_POINTS)


func _lock_for_fight() -> void:
	_arena_picks = owned_ids()
	_arena_picks_valid = true
	_set_open(false)


## A death brings back the picks held when the arena or boss fight started.
func _on_restart_requested() -> void:
	if not _arena_picks_valid:
		return
	_owned.clear()
	for id: StringName in _arena_picks:
		_owned[id] = true
	_save()
	_announce_change()


## Reads the save again from scratch: what is held now is dropped first. Save slots (#1952) call it after
## putting a slot's file back, so the title and the next level see that save's upgrades.
func reload() -> void:
	_owned.clear()
	_paid.clear()
	_level_reached = 1
	_tools_given.clear()
	_marks_seen.clear()
	_arena_picks.clear()
	_arena_picks_valid = false
	_load()
	_set_open(true)
	_announce_change()


func _load() -> void:
	var cfg := ConfigFile.new()
	# A damaged save is expected input: keep the parser quiet and start over.
	var printing: bool = Engine.print_error_messages
	Engine.print_error_messages = false
	var err: Error = cfg.load(save_path)
	Engine.print_error_messages = printing
	if err != OK:
		return
	var owned: Variant = cfg.get_value(SECTION, "owned", [])
	if owned is Array:
		for item: Variant in owned:
			if (item is String or item is StringName) and not SkillTreeScript.get_def(StringName(item)).is_empty():
				_owned[StringName(item)] = true
	var paid: Variant = cfg.get_value(SECTION, "paid", {})
	if paid is Dictionary:
		for key: Variant in paid:
			var amount: Variant = (paid as Dictionary)[key]
			if (key is String or key is StringName) and amount is int and amount > 0:
				_paid[StringName(key)] = amount
	var old_format: bool = int(cfg.get_value(SECTION, "format", 1)) < FORMAT
	var reached: Variant = cfg.get_value(SECTION, "level_reached", 1)
	if reached is int:
		if old_format:
			# Pre-#1507 save: old 2 -> 1, 3 -> 2, 4 -> 3, 5 -> boss (4), 1 stays.
			reached = 4 if reached >= 5 else maxi(reached - 1, 1)
		_level_reached = clampi(reached, 1, LEVEL_COUNT)
	var seen: Variant = cfg.get_value(SECTION, "marks_seen", {})
	if seen is Dictionary:
		_marks_seen = (seen as Dictionary).duplicate()
	var given: Variant = cfg.get_value(SECTION, "tools_given", [])
	if given is Array:
		for item: Variant in given:
			if item is String or item is StringName:
				var tool: StringName = StringName(item)
				# A tool kept from an old save must still be earned at the mapped level.
				if old_format and _level_needed_for(tool) > _level_reached:
					continue
				_tools_given[tool] = true
	# Saves from before the record: derive it from how far the story got.
	_derive_tools_from_level()
	_owned = _legal_picks(_owned)


## A damaged or hand-edited save can hold picks the rules forbid. Re-check them in tree order
## (`SkillTree.NODES`), with the same rules `can_buy` applies at purchase: a row-2 pick needs a kept
## row-1 pick in its column, a fork needs three kept nodes in its column and forks open (level 3),
## and of a fork's two sides only the first by tree order is kept. Picks costing more than the points
## earned start the tree over (no picks at all). `_paid` and `_level_reached` must be loaded first.
func _legal_picks(read: Dictionary) -> Dictionary:
	var spent: int = 0
	for id: StringName in read:
		spent += int(SkillTreeScript.get_def(id).get("cost", 0))
	if spent > points_earned():
		return {}
	var kept: Dictionary = {}
	for def: Dictionary in SkillTreeScript.NODES:
		var id: StringName = def["id"]
		if not read.has(id):
			continue
		var column: StringName = def["column"]
		var row: int = int(def["row"])
		if row == 2 and _kept_in_column(kept, column, 1) == 0:
			continue
		if row == SkillTreeScript.FORK_ROW:
			if not forks_open() or _kept_in_column(kept, column) < SkillTreeScript.FORK_NEEDS_OWNED:
				continue
			var other: StringName = def["fork_with"]
			if other != &"" and kept.has(other):
				continue
		kept[id] = true
	return kept


## Kept picks in `column`; with `row` > 0, only those in that row.
func _kept_in_column(kept: Dictionary, column: StringName, row: int = 0) -> int:
	var count: int = 0
	for id: StringName in kept:
		var def: Dictionary = SkillTreeScript.get_def(id)
		if def.get("column") == column and (row == 0 or int(def.get("row", 0)) == row):
			count += 1
	return count


func _save() -> void:
	var cfg := ConfigFile.new()
	var owned: Array[String] = []
	for id: StringName in _owned:
		owned.append(String(id))
	var paid: Dictionary = {}
	for source: StringName in _paid:
		paid[String(source)] = _paid[source]
	cfg.set_value(SECTION, "owned", owned)
	cfg.set_value(SECTION, "paid", paid)
	cfg.set_value(SECTION, "format", FORMAT)
	cfg.set_value(SECTION, "marks_seen", _marks_seen)
	cfg.set_value(SECTION, "level_reached", _level_reached)
	var given: Array[String] = []
	for tool: StringName in _tools_given:
		given.append(String(tool))
	cfg.set_value(SECTION, "tools_given", given)
	# Through SafeSave like the Ledger and progress saves: a crash mid-write keeps the old file.
	if not SafeSave.write_config(cfg, save_path):
		push_warning("Skills: could not save %s" % save_path)
