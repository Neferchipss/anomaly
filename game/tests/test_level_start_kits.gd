extends RefCounted
## #1074: Level 1 starts with the pistol and rifle only; replays bring every tool the save has earned.

const L1 := "res://levels/level1/level_1.tscn"
const L2 := "res://levels/level2/level_2.tscn"
const L3 := "res://levels/level3/level_3.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_earned_tools_follow_the_story() -> void:
	_set_progress([])
	if not ToolUnlocks.earned_tools(Progress.shared()).is_empty():
		fail("empty save earned tools")
	_set_progress([&"level_1"])
	if not ToolUnlocks.earned_tools(Progress.shared()).is_empty():
		fail("level 1 done earned tools")
	_set_progress([&"level_1", &"level_2"])
	if ToolUnlocks.earned_tools(Progress.shared()) != [ToolUnlocks.GRAPPLE]:
		fail("level 2 done should earn only the grapple")
	_set_progress([&"level_1", &"level_2", &"level_3"])
	if ToolUnlocks.earned_tools(Progress.shared()).size() != 3:
		fail("level 3 done should earn all three")
	_set_progress([])


func test_level_1_fresh_save_has_pistol_and_rifle_only() -> void:
	await _expect_kit(L1, [], [])
	await _expect_kit(L1, [&"level_1"], [])


func test_level_1_replays_bring_earned_tools() -> void:
	await _expect_kit(L1, [&"level_1", &"level_2"], [&"grapple"])
	await _expect_kit(L1, [&"level_1", &"level_2", &"level_3"], [&"grapple", &"volley", &"satchel"])


func test_level_2_first_run_empty_and_pickup_unlocks_grapple() -> void:
	await _expect_kit(L2, [&"level_1"], [])
	_set_progress([&"level_1"])
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, L2)
	var unlocks: ToolUnlocks = scene.get_node(^"Player/ToolUnlocks") as ToolUnlocks
	var pickup: ToolPickup = scene.find_child("GrapplePickup", true, false) as ToolPickup
	if pickup == null:
		fail("no GrapplePickup in level 2")
	else:
		(scene.get_node(^"Player") as Node3D).global_position = pickup.global_position + Vector3(0, 0.7, 0)
		for i: int in range(10):
			await tree.physics_frame
		if not unlocks.is_unlocked(&"grapple"):
			fail("perch pickup did not unlock the grapple")
	_free(tree, scene)
	_set_progress([])


func test_level_2_replays_bring_earned_tools() -> void:
	await _expect_kit(L2, [&"level_1", &"level_2"], [&"grapple"])
	await _expect_kit(L2, [&"level_1", &"level_2", &"level_3"], [&"grapple", &"volley", &"satchel"])


func test_level_3_first_run_and_replay() -> void:
	await _expect_kit(L3, [&"level_1", &"level_2"], [&"grapple"])
	await _expect_kit(L3, [&"level_1", &"level_2", &"level_3"], [&"grapple", &"volley", &"satchel"])


## The breach's entry kit must not take back the volley gun picked up in the shanty.
func test_level_3_breach_entry_keeps_earned_tools() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for case: Array in [[false, [&"grapple", &"volley"]], [true, [&"grapple", &"volley", &"satchel"]]]:
		var done: Array[StringName] = [&"level_1", &"level_2"]
		if case[0]:
			done.append(&"level_3")
		_set_progress(done)
		var scene: Node3D = await _load(tree, L3)
		var player: Node = scene.get_node(^"Player")
		scene.get_node(^"BlastBreach").call(&"apply_entry_tools", player)
		var unlocks: ToolUnlocks = player.get_node(^"ToolUnlocks") as ToolUnlocks
		for id: StringName in ToolUnlocks.ALL:
			if unlocks.is_unlocked(id) != (case[1] as Array).has(id):
				fail("breach entry, level_3 done=%s: %s unlocked=%s" % [case[0], id, unlocks.is_unlocked(id)])
		_free(tree, scene)
		_set_progress([])


func _expect_kit(path: String, done: Array[StringName], want: Array[StringName]) -> void:
	_set_progress(done)
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, path)
	if scene == null:
		fail("failed to load %s" % path)
		return
	var unlocks: ToolUnlocks = scene.get_node_or_null(^"Player/ToolUnlocks") as ToolUnlocks
	if unlocks == null:
		fail("%s has no Player/ToolUnlocks" % path)
	else:
		for id: StringName in ToolUnlocks.ALL:
			if unlocks.is_unlocked(id) != want.has(id):
				fail("%s with %s done: %s unlocked=%s, expected %s" % [path.get_file(), done, id, unlocks.is_unlocked(id), want.has(id)])
	_free(tree, scene)
	_set_progress([])


func _set_progress(done: Array[StringName]) -> void:
	var progress: Progress = Progress.shared()
	progress.reset()
	for id: StringName in done:
		Events.level_completed.emit(id, 10.0)


func _load(tree: SceneTree, path: String) -> Node3D:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	for i: int in range(4):
		await tree.physics_frame
	return inst


func _free(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()
