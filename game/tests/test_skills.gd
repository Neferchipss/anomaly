extends RefCounted
## Headless tests for the D-005 skill tree brain: `SkillTree` data and the `Skills` autoload (contract `skills`).
## Each test builds its own `Skills` node on a temp save so the real autoload and saves stay untouched.

const SkillsScript := preload("res://autoload/skills.gd")
const SkillTreeScript := preload("res://core/skill_tree.gd")
const TEST_PATH := "user://skills_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _fresh() -> Node:
	DirAccess.remove_absolute(TEST_PATH)
	return _spawn()


## The real `Skills` autoload listens to the same `Events`; mute it while a test node runs so
## every signal and point is counted once.
func _set_real_listening(listening: bool) -> void:
	var real: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"Skills")
	if real == null:
		return
	var pairs: Array = [
		[Events.arena_started, &"_on_arena_started"],
		[Events.arena_cleared, &"_on_arena_cleared"],
		[Events.level_completed, &"_on_level_completed"],
		[Events.restart_requested, &"_on_restart_requested"],
	]
	for pair: Array in pairs:
		var sig: Signal = pair[0]
		var handler := Callable(real, pair[1])
		if listening and not sig.is_connected(handler):
			sig.connect(handler)
		elif not listening and sig.is_connected(handler):
			sig.disconnect(handler)


func _spawn() -> Node:
	_set_real_listening(false)
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", TEST_PATH)
	(Engine.get_main_loop() as SceneTree).root.add_child(skills)
	return skills


func _drop(skills: Node) -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(skills)
	skills.free()
	DirAccess.remove_absolute(TEST_PATH)
	_set_real_listening(true)


func test_nodes_have_the_18_ids_with_costs_rows_tools_and_forks() -> void:
	var expected: Dictionary = {
		&"quick_hands": [&"marksman", 1, 1, &"", &""],
		&"scavenger": [&"marksman", 1, 1, &"", &""],
		&"chain_feed": [&"marksman", 2, 2, &"", &""],
		&"cold_read": [&"marksman", 2, 2, &"rage", &""],
		&"deadeye": [&"marksman", 3, 3, &"", &"domino"],
		&"domino": [&"marksman", 3, 3, &"", &"deadeye"],
		&"hang_time": [&"skyline", 1, 1, &"", &""],
		&"quick_winch": [&"skyline", 1, 1, &"grapple", &""],
		&"wind_loader": [&"skyline", 2, 2, &"grapple", &""],
		&"return_charge": [&"skyline", 2, 2, &"satchel", &""],
		&"comet": [&"skyline", 3, 3, &"grapple", &"hawk"],
		&"hawk": [&"skyline", 3, 3, &"grapple", &"comet"],
		&"slow_burn": [&"redline", 1, 1, &"rage", &""],
		&"riposte": [&"redline", 1, 1, &"rage", &""],
		&"blood_rush": [&"redline", 2, 2, &"rage", &""],
		&"aftershock": [&"redline", 2, 2, &"rage", &""],
		&"second_round": [&"redline", 3, 3, &"rage", &"embers"],
		&"embers": [&"redline", 3, 3, &"rage", &"second_round"],
	}
	if SkillTreeScript.NODES.size() != 18:
		fail("expected 18 nodes, got %d" % SkillTreeScript.NODES.size())
	for id: StringName in expected:
		var def: Dictionary = SkillTreeScript.get_def(id)
		if def.is_empty():
			fail("missing node %s" % id)
			continue
		var want: Array = expected[id]
		var got: Array = [def["column"], def["row"], def["cost"], def["needs_tool"], def["fork_with"]]
		if got != want:
			fail("%s: expected %s, got %s" % [id, want, got])
	if not SkillTreeScript.get_def(&"nope").is_empty():
		fail("unknown id must give an empty definition")


func test_arena_points_cover_every_arena_the_levels_use() -> void:
	var dir: DirAccess = DirAccess.open("res://levels")
	if dir == null:
		fail("cannot open res://levels")
		return
	var ids: Array[StringName] = []
	_collect_arena_ids("res://levels", ids)
	if ids.is_empty():
		fail("found no arena ids under res://levels")
	for id: StringName in ids:
		if not SkillTreeScript.ARENA_POINTS.has(id):
			fail("ARENA_POINTS misses arena id %s" % id)
	for id: StringName in SkillTreeScript.ARENA_POINTS:
		if int(SkillTreeScript.ARENA_POINTS[id]) < 0:
			fail("negative points for %s" % id)
	# A §1: 9 arenas pay 9 points over L1-L4 (2 each) and L5 (1); L1-L4 are two arenas each here.
	var level_total: int = 0
	for id: StringName in SkillTreeScript.ARENA_POINTS:
		if SkillTreeScript.level_of_arena(id) in [1, 2]:
			level_total += int(SkillTreeScript.ARENA_POINTS[id])
	if level_total != 4:
		fail("levels 1-2 should pay 4 arena points, got %d" % level_total)
	if SkillTreeScript.arena_points(&"boss_arena") != 0:
		fail("the boss pays nothing")


func _collect_arena_ids(dir_path: String, out: Array[StringName]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for file_name: String in dir.get_files():
		if not file_name.ends_with(".tscn"):
			continue
		var text: String = FileAccess.get_file_as_string(dir_path.path_join(file_name))
		var regex := RegEx.new()
		regex.compile("(?m)^arena_id = &\"([a-z0-9_]+)\"")
		for m: RegExMatch in regex.search_all(text):
			var id := StringName(m.get_string(1))
			if not out.has(id):
				out.append(id)
	for sub: String in dir.get_directories():
		_collect_arena_ids(dir_path.path_join(sub), out)


func test_row_2_needs_a_row_1_node_in_its_column() -> void:
	var s: Node = _fresh()
	s.call(&"award", &"t", 20)
	if s.call(&"can_buy", &"chain_feed"):
		fail("row 2 must be locked with nothing owned")
	s.call(&"buy", &"hang_time")  # skyline row 1, not marksman
	if s.call(&"can_buy", &"chain_feed"):
		fail("a row-1 node in another column must not open row 2")
	if not s.call(&"buy", &"quick_hands"):
		fail("row 1 is always open")
	if not s.call(&"buy", &"chain_feed"):
		fail("row 2 must open after a row-1 node in its column")
	_drop(s)


func test_fork_needs_three_nodes_and_forks_open_and_locks_the_other_side() -> void:
	var s: Node = _fresh()
	s.call(&"award", &"t", 20)
	s.call(&"buy", &"quick_hands")
	s.call(&"buy", &"scavenger")
	if s.call(&"can_buy", &"deadeye"):
		fail("a fork needs 3 owned nodes in its column")
	s.call(&"buy", &"chain_feed")
	if s.call(&"forks_open"):
		fail("forks stay shut before level 3")
	if s.call(&"can_buy", &"deadeye"):
		fail("a fork needs forks_open()")
	Events.arena_started.emit(&"l3_a1_slanted_bazaar")
	Events.arena_cleared.emit(&"l3_a1_slanted_bazaar")
	if not s.call(&"forks_open"):
		fail("forks open from the start of level 3")
	if not s.call(&"buy", &"deadeye"):
		fail("deadeye should buy with 3 nodes, forks open and 3 points")
	if s.call(&"can_buy", &"domino"):
		fail("owning one side must lock the other")
	_drop(s)


func test_buy_fails_while_closed_and_works_after_clear_and_level_completed() -> void:
	var s: Node = _fresh()
	s.call(&"award", &"t", 5)
	var seen: Array[bool] = []
	Events.skills_open_changed.connect(func(open: bool) -> void: seen.append(open))
	if not s.call(&"is_open"):
		fail("the tree starts open")
	Events.arena_started.emit(&"l1_a1_dry_cistern")
	if s.call(&"is_open") or s.call(&"buy", &"quick_hands"):
		fail("buy must fail between arena_started and arena_cleared")
	Events.arena_cleared.emit(&"l1_a1_dry_cistern")
	if not s.call(&"is_open") or not s.call(&"buy", &"quick_hands"):
		fail("buy must work after arena_cleared")
	Events.arena_started.emit(&"l1_a2_windmill_basin")
	if s.call(&"buy", &"scavenger"):
		fail("closed again on the next arena_started")
	Events.level_completed.emit(&"level_1", 60.0)
	if not s.call(&"buy", &"scavenger"):
		fail("buy must work after level_completed")
	if seen.size() < 3 or seen[0] != false or seen[1] != true:
		fail("skills_open_changed must follow the window, got %s" % [seen])
	_drop(s)


func test_refund_all_returns_every_point() -> void:
	var s: Node = _fresh()
	s.call(&"award", &"t", 6)
	s.call(&"buy", &"quick_hands")
	s.call(&"buy", &"scavenger")
	s.call(&"buy", &"chain_feed")
	if s.call(&"points_free") != 2:
		fail("expected 2 free before refund, got %d" % s.call(&"points_free"))
	s.call(&"refund_all")
	if s.call(&"points_free") != 6 or s.call(&"points_earned") != 6:
		fail("refund_all must return every point")
	if s.call(&"owns", &"quick_hands"):
		fail("nothing is owned after refund_all")
	_drop(s)


func test_restart_requested_restores_the_picks_held_at_arena_started() -> void:
	var s: Node = _fresh()
	s.call(&"award", &"t", 5)
	s.call(&"buy", &"quick_hands")
	Events.arena_started.emit(&"l1_a1_dry_cistern")
	# nothing can change mid-arena; a respec after the clear then a restart must not undo it
	Events.restart_requested.emit()
	if not s.call(&"owns", &"quick_hands") or s.call(&"points_free") != 4:
		fail("a restart keeps the arena-entry picks")
	Events.arena_cleared.emit(&"l1_a1_dry_cistern")
	s.call(&"refund_all")
	Events.arena_started.emit(&"l1_a2_windmill_basin")
	s.call(&"set", &"_owned", {&"scavenger": true})  # a pick that sneaked in during the fight
	Events.restart_requested.emit()
	if s.call(&"owns", &"scavenger") or s.call(&"owns", &"quick_hands"):
		fail("restart must restore the picks held at arena_started (none)")
	Events.arena_cleared.emit(&"l1_a2_windmill_basin")
	s.call(&"buy", &"scavenger")
	Events.restart_requested.emit()
	if not s.call(&"owns", &"scavenger"):
		fail("a restart after the clear must not undo later picks")
	_drop(s)


func test_award_pays_each_source_once() -> void:
	var s: Node = _fresh()
	var got: Array = []
	Events.skill_point_awarded.connect(func(source: StringName, amount: int) -> void: got.append([source, amount]))
	if not s.call(&"award", &"feat:level_1", 1):
		fail("first award must pay")
	if s.call(&"award", &"feat:level_1", 1):
		fail("the same source must not pay twice")
	if not s.call(&"award", &"fun:level_1", 1) or s.call(&"points_earned") != 2:
		fail("another source pays on its own")
	if s.call(&"award", &"x", 0):
		fail("zero points is not an award")
	if got != [[&"feat:level_1", 1], [&"fun:level_1", 1]]:
		fail("skill_point_awarded emitted %s" % [got])
	_drop(s)


func test_clearing_an_arena_pays_its_arena_points_once() -> void:
	var s: Node = _fresh()
	var id: StringName = &"l2_a1_crusher_pit"
	var points: Array = []
	Events.skill_points_changed.connect(func(earned: int, free: int) -> void: points.append([earned, free]))
	Events.arena_started.emit(id)
	Events.arena_cleared.emit(id)
	var want: int = SkillTreeScript.ARENA_POINTS[id]
	if want <= 0 or s.call(&"points_earned") != want:
		fail("clearing %s should pay %d, got %d" % [id, want, s.call(&"points_earned")])
	Events.arena_started.emit(id)
	Events.arena_cleared.emit(id)
	if s.call(&"points_earned") != want:
		fail("clearing the same arena again must not pay again")
	Events.arena_started.emit(&"arena_demo")
	Events.arena_cleared.emit(&"arena_demo")
	if s.call(&"points_earned") != want:
		fail("a test arena pays nothing")
	if points.is_empty() or points[0] != [want, want]:
		fail("skill_points_changed should report (earned, free), got %s" % [points])
	Events.level_completed.emit(&"level_2", 10.0)
	if s.call(&"points_earned") != want + 1:
		fail("finishing a level pays 1")
	Events.level_completed.emit(&"level_5", 10.0)
	if s.call(&"points_earned") != want + 1:
		fail("level 5 pays no level point")
	_drop(s)


func test_points_and_nodes_survive_a_save_load_round_trip() -> void:
	var s: Node = _fresh()
	Events.level_completed.emit(&"level_2", 10.0)  # also reaches level 3
	s.call(&"award", &"feat:level_1", 4)
	s.call(&"buy", &"quick_hands")
	s.call(&"buy", &"scavenger")
	var earned: int = s.call(&"points_earned")
	var free: int = s.call(&"points_free")
	s.get_parent().remove_child(s)
	s.free()
	var again: Node = _spawn()
	if again.call(&"points_earned") != earned or again.call(&"points_free") != free:
		fail("points must survive: earned %d free %d" % [again.call(&"points_earned"), again.call(&"points_free")])
	if not again.call(&"owns", &"quick_hands") or not again.call(&"owns", &"scavenger") or again.call(&"owns", &"chain_feed"):
		fail("owned nodes must survive")
	if not again.call(&"forks_open"):
		fail("forks_open must survive")
	if again.call(&"award", &"feat:level_1", 4):
		fail("a paid source must stay paid after loading")
	_drop(again)


func test_a_damaged_save_starts_over() -> void:
	DirAccess.remove_absolute(TEST_PATH)
	var f: FileAccess = FileAccess.open(TEST_PATH, FileAccess.WRITE)
	f.store_string("this is [not a config")
	f.close()
	var s: Node = _spawn()
	if s.call(&"points_earned") != 0 or s.call(&"owns", &"quick_hands"):
		fail("a damaged save must load as empty")
	_drop(s)


## #1560: the skill save goes through SafeSave and leaves no temp file behind.
func test_a_normal_save_loads_and_leaves_no_temp_file() -> void:
	var s: Node = _fresh()
	s.call(&"award", &"feat:level_1", 4)
	var cfg := ConfigFile.new()
	if cfg.load(TEST_PATH) != OK:
		fail("the skill save must load after a normal save")
	if FileAccess.file_exists(TEST_PATH + ".tmp") or DirAccess.dir_exists_absolute(TEST_PATH + ".tmp"):
		fail("a normal save must leave no %s.tmp" % TEST_PATH)
	_drop(s)


## #1560: a save that cannot be written keeps the previous file and its values.
func test_a_failed_save_keeps_the_previous_file() -> void:
	var s: Node = _fresh()
	s.call(&"award", &"feat:level_1", 4)
	var earned: int = s.call(&"points_earned")
	var tmp: String = TEST_PATH + ".tmp"
	# A directory where the temp file goes makes the next write fail.
	DirAccess.make_dir_absolute(tmp)
	s.call(&"award", &"feat:level_2", 3)
	DirAccess.remove_absolute(tmp)
	s.get_parent().remove_child(s)
	s.free()
	var again: Node = _spawn()
	# The new node reads its save in `_ready`, which can wait for the next frame.
	await (Engine.get_main_loop() as SceneTree).process_frame
	if again.call(&"points_earned") != earned:
		fail("a failed save must keep the old file: earned %d, want %d" % [again.call(&"points_earned"), earned])
	_drop(again)


## Writes a save file by hand (a damaged or edited save), then loads it into a fresh `Skills` node.
## A new node reads its save in `_ready`, which Godot runs on the next frame, so wait one.
func _load_hand_made(owned: Array, paid: Dictionary, level_reached: int) -> Node:
	var cfg := ConfigFile.new()
	cfg.set_value("skills", "owned", owned)
	cfg.set_value("skills", "paid", paid)
	cfg.set_value("skills", "format", 2)
	cfg.set_value("skills", "level_reached", level_reached)
	cfg.save(TEST_PATH)
	var made: Node = _spawn()
	await (Engine.get_main_loop() as SceneTree).process_frame
	return made


func test_a_hand_edited_save_with_both_sides_of_a_fork_keeps_the_first_side() -> void:
	# deadeye comes before domino in the tree; both sides and three marksman nodes, at level 3.
	var s: Node = await _load_hand_made(["quick_hands", "scavenger", "chain_feed", "deadeye", "domino"], {"t": 20}, 3)
	if not s.call(&"owns", &"deadeye"):
		fail("the first side of a fork (by tree order) must be kept")
	if s.call(&"owns", &"domino"):
		fail("the second side of a fork must be dropped on load")
	if not s.call(&"owns", &"quick_hands") or not s.call(&"owns", &"chain_feed"):
		fail("the other legal picks must stay")
	_drop(s)


func test_a_hand_edited_row_2_pick_with_no_row_1_node_in_its_column_is_dropped() -> void:
	# chain_feed is marksman row 2; the save has no marksman row-1 node, only hang_time (skyline).
	var s: Node = await _load_hand_made(["hang_time", "chain_feed"], {"t": 20}, 1)
	if s.call(&"owns", &"chain_feed"):
		fail("a row-2 pick with no row-1 pick in its column must be dropped")
	if not s.call(&"owns", &"hang_time"):
		fail("a legal row-1 pick must stay")
	_drop(s)


func test_a_hand_edited_overspent_save_loads_with_no_picks() -> void:
	# Three nodes cost 4 points; the save earned only 3.
	var s: Node = await _load_hand_made(["quick_hands", "scavenger", "chain_feed"], {"t": 3}, 1)
	if not s.call(&"owned_ids").is_empty():
		fail("an overspent save must load with no picks, got %s" % [s.call(&"owned_ids")])
	if s.call(&"points_earned") != 3:
		fail("points earned must still load for an overspent save")
	_drop(s)


func test_a_legal_hand_made_save_loads_unchanged() -> void:
	var s: Node = await _load_hand_made(["quick_hands", "scavenger", "chain_feed", "deadeye"], {"t": 20}, 3)
	var ids: Array = s.call(&"owned_ids")
	var want: Array = [&"quick_hands", &"scavenger", &"chain_feed", &"deadeye"]
	if ids.size() != want.size():
		fail("a legal save must load unchanged, got %s" % [ids])
	for id: StringName in want:
		if not s.call(&"owns", id):
			fail("a legal save must load unchanged, missing %s" % [id])
	_drop(s)


func test_tool_availability_comes_from_the_player() -> void:
	var s: Node = _fresh()
	if s.call(&"is_tool_available", &"grapple") or s.call(&"is_tool_available", &"rage"):
		fail("with no player a fresh save has been given no tools (#1113)")
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var player := Node3D.new()
	player.add_to_group(&"player")
	var unlocks := ToolUnlocks.new()
	unlocks.name = "ToolUnlocks"
	player.add_child(unlocks)
	var rage := Rage.new()
	rage.name = "Rage"
	player.add_child(rage)
	tree.root.add_child(player)
	unlocks.start_with([&"grapple"])
	if not s.call(&"is_tool_available", &"grapple"):
		fail("grapple is unlocked")
	if s.call(&"is_tool_available", &"satchel"):
		fail("satchel is locked")
	if not s.call(&"is_tool_available", &"rage"):
		fail("a processing Rage node means Rage is on")
	rage.set_physics_process(false)
	if s.call(&"is_tool_available", &"rage"):
		fail("a Rage node with processing off means Rage is off")
	s.call(&"award", &"t", 5)
	if s.call(&"can_buy", &"return_charge") or s.call(&"can_buy", &"slow_burn"):
		fail("nodes for a locked tool can't be bought")
	if not s.call(&"can_buy", &"quick_winch"):
		fail("a node for an owned tool can be bought")
	tree.root.remove_child(player)
	player.free()
	_drop(s)
