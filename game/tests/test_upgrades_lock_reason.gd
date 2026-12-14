extends RefCounted
## The Upgrades screen (#2373): moving to another skill says why THAT skill is locked, read from the
## player's picks and not from the demo that was still playing for the previous one.
## Uses the `Skills` autoload, because that is what a demo swaps the picks of.

const SCREEN_PATH := "res://ui/skills/upgrades_screen.tscn"
const TEST_PATH := "user://upgrades_lock_reason_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_the_reason_follows_the_focused_skill() -> void:
	var kept: Dictionary = {}
	for field: StringName in [&"save_path", &"_owned", &"_paid", &"_open"]:
		kept[field] = Skills.get(field)
	Skills.set(&"save_path", TEST_PATH)
	Skills.set(&"_owned", {})
	Skills.set(&"_paid", {&"test": 2})
	Skills.set(&"_open", true)

	var screen: Node = (load(SCREEN_PATH) as PackedScene).instantiate()
	_tree().root.add_child(screen)
	screen.call(&"open")
	(screen.call(&"card", &"quick_hands") as Button).grab_focus()
	(screen.call(&"card", &"chain_feed") as Button).grab_focus()
	var line: String = (screen.get(&"_demo_state") as Label).text
	if not line.begins_with("Needs Quick Hands or Scavenger"):
		fail("2 points, nothing owned, Chain Feed focused: the state line reads '%s'" % line)

	screen.call(&"close")
	screen.get_parent().remove_child(screen)
	screen.free()
	for field: StringName in kept:
		Skills.set(field, kept[field])
	DirAccess.remove_absolute(TEST_PATH)
