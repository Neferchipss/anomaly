extends RefCounted
## #1848: the Brute feat needs the drum and the tank broken on one Brute in one life.
## Uses its own `Skills` node and feat save in `user://`, so the real saves stay untouched.

const SkillsScript := preload("res://autoload/skills.gd")
const FeatScript := preload("res://player/feats/feat_tracker.gd")
const SKILLS_PATH := "user://brute_feat_test_skills.cfg"
const FEATS_PATH := "user://brute_feat_test_feats.cfg"

const BRUTE_SRC := """extends Node3D
signal drum_broken()
signal tank_detonated(damage: float)
"""

var _failed: Array[String] = []
var _nodes: Array[Node] = []
var _skills: Node = null
var _tracker: Node = null


func fail(msg: String) -> void:
	_failed.append(msg)


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _setup() -> void:
	DirAccess.remove_absolute(SKILLS_PATH)
	DirAccess.remove_absolute(FEATS_PATH)
	_skills = SkillsScript.new()
	_skills.set(&"save_path", SKILLS_PATH)
	_root().add_child(_skills)
	_tracker = FeatScript.new()
	_tracker.set(&"level_id", &"level_3")
	_tracker.set(&"save_path", FEATS_PATH)
	_tracker.set(&"skills", _skills)
	_root().add_child(_tracker)
	_nodes = [_tracker, _skills]


func _teardown() -> void:
	for node: Variant in _nodes:
		if is_instance_valid(node):
			(node as Node).free()
	_nodes.clear()
	DirAccess.remove_absolute(SKILLS_PATH)
	DirAccess.remove_absolute(FEATS_PATH)


func _brute() -> Node3D:
	var script := GDScript.new()
	script.source_code = BRUTE_SRC
	script.reload()
	var node := Node3D.new()
	node.set_script(script)
	node.add_to_group(&"brute")
	_root().add_child(node)
	# The tracker hooks new nodes a frame later; tests do not wait, so hook it here.
	_tracker.call(&"_watch", node)
	_nodes.append(node)
	return node


func _points() -> int:
	return int(_skills.call(&"points_earned"))


## The Brute part of the Level 3 line; the Herald feat follows after "; " (#1870).
func _status_text() -> String:
	return String(_tracker.call(&"status", &"level_3")["text"]).get_slice("; ", 0)


func test_drum_then_death_then_tank_on_a_new_brute_pays_nothing() -> void:
	_setup()
	var first: Node3D = _brute()
	first.emit_signal(&"drum_broken")
	Events.player_died.emit()
	if not _status_text().ends_with("(0 of 2)"):
		fail("after a death the status should be 0 of 2, got: " + _status_text())
	first.free()
	_brute().emit_signal(&"tank_detonated", 100.0)
	if _points() != 0:
		fail("drum, death, tank on the retry's Brute must not pay")
	_teardown()


func test_death_clears_parts_on_a_brute_that_survives_it() -> void:
	_setup()
	var brute: Node3D = _brute()
	brute.emit_signal(&"drum_broken")
	Events.player_died.emit()
	brute.emit_signal(&"tank_detonated", 100.0)
	if _points() != 0:
		fail("drum before a death and tank after it must not pay")
	_teardown()


func test_drum_and_tank_on_different_brutes_pays_nothing() -> void:
	_setup()
	var a: Node3D = _brute()
	var b: Node3D = _brute()
	a.emit_signal(&"drum_broken")
	b.emit_signal(&"tank_detonated", 100.0)
	if _points() != 0:
		fail("drum on Brute A plus tank on Brute B must not pay")
	if not _status_text().ends_with("(1 of 2)"):
		fail("one part per Brute should read 1 of 2, got: " + _status_text())
	a.free()
	b.free()
	if not _status_text().ends_with("(0 of 2)"):
		fail("parts on freed Brutes should not count, got: " + _status_text())
	_teardown()


func test_both_on_one_brute_pays_once() -> void:
	_setup()
	var brute: Node3D = _brute()
	brute.emit_signal(&"drum_broken")
	brute.emit_signal(&"tank_detonated", 100.0)
	if _points() != 1:
		fail("drum and tank on one Brute should pay 1 point, got %d" % _points())
	var second: Node3D = _brute()
	second.emit_signal(&"tank_detonated", 100.0)
	second.emit_signal(&"drum_broken")
	if _points() != 1:
		fail("the feat must pay only once, got %d points" % _points())
	if not _status_text().ends_with("(earned)"):
		fail("the Brute feat should read earned, got: " + _status_text() + "")
	_teardown()
