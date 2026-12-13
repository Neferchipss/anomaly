extends RefCounted
## #652: a level's first Ledger Mark pays that level's fun-layer skill point, once per save; in Levels 1
## and 2 the second Mark pays one more (#1507).
## Drives a real `Ledger` and `Skills` pair on their own `user://` saves; the autoload `Skills`
## is unhooked meanwhile so only the test instance counts.

const SkillsScript := preload("res://autoload/skills.gd")
const LedgerScript := preload("res://autoload/ledger.gd")
const SKILLS_PATH := "user://ledger_point_skills.cfg"
const LEDGER_PATH := "user://ledger_point_ledger.json"

var _failed: Array[String] = []
var _unhooked: Array[Callable] = []
var _unhooked_marks: Array[Callable] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _begin() -> void:
	# Run alone, the first test starts before the tree's first frame, so the autoload `Skills` has not
	# connected yet and new nodes would not get `_ready` (kb/guides/headless-tests.md). Wait one frame.
	await (Engine.get_main_loop() as SceneTree).process_frame
	DirAccess.remove_absolute(SKILLS_PATH)
	DirAccess.remove_absolute(LEDGER_PATH)
	var real: Node = _root().get_node_or_null(^"Skills")
	for c: Dictionary in Events.ledger_first_mark.get_connections():
		var handler: Callable = c["callable"]
		if handler.get_object() == real:
			Events.ledger_first_mark.disconnect(handler)
			_unhooked.append(handler)
	for c: Dictionary in Events.ledger_mark_completed.get_connections():
		var handler: Callable = c["callable"]
		if handler.get_object() == real:
			Events.ledger_mark_completed.disconnect(handler)
			_unhooked_marks.append(handler)


func _end(nodes: Array) -> void:
	_drop(nodes)
	for handler: Callable in _unhooked:
		Events.ledger_first_mark.connect(handler)
	_unhooked.clear()
	for handler: Callable in _unhooked_marks:
		Events.ledger_mark_completed.connect(handler)
	_unhooked_marks.clear()
	DirAccess.remove_absolute(SKILLS_PATH)
	DirAccess.remove_absolute(LEDGER_PATH)


func _drop(nodes: Array) -> void:
	for node: Node in nodes:
		node.get_parent().remove_child(node)
		node.free()


func _make_skills() -> Node:
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", SKILLS_PATH)
	_root().add_child(skills)
	return skills


func _make_ledger() -> Node:
	var ledger: Node = LedgerScript.new()
	ledger.set(&"save_path", LEDGER_PATH)
	_root().add_child(ledger)
	return ledger


## 3 Remnants finish the Remnants Mark.
func _remnants_mark(ledger: Node, level: StringName) -> void:
	for i: int in 3:
		ledger.call(&"report_remnant", level, StringName("r%d" % i))


## 11 of Level 1's 19 Salvage finish its Salvage Mark (#1517).
func _salvage_mark(ledger: Node, level: StringName) -> void:
	for i: int in 11:
		ledger.call(&"report_salvage", level, StringName("p%d" % i))


func _earned(skills: Node) -> int:
	return int(skills.call(&"points_earned"))


func test_first_mark_pays_once_per_level() -> void:
	await _begin()
	var skills: Node = _make_skills()
	var ledger: Node = _make_ledger()
	var paid: Array = []
	var on_paid := func(source: StringName, amount: int) -> void: paid.append([source, amount])
	Events.skill_point_awarded.connect(on_paid)

	_remnants_mark(ledger, &"level_1")
	if _earned(skills) != 1:
		fail("level_1 first Mark: expected 1 point, got %d" % _earned(skills))
	_salvage_mark(ledger, &"level_1")
	if _earned(skills) != 2:
		fail("level_1 second Mark pays one more point, got %d" % _earned(skills))
	_remnants_mark(ledger, &"level_2")
	if _earned(skills) != 3:
		fail("level_2 first Mark: expected 3 points, got %d" % _earned(skills))
	if paid != [[&"fun:level_1", 1], [&"fun2:level_1", 1], [&"fun:level_2", 1]]:
		fail("skill_point_awarded should name fun:level_1, fun2:level_1, fun:level_2, got %s" % [paid])

	Events.skill_point_awarded.disconnect(on_paid)
	_end([ledger, skills])


func test_paid_point_survives_save_and_load() -> void:
	await _begin()
	var skills: Node = _make_skills()
	var ledger: Node = _make_ledger()
	_remnants_mark(ledger, &"level_1")
	_drop([ledger, skills])

	skills = _make_skills()
	if _earned(skills) != 1:
		fail("after a reload the point should still be earned, got %d" % _earned(skills))
	# A wiped Ledger announces the first Mark again: the skill save still refuses to pay twice.
	DirAccess.remove_absolute(LEDGER_PATH)
	ledger = _make_ledger()
	_remnants_mark(ledger, &"level_1")
	if _earned(skills) != 1:
		fail("replaying level_1 after a reload must not pay again, got %d" % _earned(skills))
	_end([ledger, skills])
