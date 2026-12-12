extends RefCounted
## Level 2 side task (#1515): behind the Plaza exit a ramp climbs to a locked shutter in the Plaza's north wall
## that opens onto the NE satchel ledge. Walks the route before and after the release pad opens it.

const SCENE_PATH := "res://levels/level2/level_2.tscn"
## Ramp foot, ramp top, shutter, ledge.
const ROUTE: Array[Vector3] = [
	Vector3(12.1, -9.27, -146.0), Vector3(12.1, -7.0, -138.0), Vector3(12.1, -4.2, -129.0),
	Vector3(12.1, -3.27, -127.0), Vector3(12.1, -3.27, -125.0), Vector3(12.1, -3.27, -122.8),
]
const LEDGE := Vector3(13.8, -3.27, -120.0)

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_shutter_blocks_until_pad_then_route_reaches_ledge() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = (load(SCENE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	await _ticks(tree, 4)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var shutter: Node = scene.get_node("Loopback/LoopbackShutter")
	if not shutter.call(&"is_locked"):
		fail("shutter should start locked")
	for p: Vector3 in ROUTE:
		if space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 0.6, 0), p + Vector3(0, -1.0, 0))).is_empty():
			fail("no floor under %s" % str(p))
	var blocked: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(12.1, -2.2, -128.0), Vector3(12.1, -2.2, -123.0)))
	if blocked.is_empty():
		fail("locked shutter lets the ramp through to the ledge")
	scene.call(&"open_loopback")
	await tree.create_timer(3.5).timeout
	await _ticks(tree, 2)
	space = scene.get_world_3d().direct_space_state
	var open_hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(
			Vector3(12.1, -2.2, -128.0), Vector3(12.1, -2.2, -123.0)))
	if not open_hit.is_empty():
		fail("opened shutter still blocks: %s" % str((open_hit["collider"] as Node).get_path()))
	for i: int in range(ROUTE.size() - 1):
		var a: Vector3 = ROUTE[i] + Vector3(0, 1.0, 0)
		var b: Vector3 = ROUTE[i + 1] + Vector3(0, 1.0, 0)
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(a, b)).is_empty():
			fail("route blocked between %s and %s" % [str(ROUTE[i]), str(ROUTE[i + 1])])
	if space.intersect_ray(PhysicsRayQueryParameters3D.create(LEDGE + Vector3(0, 0.6, 0), LEDGE + Vector3(0, -1.0, 0))).is_empty():
		fail("no ledge floor at %s" % str(LEDGE))
	var lamp: Light3D = scene.get_node("Loopback/OpenLight") as Light3D
	if lamp.light_energy <= 0.0:
		fail("doorway not lit warm when open")
	tree.root.remove_child(scene)
	scene.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in range(count):
		await tree.physics_frame
