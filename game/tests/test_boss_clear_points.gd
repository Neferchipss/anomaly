extends RefCounted
## The four skill points once meant for a harder difficulty (DESIGN.md, Decided 2026-12-11) are paid
## on the first clear of the final boss: `Skills.award(&"boss_clear", 4)` on `Events.boss_defeated`.
## Each test builds its own `Skills` node on a temp save; the real autoload is unhooked meanwhile.

const SkillsScript := preload("res://autoload/skills.gd")
const SkillTreeScript := preload("res://core/skill_tree.gd")
const SKILLS_PATH := "user://boss_clear_points_skills.cfg"
const PROGRESS := "user://boss_clear_points_progress.cfg"
const L1 := &"level_1"

var _failed: Array[String] = []
var _unhooked: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


## The real `Skills` autoload listens to the same `Events`; unhook it so only the test node pays.
func _begin() -> void:
	# Run alone, this file starts before the tree is live: wait, or no `_ready` connects anything.
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if not tree.root.is_inside_tree():
		await tree.process_frame
	DirAccess.remove_absolute(SKILLS_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
	var real: Node = _root().get_node_or_null(^"Skills")
	for sig: Signal in [Events.boss_defeated, Events.arena_cleared, Events.level_completed,
			Events.restart_requested, Events.ledger_first_mark, Events.arena_started]:
		for c: Dictionary in sig.get_connections():
			var handler: Callable = c["callable"]
			if real != null and handler.get_object() == real:
				sig.disconnect(handler)
				_unhooked.append([sig, handler])


func _end(nodes: Array) -> void:
	_drop(nodes)
	for pair: Array in _unhooked:
		var sig: Signal = pair[0]
		sig.connect(pair[1])
	_unhooked.clear()
	DirAccess.remove_absolute(SKILLS_PATH)


func _drop(nodes: Array) -> void:
	for node: Node in nodes:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		node.free()


func _make_skills() -> Node:
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", SKILLS_PATH)
	_root().add_child(skills)
	return skills


func _earned(skills: Node) -> int:
	return int(skills.call(&"points_earned"))


func test_first_boss_clear_pays_four() -> void:
	await _begin()
	var skills: Node = _make_skills()
	var paid: Array = []
	var on_paid := func(source: StringName, amount: int) -> void: paid.append([source, amount])
	Events.skill_point_awarded.connect(on_paid)

	Events.boss_defeated.emit()
	if _earned(skills) != 4:
		fail("first boss clear should pay 4 points, got %d" % _earned(skills))
	if paid != [[&"boss_clear", 4]]:
		fail("skill_point_awarded should name boss_clear with 4, got %s" % [paid])

	Events.skill_point_awarded.disconnect(on_paid)
	_end([skills])


func test_second_boss_clear_pays_nothing() -> void:
	await _begin()
	var skills: Node = _make_skills()
	Events.boss_defeated.emit()
	Events.boss_defeated.emit()
	if _earned(skills) != 4:
		fail("a second boss clear must pay nothing, total should stay 4, got %d" % _earned(skills))
	_end([skills])


func test_borrowed_time_boss_clear_pays_nothing() -> void:
	await _begin()
	# The real BadIdeas autoload: Spare Parts on a finished level is Borrowed Time.
	var bi: Node = _root().get_node(^"BadIdeas")
	bi.set("autosave", false)
	bi.call("reset")
	bi.set("progress", Progress.new(PROGRESS))
	Events.level_completed.emit(L1, 12.0)
	bi.call("set_level", L1)
	for i: int in 5:
		bi.call("on_contraband", L1, StringName("c%d" % i))
	bi.call("set_active", &"spare_parts", true)

	var skills: Node = _make_skills()
	if not bool(bi.call("borrowed_time")):
		fail("setup: Spare Parts on a finished level should be Borrowed Time")
	Events.boss_defeated.emit()
	if _earned(skills) != 0:
		fail("a Borrowed Time boss clear must pay 0, got %d" % _earned(skills))

	# Once Borrowed Time is off, the first clear still pays (nothing was marked as paid).
	bi.call("set_active", &"spare_parts", false)
	Events.boss_defeated.emit()
	if _earned(skills) != 4:
		fail("the boss clear should pay 4 after Borrowed Time is off, got %d" % _earned(skills))

	bi.call("reset")
	bi.set("progress", null)
	bi.set("level_id", &"")
	bi.set("autosave", true)
	bi.call("set_level", &"")
	_end([skills])


func test_boss_clear_survives_save_and_load() -> void:
	await _begin()
	var skills: Node = _make_skills()
	Events.boss_defeated.emit()
	_drop([skills])

	skills = _make_skills()
	if _earned(skills) != 4:
		fail("after a reload the boss clear should still be paid, got %d" % _earned(skills))
	if skills.call(&"award", &"boss_clear", 4):
		fail("boss_clear paid again after a reload")
	var text := FileAccess.get_file_as_string(SKILLS_PATH)
	if not text.contains("boss_clear"):
		fail("the save file should record the boss_clear source")
	_end([skills])


func test_design_point_sources_sum_to_27() -> void:
	# DESIGN.md Points: arenas 9 + levels 4 (L1 1, L2 1, L3 2) + feats 5 + fun layer 5 + boss clear 4 = 27.
	var arenas: int = 0
	for arena: StringName in [&"l1_a1_dry_cistern", &"l1_a2_windmill_basin", &"l2_a1_crusher_pit",
			&"l2_a2_hanging_derrick", &"l3_a1_slanted_bazaar", &"l3_a2_overpass_plaza",
			&"l4_a1_checkpoint_rampart", &"l4_a2_killing_yard", &"l5_a1_furnace_foundry"]:
		arenas += SkillTreeScript.arena_points(arena)
	if arenas != 9:
		fail("9 arenas should pay 9 points, got %d" % arenas)
	var levels: int = 0
	for level: StringName in [&"level_1", &"level_2", &"level_3"]:
		levels += SkillTreeScript.level_points(level)
	if levels != 4:
		fail("levels should pay 4 points (1 + 1 + 2), got %d" % levels)
	var boss: int = 4
	var feats: int = 5
	var fun_layer: int = 5
	var total: int = arenas + levels + feats + fun_layer + boss
	if total != 27:
		fail("all point sources should total 27, got %d" % total)
