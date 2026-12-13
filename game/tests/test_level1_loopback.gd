extends RefCounted
## #1514: Level 1's side task. The gate between the Dry Cistern and the Windmill Basin locks with the basin's
## arena; yanking the winch hook in the Rigger's Gap opens it, lights the return hook and uncovers a cache,
## and the way from the ledge back into the Cistern is then walkable.

const SCENE_PATH := "res://levels/level1/level_1.tscn"
## Feet positions from the basin's drop-in ledge back into the Dry Cistern.
const WALK: Array[Vector3] = [
	Vector3(0, -6.5, -205.8), Vector3(0, -6.5, -202.0), Vector3(0, -6.5, -198.9), Vector3(0, -6.5, -194.0),
	Vector3(0, -6.5, -189.2), Vector3(0, -6.5, -184.0),
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_loop_back_opens_from_the_gap_and_walks_to_the_cistern() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = (load(SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(scene)
	await _ticks(tree, 4)
	var loop: Node3D = scene.get_node_or_null("LoopBack") as Node3D
	if loop == null:
		fail("Level 1 has no LoopBack side task")
		_cleanup(tree, scene)
		return
	var gate: BlastShutter = loop.get_node("Gate")
	var winch: GrapplePoint = loop.get_node("WinchHook")
	var back: GrapplePoint = loop.get_node("ReturnHook")
	var lamp: Node3D = loop.get_node("OpenLamp")
	var cache: Node3D = scene.get_node("Ledger/Props/BasinCrateWestDune")
	var player: CharacterBody3D = scene.get_node("Player")
	player.set_physics_process(false)

	if not gate.is_fully_open():
		fail("the gate must be open on the way down")
	if back.enabled or lamp.visible or cache.visible:
		fail("return hook, lamp and cache must be dark before the side task is done")

	for path: String in ["A1DryCistern/Arena", "A2WindmillBasin/Arena"]:
		var arena: Arena = scene.get_node(path)
		arena.waves.clear()
		arena.start_arena(player)
	await _ticks(tree, 150)
	if not gate.is_fully_closed():
		fail("the gate must stay shut after the basin is cleared")
	if not _blocked(player):
		fail("the shut gate must block the way back to the Cistern")

	# Both hooks are in clear sight of where the player yanks them from.
	_need_sight(scene, Vector3(20.3, -6.9, -247.9), winch.global_position, "winch from the rigger's perch")
	_need_sight(scene, Vector3(0, -8.4, -213.0), back.global_position, "return hook from the basin floor")

	Events.grapple_started.emit(winch)
	await _ticks(tree, 150)
	if not gate.is_fully_open():
		fail("yanking the winch hook must open the gate")
	if not back.enabled or winch.enabled:
		fail("opening must light the return hook and spend the winch hook")
	if not lamp.visible:
		fail("the warm-white lamp must be lit when open")
	if not cache.visible or cache.global_position.distance_to(back.global_position) > 6.0:
		fail("the cache must show up on the ledge")
	if _blocked(player):
		fail("the way from the ledge into the Cistern is still blocked")
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for p: Vector3 in WALK:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.5, 0), p + Vector3(0, -0.5, 0))).is_empty():
			fail("no floor at %s on the way back" % str(p))
	_cleanup(tree, scene)


## True when the player's capsule cannot be swept along `WALK`.
func _blocked(player: CharacterBody3D) -> bool:
	for i: int in WALK.size() - 1:
		var from := Transform3D(player.global_basis, WALK[i] + Vector3(0, 0.08, 0))
		if player.test_move(from, WALK[i + 1] - WALK[i]):
			return true
	return false


func _need_sight(scene: Node3D, eye: Vector3, hook: Vector3, what: String) -> void:
	var hit: Dictionary = scene.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(eye, hook))
	if not hit.is_empty():
		fail("no line of sight to the %s: blocked by %s at %s" % [what, hit.collider, hit.position])


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in count:
		await tree.physics_frame


func _cleanup(tree: SceneTree, node: Node) -> void:
	tree.root.remove_child(node)
	node.free()
