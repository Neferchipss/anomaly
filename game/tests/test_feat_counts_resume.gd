extends RefCounted
## #2352: CONTINUE / LOAD GAME keeps the parry and weakpoint-kill counts of the bonus objectives.

const FeatScript := preload("res://player/feats/feat_tracker.gd")
const SkillsScript := preload("res://autoload/skills.gd")
const FEATS_PATH := "user://feat_resume_test.cfg"
const SKILLS_PATH := "user://feat_resume_test_skills.cfg"
const LEVEL_1 := "res://levels/level1/level_1.tscn"
const LEVEL_2 := "res://levels/level2/level_2.tscn"
const L1_TEXT := "Make at least half your kills weakpoint kills"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _clean() -> void:
	SaveSlots.set(&"_pending", {})
	DirAccess.remove_absolute(FEATS_PATH)
	DirAccess.remove_absolute(SKILLS_PATH)


## A tracker as a level's player has it: started during a resume of `resumed` (empty = started fresh).
func _tracker(level: StringName, skills: Node, resumed: String = "") -> Node:
	SaveSlots.set(&"_pending", {} if resumed == "" else {"level": resumed})
	var tracker: Node = FeatScript.new()
	tracker.set(&"level_id", level)
	tracker.set(&"save_path", FEATS_PATH)
	tracker.set(&"skills", skills)
	_tree().root.add_child(tracker)
	SaveSlots.set(&"_pending", {})
	return tracker


func _skills() -> Node:
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", SKILLS_PATH)
	_tree().root.add_child(skills)
	return skills


func _drop(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _expect(tracker: Node, level: StringName, text: String, what: String) -> void:
	var got: String = tracker.call(&"status", level)["text"]
	if got != text:
		fail("%s: expected '%s', got '%s'" % [what, text, got])


func _parry(n: int) -> void:
	for i: int in n:
		Events.parry_succeeded.emit(null)


func _kill(by_weakpoint: bool) -> void:
	var dummy := Node.new()
	Events.enemy_killed.emit(dummy, by_weakpoint)
	dummy.free()


func test_parries_carry_on_after_a_resume() -> void:
	_clean()
	var skills: Node = _skills()
	var tracker: Node = _tracker(&"level_2", skills)
	_parry(2)
	_drop(tracker)
	tracker = _tracker(&"level_2", skills, LEVEL_2)
	_expect(tracker, &"level_2", "Parry 3 attacks (2 of 3)", "L2 resume")
	_parry(1)
	if not tracker.call(&"status", &"level_2")["done"]:
		fail("L2: one more parry after the resume should pay")
	if skills.call(&"award", &"feat:level_2", 1):
		fail("L2: the feat was not awarded")
	_drop(tracker)
	_drop(skills)
	_clean()


func test_weakpoint_kill_counts_carry_on_after_a_resume() -> void:
	_clean()
	var skills: Node = _skills()
	var tracker: Node = _tracker(&"level_1", skills)
	_kill(true)
	_kill(true)
	_kill(false)
	_drop(tracker)
	tracker = _tracker(&"level_1", skills, LEVEL_1)
	_expect(tracker, &"level_1", L1_TEXT + " (2 of 3)", "L1 resume")
	_drop(tracker)
	_drop(skills)
	_clean()


func test_a_fresh_start_counts_from_zero_and_forgets_the_old_run() -> void:
	_clean()
	var skills: Node = _skills()
	var tracker: Node = _tracker(&"level_2", skills)
	_parry(2)
	_drop(tracker)
	tracker = _tracker(&"level_2", skills)
	_expect(tracker, &"level_2", "Parry 3 attacks (0 of 3)", "fresh start")
	_drop(tracker)
	# CONTINUE of the fresh run, saved before any parry, must not bring back the old run's two.
	tracker = _tracker(&"level_2", skills, LEVEL_2)
	_expect(tracker, &"level_2", "Parry 3 attacks (0 of 3)", "resume after a fresh start")
	_drop(tracker)
	_drop(skills)
	_clean()


func test_a_resume_of_another_level_starts_at_zero() -> void:
	_clean()
	var skills: Node = _skills()
	var tracker: Node = _tracker(&"level_1", skills)
	_kill(true)
	_drop(tracker)
	tracker = _tracker(&"level_2", skills, LEVEL_2)
	_expect(tracker, &"level_1", L1_TEXT + " (0 of 0)", "another level")
	_drop(tracker)
	_drop(skills)
	_clean()


## The resume is read in the tracker's `_ready`: a real scene change must still have it pending then.
func test_the_resume_is_still_pending_when_a_new_scene_is_ready() -> void:
	var probe := GDScript.new()
	probe.source_code = """extends Node
var seen: Dictionary = {}
func _ready() -> void:
	seen = (get_node(^"/root/SaveSlots").get(&"_pending") as Dictionary).duplicate()
"""
	probe.reload()
	var source := Node.new()
	source.set_script(probe)
	var packed := PackedScene.new()
	packed.pack(source)
	source.free()
	var tree: SceneTree = _tree()
	var before: Node = tree.current_scene
	tree.current_scene = null
	SaveSlots.set(&"_pending", {"level": LEVEL_2})
	tree.change_scene_to_packed(packed)
	await tree.scene_changed
	var scene: Node = tree.current_scene
	if (scene.get(&"seen") as Dictionary).get("level", "") != LEVEL_2:
		fail("SaveSlots._pending was gone before the new scene's _ready")
	_drop(scene)
	tree.current_scene = before
	SaveSlots.set(&"_pending", {})
