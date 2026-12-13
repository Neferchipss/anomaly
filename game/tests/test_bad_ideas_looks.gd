extends RefCounted

const BadIdeasScript := preload("res://systems/bad_ideas/bad_ideas.gd")
const SAVE := "user://test_bad_ideas.json"
const PROGRESS := "user://test_bad_ideas_progress.cfg"
const L1 := &"level_1"
const L2 := &"level_2"
const MENU_SCENE := "res://ui/menu/main_menu.tscn"
const LEVEL_1_SCENE := "res://levels/level1/level_1.tscn"
const LEVEL_2_SCENE := "res://levels/level2/level_2.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## A fresh BadIdeas in the tree with its own save and its own Progress (level_1 done, level_2 not).
func _make() -> Node:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PROGRESS))
	var progress := Progress.new(PROGRESS)
	Events.level_completed.emit(L1, 12.0)
	var bi: Node = BadIdeasScript.new()
	bi.set("save_path", SAVE)
	bi.set("progress", progress)
	_tree().root.add_child(bi)
	await _tree().process_frame
	return bi


func _free(bi: Node) -> void:
	_tree().root.remove_child(bi)
	bi.free()


func _unlock_all(bi: Node) -> void:
	bi.call("on_contraband", L1, &"c1")
	bi.call("on_contraband", L1, &"c2")
	bi.call("on_contraband", L2, &"c3")


func _kill() -> void:
	var enemy := Node3D.new()
	_tree().root.add_child(enemy)
	Events.enemy_killed.emit(enemy, false)
	_tree().root.remove_child(enemy)
	enemy.free()


func test_locked_until_contraband_in_order() -> void:
	var bi: Node = await _make()
	for id: StringName in [&"ink_only", &"red_ink", &"pinata_dead"]:
		if bi.call("unlocked", id):
			fail("%s unlocked with no Contraband" % id)
	if bi.call("set_active", &"ink_only", true):
		fail("a locked Bad Idea could be switched on")
	bi.call("on_contraband", L1, &"c1")
	if not bi.call("unlocked", &"red_ink") or bi.call("unlocked", &"pinata_dead"):
		fail("first Contraband should unlock only ink_only and red_ink")
	bi.call("on_contraband", L1, &"c1")
	if bi.call("unlocked", &"pinata_dead"):
		fail("the same Contraband counted twice")
	bi.call("on_contraband", L1, &"c2")
	bi.call("on_contraband", L2, &"c3")
	if not bi.call("unlocked", &"dead_weight") or bi.call("unlocked", &"paper_skin"):
		fail("three Contraband should unlock everything but paper_skin")
	bi.call("on_contraband", L2, &"c4")
	if (bi.call("contraband_found") as Array).size() != 4:
		fail("later Contraband must be stored, not lost")
	_free(bi)


func test_contraband_reported_through_the_bus() -> void:
	var bi: Node = await _make()
	Events.ledger_item_found.emit(L1, &"salvage", &"crate")
	if bi.call("unlocked", &"ink_only"):
		fail("Salvage must not unlock a Bad Idea")
	Events.ledger_item_found.emit(L1, &"contraband", &"cig")
	if not bi.call("unlocked", &"ink_only"):
		fail("Contraband on the bus should unlock ink_only")
	_free(bi)


func test_can_use_only_on_finished_levels() -> void:
	var bi: Node = await _make()
	if not bi.call("can_use", L1):
		fail("a completed level should allow Bad Ideas")
	if bi.call("can_use", L2):
		fail("an unfinished level must not allow Bad Ideas")
	if bi.call("can_use", &""):
		fail("no level must not allow Bad Ideas")
	_free(bi)


func test_effects_toggle_their_nodes_and_follow_the_level() -> void:
	var bi: Node = await _make()
	_unlock_all(bi)
	bi.call("set_level", L1)
	for id: StringName in [&"ink_only", &"red_ink", &"pinata_dead"]:
		if bi.call("effect_running", id):
			fail("%s running before it was switched on" % id)
		bi.call("set_active", id, true)
		if not bi.call("effect_running", id) or not bi.has_node(NodePath(String(id))):
			fail("%s node missing when on in a finished level" % id)
		bi.call("set_active", id, false)
		if bi.call("effect_running", id):
			fail("%s still running after it was switched off" % id)
	var ink: Node = null
	bi.call("set_active", &"ink_only", true)
	ink = bi.call("effect", &"ink_only")
	if not (ink is CanvasLayer) or (ink as CanvasLayer).layer >= 0:
		fail("Ink Only must be a CanvasLayer under the HUD layers")
	bi.call("set_level", L2)
	if bi.call("effect_running", &"ink_only"):
		fail("Ink Only must stop on a level you have not finished")
	if not (bi.call("active") as Array).has(&"ink_only"):
		fail("the choice should stay selected while the level is unusable")
	bi.call("set_level", L1)
	if not bi.call("effect_running", &"ink_only"):
		fail("Ink Only should come back on a finished level")
	_free(bi)


func test_red_ink_respects_the_gore_toggle() -> void:
	var bi: Node = await _make()
	_unlock_all(bi)
	bi.call("set_level", L1)
	bi.call("set_active", &"red_ink", true)
	var red: Node = bi.call("effect", &"red_ink")
	var orig: bool = Tune.data.gore_enabled
	Tune.data.gore_enabled = true
	_kill()
	if int(red.get("burst_count")) != 1:
		fail("a kill with gore on should splash red ink (bursts %s)" % red.get("burst_count"))
	Tune.data.gore_enabled = false
	_kill()
	if int(red.get("burst_count")) != 1:
		fail("with gore off red ink must do nothing (bursts %s)" % red.get("burst_count"))
	Tune.data.gore_enabled = orig
	_free(bi)


func test_pinata_bursts_and_adds_no_pickups() -> void:
	var bi: Node = await _make()
	_unlock_all(bi)
	bi.call("set_level", L1)
	bi.call("set_active", &"pinata_dead", true)
	var pinata: Node = bi.call("effect", &"pinata_dead")
	var before: int = _tree().get_nodes_in_group("pickup").size()
	_kill()
	if int(pinata.get("burst_count")) != 1:
		fail("Pinata Dead should burst on a kill")
	if _tree().get_nodes_in_group("pickup").size() != before:
		fail("Pinata Dead must not add pickups")
	bi.call("set_active", &"pinata_dead", false)
	_kill()
	_free(bi)


## #1551: switched on from the menu, the effect starts when the level loads and stops on the menu or an
## unfinished level. Real menu and level scenes, changed the way the game changes them; only level_1 is done.
func test_effects_follow_scene_changes() -> void:
	var bi: Node = await _make()
	_unlock_all(bi)
	var tree: SceneTree = _tree()
	await _go_to(MENU_SCENE)
	bi.call("set_active", &"ink_only", true)
	if bi.call("effect_running", &"ink_only"):
		fail("Ink Only running on the menu")
	for step: Array in [[LEVEL_1_SCENE, true], [MENU_SCENE, false], [LEVEL_1_SCENE, true], [LEVEL_2_SCENE, false]]:
		await _go_to(step[0])
		if bi.call("effect_running", &"ink_only") != step[1]:
			fail("after changing to %s: ink_only running should be %s" % [step[0], step[1]])
	var last: Node = tree.current_scene
	tree.current_scene = null
	tree.root.remove_child(last)
	last.free()
	_free(bi)


func _go_to(path: String) -> void:
	_tree().change_scene_to_file(path)
	await _tree().scene_changed
	for i: int in 4:  # let the scene's deferred starts run before it can be changed again
		await _tree().physics_frame


func test_state_survives_save_and_load() -> void:
	var bi: Node = await _make()
	_unlock_all(bi)
	bi.call("set_active", &"red_ink", true)
	bi.call("set_active", &"pinata_dead", true)
	bi.call("set_active", &"pinata_dead", false)
	_free(bi)
	var again: Node = BadIdeasScript.new()
	again.set("save_path", SAVE)
	again.set("progress", Progress.new(PROGRESS))
	_tree().root.add_child(again)
	await _tree().process_frame
	if not again.call("unlocked", &"pinata_dead") or (again.call("contraband_found") as Array).size() != 3:
		fail("unlocks lost on reload")
	var active: Array = again.call("active")
	if active.size() != 1 or active[0] != &"red_ink":
		fail("active set lost on reload: %s" % str(active))
	_free(again)
