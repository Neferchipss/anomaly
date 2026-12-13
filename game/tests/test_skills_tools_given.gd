extends RefCounted
## #1113: with no player in the tree (title-screen Upgrades) tool-gated nodes follow the saved record of
## tools the story has given, not "everything is available".

const SkillsScript := preload("res://autoload/skills.gd")
const SAVE := "user://skills_tools_given_test.cfg"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _spawn() -> Node:
	var skills: Node = SkillsScript.new()
	skills.set(&"save_path", SAVE)
	_root().add_child(skills)
	return skills


func _fresh() -> Node:
	DirAccess.remove_absolute(SAVE)
	var skills: Node = _spawn()
	skills.call(&"award", &"test:points", 10)
	return skills


func _drop(skills: Node) -> void:
	_root().remove_child(skills)
	skills.free()
	DirAccess.remove_absolute(SAVE)


func _buyable(skills: Node, id: StringName) -> bool:
	return bool(skills.call(&"can_buy", id))


func test_fresh_save_locks_tool_nodes() -> void:
	var s: Node = _fresh()
	for id: StringName in [&"quick_winch", &"return_charge", &"slow_burn"]:
		if _buyable(s, id):
			fail("%s should be locked on a fresh save" % id)
	if not _buyable(s, &"quick_hands"):
		fail("quick_hands needs no tool and should be buyable")
	_drop(s)


func test_story_events_unlock_nodes() -> void:
	var s: Node = _fresh()
	s.call(&"_on_arena_started", &"l1_a1_dry_cistern")
	if _buyable(s, &"slow_burn"):
		fail("the first arena must not give Rage")
	s.call(&"_on_arena_started", &"l1_a2_windmill_basin")
	s.call(&"reopen")
	if not _buyable(s, &"slow_burn"):
		fail("slow_burn should be buyable after arena 2")
	s.call(&"_on_tool_unlocked", &"grapple")
	if not _buyable(s, &"quick_winch"):
		fail("quick_winch should be buyable after the grapple")
	s.call(&"buy", &"quick_winch")  # row 2 needs a row 1 node in its column
	if _buyable(s, &"return_charge"):
		fail("return_charge should stay locked before the satchel")
	s.call(&"_on_tool_unlocked", &"satchel")
	if not _buyable(s, &"return_charge"):
		fail("return_charge should be buyable after the satchel")
	_drop(s)


func test_record_survives_save_and_load() -> void:
	var s: Node = _fresh()
	s.call(&"_on_tool_unlocked", &"grapple")
	_root().remove_child(s)
	s.free()
	var again: Node = _spawn()
	if not bool(again.call(&"is_tool_available", &"grapple")):
		fail("grapple record was lost on reload")
	if bool(again.call(&"is_tool_available", &"satchel")):
		fail("satchel appeared from nowhere on reload")
	_drop(again)


func test_old_save_derives_from_level_reached() -> void:
	DirAccess.remove_absolute(SAVE)
	var cfg := ConfigFile.new()
	cfg.set_value("skills", "level_reached", 4)
	cfg.save(SAVE)
	var s: Node = _spawn()
	for tool: StringName in [&"grapple", &"volley", &"satchel", &"rage"]:
		if not bool(s.call(&"is_tool_available", tool)):
			fail("level_reached 4 save should allow %s" % tool)
	_drop(s)


func test_player_present_keeps_live_check() -> void:
	var s: Node = _fresh()
	s.call(&"_on_tool_unlocked", &"grapple")
	var player := Node.new()
	player.add_to_group(&"player")
	var unlocks := Node.new()
	unlocks.name = "ToolUnlocks"
	unlocks.set_script(preload("res://player/tool_unlocks.gd"))
	player.add_child(unlocks)
	unlocks.call(&"start_with", [] as Array[StringName])
	_root().add_child(player)
	if _buyable(s, &"quick_winch"):
		fail("with a player lacking the grapple, quick_winch must stay locked")
	_root().remove_child(player)
	player.free()
	_drop(s)
