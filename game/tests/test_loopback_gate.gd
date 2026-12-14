extends RefCounted
## #2379: CONTINUE / LOAD GAME restore the Windmill Basin as cleared (`Arena.restore_cleared()` emits only
## `arena_cleared`), so the Level 1 loop-back gate must shut on that too, and stay open once yanked open.

const SCENE_PATH := "res://levels/level1/level_1.tscn"
const BASIN := &"l1_a2_windmill_basin"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_a_restored_clear_shuts_the_gate_unless_the_winch_opened_it() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = (load(SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await _ticks(tree, 4)
	var loop: Node3D = scene.get_node("LoopBack")
	var gate: BlastShutter = loop.get_node("Gate")

	Events.arena_cleared.emit(&"l1_a1_dry_cistern")
	if gate.is_locked():
		fail("clearing another arena must not shut the gate")

	Events.arena_cleared.emit(BASIN)
	if not gate.is_fully_closed():
		fail("a restored clear of the basin must leave the gate shut at once")

	loop.call(&"open")
	Events.arena_cleared.emit(BASIN)
	await _ticks(tree, 2)
	if gate.is_locked():
		fail("a gate the winch opened must stay open on a later clear")

	tree.root.remove_child(scene)
	scene.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in count:
		await tree.physics_frame
