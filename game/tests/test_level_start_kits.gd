extends RefCounted
## #1074: a replay of Level 1 or 2 brings every tool the save has earned; a first run is unchanged.

const L1 := "res://levels/level1/level_1.tscn"
const L2 := "res://levels/level2/level_2.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_earned_tools_follow_the_story() -> void:
	_set_progress([])
	if not ToolUnlocks.earned_tools(Progress.shared()).is_empty():
		fail("empty save earned tools")
	_set_progress([&"level_1"])
	if ToolUnlocks.earned_tools(Progress.shared()) != [ToolUnlocks.GRAPPLE]:
		fail("level 1 done should earn only the grapple")
	_set_progress([&"level_1", &"level_2"])
	if ToolUnlocks.earned_tools(Progress.shared()) != ToolUnlocks.ALL:
		fail("level 2 done should earn all three")
	if not ToolUnlocks.earned_tools(null).is_empty():
		fail("no progress earned tools")
	_set_progress([])


func test_first_runs_start_as_before() -> void:
	await _expect_kit(L1, [], [])
	await _expect_kit(L2, [], [&"grapple"])


func test_level_1_replays_bring_earned_tools() -> void:
	await _expect_kit(L1, [&"level_1"], [&"grapple"])
	await _expect_kit(L1, [&"level_1", &"level_2"], [&"grapple", &"volley", &"satchel"])


func test_level_2_replays_bring_earned_tools() -> void:
	await _expect_kit(L2, [&"level_1"], [&"grapple"])
	await _expect_kit(L2, [&"level_1", &"level_2"], [&"grapple", &"volley", &"satchel"])


func _expect_kit(path: String, done: Array[StringName], want: Array[StringName]) -> void:
	_set_progress(done)
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	for i: int in range(4):
		await tree.physics_frame
	var unlocks: ToolUnlocks = scene.get_node_or_null(^"Player/ToolUnlocks") as ToolUnlocks
	if unlocks == null:
		fail("%s has no Player/ToolUnlocks" % path)
	else:
		for id: StringName in ToolUnlocks.ALL:
			if unlocks.is_unlocked(id) != want.has(id):
				fail("%s with %s done: %s unlocked=%s, expected %s" % [path.get_file(), done, id, unlocks.is_unlocked(id), want.has(id)])
		_expect_hud(scene, path, done, want)
	tree.root.remove_child(scene)
	scene.free()
	_set_progress([])


## The satchel count shows only with the satchel, and the volley slot is dimmed without the gun.
func _expect_hud(scene: Node, path: String, done: Array[StringName], want: Array[StringName]) -> void:
	var counter: Control = scene.find_child("SatchelCounter", true, false) as Control
	var ammo: Node = scene.find_child("AmmoPanel", true, false)
	if counter == null or ammo == null:
		fail("%s has no SatchelCounter or AmmoPanel" % path.get_file())
		return
	if counter.visible != want.has(&"satchel"):
		fail("%s with %s done: satchel count visible=%s" % [path.get_file(), done, counter.visible])
	if bool(ammo.call(&"slot_dimmed", &"volley")) == want.has(&"volley"):
		fail("%s with %s done: volley slot dimmed wrongly" % [path.get_file(), done])


func _set_progress(done: Array[StringName]) -> void:
	Progress.shared().reset()
	for id: StringName in done:
		Events.level_completed.emit(id, 10.0)
