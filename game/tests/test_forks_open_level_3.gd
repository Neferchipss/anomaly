extends RefCounted
## Skill forks open from the start of Level 3 (#1903). Arena ids kept their old `lN_` prefixes through
## the 3-level regroup (Level 2 holds `l3_a1_slanted_bazaar`), so starting an arena says nothing about
## the level reached.

const SkillsScript := preload("res://autoload/skills.gd")
const TEST_PATH := "user://skills_forks_level_3_test.cfg"
const LEVEL_2_ARENA := &"l3_a1_slanted_bazaar"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level_2_arena_keeps_forks_shut_and_finishing_level_2_opens_them() -> void:
	DirAccess.remove_absolute(TEST_PATH)
	var root: Window = (Engine.get_main_loop() as SceneTree).root
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", TEST_PATH)
	root.add_child(skills)
	# Drive this node by hand so the shared bus (and the real autoload) stays quiet.
	for pair: Array in [[Events.arena_started, &"_on_arena_started"], [Events.arena_cleared, &"_on_arena_cleared"],
			[Events.level_completed, &"_on_level_completed"]]:
		(pair[0] as Signal).disconnect(Callable(skills, pair[1]))
	skills.call(&"_on_arena_started", LEVEL_2_ARENA)
	if skills.call(&"forks_open"):
		fail("starting a Level 2 arena must not open the forks")
	skills.call(&"_on_arena_cleared", LEVEL_2_ARENA)
	if skills.call(&"forks_open"):
		fail("clearing a Level 2 arena must not open the forks")
	skills.call(&"_on_level_completed", &"level_2", 60.0)
	if not skills.call(&"forks_open"):
		fail("finishing Level 2 opens the forks")
	root.remove_child(skills)
	skills.free()
	DirAccess.remove_absolute(TEST_PATH)
