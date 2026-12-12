extends RefCounted
## The final boss fight locks the skill tree like an arena (#1112, D-005): `boss_started` closes it,
## a death restores the entry picks, `boss_defeated` opens it, and the boss pays no arena
## points, only the 4 of its first clear (#1289).

const SkillsScript := preload("res://autoload/skills.gd")
const TEST_PATH := "user://skills_boss_lock_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## The real `Skills` autoload listens to the same `Events`; mute it while the test node runs.
## Returns what was disconnected: run alone, the autoload may not have connected yet.
func _mute_real() -> Array:
	var muted: Array = []
	var real: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null(^"Skills")
	if real == null:
		return muted
	var pairs: Array = [
		[Events.arena_cleared, &"_on_arena_cleared"],
		[Events.restart_requested, &"_on_restart_requested"],
		[Events.boss_started, &"_on_boss_started"],
		[Events.boss_defeated, &"_on_boss_defeated"],
	]
	for pair: Array in pairs:
		var sig: Signal = pair[0]
		var handler := Callable(real, pair[1])
		if real.has_method(pair[1]) and sig.is_connected(handler):
			sig.disconnect(handler)
			muted.append([sig, handler])
	return muted


func test_the_boss_fight_locks_the_tree_and_a_death_restores_the_entry_picks() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	DirAccess.remove_absolute(TEST_PATH)
	var muted: Array = _mute_real()
	var s: Node = SkillsScript.new()
	s.set(&"save_path", TEST_PATH)
	tree.root.add_child(s)
	s.call(&"award", &"t", 5)
	s.call(&"buy", &"quick_hands")

	Events.arena_cleared.emit(&"l5_a1_furnace_foundry")
	if not s.call(&"is_open"):
		fail("the tree is open after the Furnace Foundry is cleared")
	var earned: int = s.call(&"points_earned")

	var seen: Array[bool] = []
	var record := func(open: bool) -> void: seen.append(open)
	Events.skills_open_changed.connect(record)
	Events.boss_started.emit([4, 3, 4] as Array[int])
	if s.call(&"is_open"):
		fail("boss_started must close the tree")
	if seen != [false]:
		fail("skills_open_changed(false) must fire once, got %s" % [seen])
	if s.call(&"buy", &"scavenger"):
		fail("an affordable node must not buy during the boss fight")

	s.set(&"_owned", {&"scavenger": true})  # a pick that sneaked in during the fight
	Events.restart_requested.emit()
	if not s.call(&"owns", &"quick_hands") or s.call(&"owns", &"scavenger"):
		fail("a death restores the picks owned at boss_started, got %s" % [s.call(&"owned_ids")])
	if s.call(&"is_open"):
		fail("the tree stays closed after a death in the boss fight")

	Events.boss_defeated.emit()
	if not s.call(&"is_open"):
		fail("boss_defeated must open the tree")
	if s.call(&"points_earned") != earned + SkillsScript.BOSS_CLEAR_POINTS:
		fail("the boss pays only its first-clear 4 points: %d before, %d after" % [earned, s.call(&"points_earned")])
	# The snapshot is gone: a later restart keeps what is bought after the fight.
	s.call(&"buy", &"scavenger")
	Events.restart_requested.emit()
	if not s.call(&"owns", &"scavenger"):
		fail("a restart after boss_defeated must not restore the old snapshot")

	Events.skills_open_changed.disconnect(record)
	tree.root.remove_child(s)
	s.free()
	DirAccess.remove_absolute(TEST_PATH)
	for pair: Array in muted:
		(pair[0] as Signal).connect(pair[1] as Callable)
