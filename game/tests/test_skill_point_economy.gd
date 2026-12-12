extends RefCounted
## Headless test for the D-005 skill-point economy (DESIGN.md → Progression): one full run through
## `SkillTree.ARENA_POINTS`, `LEVEL_POINTS` and the fun-layer / feat awards, checked against the
## numbers the design promises. Uses its own `Skills` node on a temp save; the real autoload is muted
## while it runs so nothing leaks into a player's save (#816).

const SkillsScript := preload("res://autoload/skills.gd")
const SkillTreeScript := preload("res://core/skill_tree.gd")
const TEST_PATH := "user://skill_point_economy_test.cfg"

## Guaranteed points on entering each level (L1..L5) and at the boss, per DESIGN.md.
const ENTERING_POINTS: Array[int] = [0, 3, 6, 9, 12]
const AFTER_FURNACE_FOUNDRY := 13
const AFTER_FEATS_AND_LEDGER := 23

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


## Arena ids of the form `l<level>_a<n>...` in the points table, grouped by level, each list sorted.
func _arenas_by_level() -> Dictionary:
	var out: Dictionary = {}
	for level: int in range(1, 6):
		out[level] = []
	for id: StringName in SkillTreeScript.ARENA_POINTS:
		var level: int = SkillTreeScript.level_of_arena(id)
		if level > 0:
			out[level].append(String(id))
	for level: int in out:
		out[level].sort()
	return out


func test_arena_points_table_has_nine_arenas_two_per_level_then_one_in_level_5() -> void:
	var by_level: Dictionary = _arenas_by_level()
	var total: int = 0
	for level: int in by_level:
		var arenas: Array = by_level[level]
		var want: int = 1 if level == 5 else 2
		if arenas.size() != want:
			fail("level %d: expected %d arena ids in ARENA_POINTS, got %d" % [level, want, arenas.size()])
		for id: String in arenas:
			var points: int = SkillTreeScript.ARENA_POINTS[StringName(id)]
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
	var by_level: Dictionary = _arenas_by_level()

	# Steps 2: each level, then its arenas (sorted), then finishing L1-L4.
	for level: int in range(1, 6):
		var before: int = s.call(&"points_earned")
		if before != ENTERING_POINTS[level - 1]:
			fail("before level %d's first arena: expected %d points, got %d" % [level, ENTERING_POINTS[level - 1], before])
		for id: String in by_level[level]:
			Events.arena_started.emit(StringName(id))
			Events.arena_cleared.emit(StringName(id))
		if level == 5:
			var after_boss_arena: int = s.call(&"points_earned")
			if after_boss_arena != AFTER_FURNACE_FOUNDRY:
				fail("after l5_a1_furnace_foundry is cleared: expected %d points, got %d" % [AFTER_FURNACE_FOUNDRY, after_boss_arena])
		else:
			Events.level_completed.emit(StringName("level_%d" % level), 60.0)
	Events.level_completed.emit(&"level_5", 60.0)
	if s.call(&"points_earned") != AFTER_FURNACE_FOUNDRY:
		fail("level_completed(level_5) pays nothing: expected %d points, got %d" % [AFTER_FURNACE_FOUNDRY, s.call(&"points_earned")])

	# Step 3: one feat and one Ledger first Mark per level.
	for level: int in range(1, 6):
		s.call(&"award", StringName("feat:level_%d" % level), 1)
		Events.ledger_first_mark.emit(StringName("level_%d" % level), &"salvage")
	var total: int = s.call(&"points_earned")
	if total != AFTER_FEATS_AND_LEDGER:
		fail("after the feats and the fun layer: expected %d points, got %d" % [AFTER_FEATS_AND_LEDGER, total])

	# Step 4: replay every event from steps 2 and 3; each source pays once per save.
	for level: int in range(1, 6):
		for id: String in by_level[level]:
			Events.arena_started.emit(StringName(id))
			Events.arena_cleared.emit(StringName(id))
		Events.level_completed.emit(StringName("level_%d" % level), 60.0)
		s.call(&"award", StringName("feat:level_%d" % level), 1)
		Events.ledger_first_mark.emit(StringName("level_%d" % level), &"salvage")
	total = s.call(&"points_earned")
	if total != AFTER_FEATS_AND_LEDGER:
		fail("after replaying every event: expected %d points, got %d" % [AFTER_FEATS_AND_LEDGER, total])
	_drop(s)
