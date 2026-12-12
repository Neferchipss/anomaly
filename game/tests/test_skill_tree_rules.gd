extends RefCounted
## DESIGN.md → Progression (D-005) buying rules, checked against `SkillTree` data and the `Skills` autoload (contract `skills`).
## Costs by row, row-2 and fork prerequisites, fork locks, free respec, restart restores the arena-entry picks,
## and the 27-point ceiling (15 of 18 nodes). Each case builds its own `Skills` node on a temp save (tree reset).
## Node effects, tool gates and `test_skills.gd` cover the rest; this file pins the rules the design states.

const SkillsScript := preload("res://autoload/skills.gd")
const SkillTreeScript := preload("res://core/skill_tree.gd")
const TEST_PATH := "user://skill_tree_rules_test.cfg"
const DESIGN_POINTS := 27
const DESIGN_MAX_NODES := 15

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


## The first test of a run starts before the root window is in the tree; nodes added to it then never
## get `_ready` (no load, no Events wiring). Wait one frame so each case runs like the rest of the suite.
func _tree_live() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if not tree.root.is_inside_tree():
		await tree.process_frame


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


## Reaches level 3 (the forks open from its start) without paying a level point, so the 27 stay exact.
func _reach_level_3(s: Node) -> void:
	s.call(&"_reach_level", 3)


func test_every_row_1_node_costs_1_row_2_costs_2_and_forks_cost_3() -> void:
	await _tree_live()
	var seen: int = 0
	for def: Dictionary in SkillTreeScript.NODES:
		seen += 1
		var want: int = 1
		if int(def["row"]) == 2:
			want = 2
		elif int(def["row"]) == SkillTreeScript.FORK_ROW:
			want = 3
		if int(def["cost"]) != want:
			fail("%s (row %d) must cost %d, has %d" % [def["id"], def["row"], want, def["cost"]])
	if seen != 18:
		fail("expected 18 nodes, got %d" % seen)


func test_buying_costs_what_the_row_says() -> void:
	await _tree_live()
	var s: Node = _fresh()
	s.call(&"award", &"t", DESIGN_POINTS)
	_reach_level_3(s)
	var before: int = s.call(&"points_free")
	for id: StringName in [&"quick_hands", &"hang_time", &"slow_burn"]:
		if not s.call(&"buy", id):
			fail("row-1 node %s must buy with points to spare" % id)
	if before - int(s.call(&"points_free")) != 3:
		fail("three row-1 nodes must cost 3 points in all")
	# Each column's row-1 node is already owned above, so its row-2 node opens and costs 2.
	for pair: Array in [[&"chain_feed", &"quick_hands"], [&"wind_loader", &"hang_time"], [&"blood_rush", &"slow_burn"]]:
		var row2_before: int = s.call(&"points_free")
		if not s.call(&"buy", pair[0]):
			fail("row-2 node %s should buy after %s in its column" % [pair[0], pair[1]])
		elif row2_before - int(s.call(&"points_free")) != 2:
			fail("row-2 node %s must cost 2" % pair[0])
	_drop(s)


func test_row_2_needs_a_row_1_node_in_its_column() -> void:
	await _tree_live()
	var s: Node = _fresh()
	s.call(&"award", &"t", 20)
	if s.call(&"can_buy", &"chain_feed"):
		fail("row 2 must be locked with nothing owned")
	s.call(&"buy", &"hang_time")  # skyline row 1, not marksman
	if s.call(&"can_buy", &"chain_feed"):
		fail("a row-1 node in another column must not open row 2")
	if s.call(&"buy", &"chain_feed"):
		fail("buy must refuse row 2 without its column's row-1 node")
	if not s.call(&"buy", &"quick_hands"):
		fail("row 1 is always open")
	if not s.call(&"buy", &"chain_feed"):
		fail("row 2 must open after a row-1 node in its column")
	_drop(s)


func test_fork_needs_three_nodes_in_its_column_and_level_3() -> void:
	await _tree_live()
	var s: Node = _fresh()
	s.call(&"award", &"t", DESIGN_POINTS)
	s.call(&"buy", &"quick_hands")
	s.call(&"buy", &"scavenger")
	if s.call(&"forks_open"):
		fail("forks stay shut before level 3")
	if s.call(&"can_buy", &"deadeye"):
		fail("a fork with two nodes in its column and before level 3 must fail")
	s.call(&"buy", &"chain_feed")  # three owned in marksman now
	if s.call(&"can_buy", &"deadeye"):
		fail("a fork with three nodes but before level 3 must fail")
	_reach_level_3(s)
	if not s.call(&"forks_open"):
		fail("forks open from the start of level 3")
	if not s.call(&"buy", &"deadeye"):
		fail("deadeye must buy with three nodes in marksman, level 3 and 3 points")
	_drop(s)


func test_fork_with_only_two_nodes_fails_even_at_level_3() -> void:
	await _tree_live()
	var s: Node = _fresh()
	s.call(&"award", &"t", DESIGN_POINTS)
	_reach_level_3(s)
	s.call(&"buy", &"quick_hands")
	s.call(&"buy", &"scavenger")
	if s.call(&"can_buy", &"deadeye"):
		fail("a fork with only two nodes in its column must fail at level 3")
	_drop(s)


func test_buying_one_fork_side_locks_the_other_until_respec() -> void:
	await _tree_live()
	var s: Node = _fresh()
	s.call(&"award", &"t", DESIGN_POINTS)
	_reach_level_3(s)
	s.call(&"buy", &"quick_hands")
	s.call(&"buy", &"scavenger")
	s.call(&"buy", &"chain_feed")
	if not s.call(&"buy", &"deadeye"):
		fail("deadeye must buy first")
	if s.call(&"can_buy", &"domino") or s.call(&"buy", &"domino"):
		fail("owning deadeye must lock domino")
	s.call(&"refund_all")
	if s.call(&"owns", &"deadeye"):
		fail("respec must clear deadeye")
	s.call(&"buy", &"quick_hands")
	s.call(&"buy", &"scavenger")
	s.call(&"buy", &"chain_feed")
	if not s.call(&"can_buy", &"domino"):
		fail("after respec the other fork side must be buyable again")
	_drop(s)


func test_respec_returns_every_point_and_clears_the_tree() -> void:
	await _tree_live()
	var s: Node = _fresh()
	s.call(&"award", &"t", DESIGN_POINTS)
	_reach_level_3(s)
	s.call(&"buy", &"quick_hands")
	s.call(&"buy", &"scavenger")
	s.call(&"buy", &"chain_feed")
	s.call(&"buy", &"deadeye")
	s.call(&"refund_all")
	if s.call(&"points_free") != DESIGN_POINTS or s.call(&"points_earned") != DESIGN_POINTS:
		fail("respec must return every point: free %d, earned %d" % [s.call(&"points_free"), s.call(&"points_earned")])
	if not s.call(&"owned_ids").is_empty():
		fail("respec must clear the tree, still owns %s" % [s.call(&"owned_ids")])
	_drop(s)


func test_respec_is_refused_while_the_tree_is_closed() -> void:
	await _tree_live()
	var s: Node = _fresh()
	s.call(&"award", &"t", 3)
	s.call(&"buy", &"quick_hands")
	Events.arena_started.emit(&"l1_a1_dry_cistern")
	s.call(&"refund_all")
	if not s.call(&"owns", &"quick_hands") or s.call(&"points_free") != 2:
		fail("respec must not run while the tree is closed: owns %s free %d" % [s.call(&"owns", &"quick_hands"), s.call(&"points_free")])
	_drop(s)


func test_picks_held_at_arena_entry_come_back_after_a_restart() -> void:
	await _tree_live()
	var s: Node = _fresh()
	s.call(&"award", &"t", 3)
	s.call(&"buy", &"quick_hands")
	s.call(&"buy", &"chain_feed")
	Events.arena_started.emit(&"l1_a1_dry_cistern")
	Events.restart_requested.emit()
	if not s.call(&"owns", &"quick_hands") or not s.call(&"owns", &"chain_feed") or s.call(&"points_free") != 0:
		fail("a death must restore the picks held at arena entry")
	_drop(s)


func test_picks_held_at_arena_entry_survive_a_restart_from_the_save() -> void:
	await _tree_live()
	var s: Node = _fresh()
	s.call(&"award", &"t", 3)
	s.call(&"buy", &"quick_hands")
	Events.arena_started.emit(&"l1_a1_dry_cistern")
	s.get_parent().remove_child(s)
	s.free()
	var again: Node = _spawn()
	if not again.call(&"owns", &"quick_hands") or again.call(&"points_free") != 2:
		fail("picks held at arena entry must come back after a restart from the save: owns %s free %d owned %s" % [again.call(&"owns", &"quick_hands"), again.call(&"points_free"), again.call(&"owned_ids")])
	_drop(again)


func test_the_27_points_buy_at_most_15_of_18_nodes() -> void:
	await _tree_live()
	var ids: Array[StringName] = []
	for def: Dictionary in SkillTreeScript.NODES:
		ids.append(def["id"])
	if ids.size() != 18:
		fail("expected 18 nodes, got %d" % ids.size())
		return
	var memo: Dictionary = {}
	var best: int = _max_nodes(0, 0, ids, memo)
	if best > DESIGN_MAX_NODES:
		fail("27 points must buy at most 15 nodes, a legal sequence buys %d" % best)
	if best != DESIGN_MAX_NODES:
		fail("the design says 15 of 18 nodes are buyable with 27 points, the rules give %d" % best)


## Most nodes buyable from `owned` (bitmask over `ids`) with the points left, under the rules in
## DESIGN.md → Progression: row 2 needs a row-1 node in its column, a fork needs three owned nodes in its
## column and its other side unowned, forks open (level 3), no tool gates. Memoised on the owned set.
func _max_nodes(owned: int, spent: int, ids: Array[StringName], memo: Dictionary) -> int:
	if memo.has(owned):
		return memo[owned]
	var best: int = 0
	for i: int in ids.size():
		if owned & (1 << i):
			continue
		var def: Dictionary = SkillTreeScript.get_def(ids[i])
		var cost: int = int(def["cost"])
		if spent + cost > DESIGN_POINTS or not _legal(owned, def, ids):
			continue
		best = maxi(best, 1 + _max_nodes(owned | (1 << i), spent + cost, ids, memo))
	memo[owned] = best
	return best


func _legal(owned: int, def: Dictionary, ids: Array[StringName]) -> bool:
	var column: StringName = def["column"]
	var row: int = int(def["row"])
	var in_column: int = 0
	var row1_in_column: bool = false
	var other_side_owned: bool = false
	for j: int in ids.size():
		if not (owned & (1 << j)):
			continue
		var other: Dictionary = SkillTreeScript.get_def(ids[j])
		if other["column"] != column:
			continue
		in_column += 1
		if int(other["row"]) == 1:
			row1_in_column = true
		if def["fork_with"] != &"" and other["id"] == def["fork_with"]:
			other_side_owned = true
	if row == 2:
		return row1_in_column
	if row == SkillTreeScript.FORK_ROW:
		return in_column >= SkillTreeScript.FORK_NEEDS_OWNED and not other_side_owned
	return true
