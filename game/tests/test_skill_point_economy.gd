extends RefCounted
## Headless test for the D-005 skill-point economy (DESIGN.md → Progression): one full run through
## `SkillTree.ARENA_POINTS`, `LEVEL_POINTS` and the fun-layer / feat awards, checked against the
## numbers the design promises. Uses its own `Skills` node on a temp save; the real autoload is muted
## while it runs so nothing leaks into a player's save (#816).

const SkillsScript := preload("res://autoload/skills.gd")
const SkillTreeScript := preload("res://core/skill_tree.gd")
const TEST_PATH := "user://skill_point_economy_test.cfg"

## Guaranteed points on entering each level (L1..L3), per DESIGN.md (#1507).
const ENTERING_POINTS: Array[int] = [0, 4, 8]
const AFTER_LEVEL_3 := 13
## 13 + the three feats that can still be paid (L1-L3) + the Ledger's five points.
const AFTER_FEATS_AND_LEDGER := 21
## The arenas of each level (DESIGN "Levels: 3 levels + the boss").
const LEVEL_ARENAS: Array = [
	["l1_a1_dry_cistern", "l1_a2_windmill_basin", "l2_a1_crusher_pit"],
	["l2_a2_hanging_derrick", "l3_a1_slanted_bazaar", "l3_a2_overpass_plaza"],
	["l4_a1_checkpoint_rampart", "l4_a2_killing_yard", "l5_a1_furnace_foundry"],
]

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
		[Events.ledger_first_mark, &"_on_ledger_first_mark"],
		[Events.ledger_mark_completed, &"_on_ledger_mark_completed"],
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


## The runner calls each test before the first frame when this file runs alone; the scene root only
## takes children (and runs their `_ready`) once a frame has passed. Wait for it so the node connects.
func _tree_ready() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if not tree.root.is_node_ready():
		await tree.process_frame


func _drop(skills: Node) -> void:
	(Engine.get_main_loop() as SceneTree).root.remove_child(skills)
	skills.free()
	DirAccess.remove_absolute(TEST_PATH)
	_set_real_listening(true)


func _pay_ledger_and_feats(skills: Node) -> void:
	for level: int in range(1, 4):
		skills.call(&"award", StringName("feat:level_%d" % level), 1)
		var id := StringName("level_%d" % level)
		Events.ledger_first_mark.emit(id, &"salvage")
		Events.ledger_mark_completed.emit(id, &"salvage")
		Events.ledger_mark_completed.emit(id, &"remnants")


func test_the_levels_hold_the_nine_arenas_of_the_points_table() -> void:
	var total: int = 0
	for arenas: Array in LEVEL_ARENAS:
		for id: String in arenas:
			var points: int = SkillTreeScript.ARENA_POINTS.get(StringName(id), 0)
			if points != 1:
				fail("%s: expected 1 point, got %d" % [id, points])
			total += points
	if total != 9:
		fail("expected 9 arena points in all, got %d" % total)
	for id: StringName in SkillTreeScript.ARENA_POINTS:
		if SkillTreeScript.level_of_arena(id) == 0 and SkillTreeScript.ARENA_POINTS[id] != 0:
			fail("%s is not a level arena and must pay nothing, got %d" % [id, SkillTreeScript.ARENA_POINTS[id]])


func test_a_full_run_pays_exactly_the_design_points_at_each_level() -> void:
	await _tree_ready()
	var s: Node = _fresh()

	# Step 2: each level's arenas, then finishing it.
	for level: int in range(1, 4):
		var before: int = s.call(&"points_earned")
		if before != ENTERING_POINTS[level - 1]:
			fail("before level %d's first arena: expected %d points, got %d" % [level, ENTERING_POINTS[level - 1], before])
		for id: String in LEVEL_ARENAS[level - 1]:
			Events.arena_started.emit(StringName(id))
			Events.arena_cleared.emit(StringName(id))
		Events.level_completed.emit(StringName("level_%d" % level), 60.0)
	Events.level_completed.emit(&"boss", 60.0)
	if s.call(&"points_earned") != AFTER_LEVEL_3:
		fail("level_completed(boss) pays nothing: expected %d points, got %d" % [AFTER_LEVEL_3, s.call(&"points_earned")])

	# Step 3: one feat and the Ledger's points per level.
	_pay_ledger_and_feats(s)
	var total: int = s.call(&"points_earned")
	if total != AFTER_FEATS_AND_LEDGER:
		fail("after the feats and the fun layer: expected %d points, got %d" % [AFTER_FEATS_AND_LEDGER, total])

	# Step 4: replay every event from steps 2 and 3; each source pays once per save.
	for level: int in range(1, 4):
		for id: String in LEVEL_ARENAS[level - 1]:
			Events.arena_started.emit(StringName(id))
			Events.arena_cleared.emit(StringName(id))
		Events.level_completed.emit(StringName("level_%d" % level), 60.0)
	_pay_ledger_and_feats(s)
	total = s.call(&"points_earned")
	if total != AFTER_FEATS_AND_LEDGER:
		fail("after replaying every event: expected %d points, got %d" % [AFTER_FEATS_AND_LEDGER, total])
	_drop(s)
