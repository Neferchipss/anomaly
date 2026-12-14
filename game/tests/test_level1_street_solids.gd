extends RefCounted
## #1946: the onboarding street's dead trees are solid, and a replay's satchels cannot carry the player over its
## 4 m walls and out of the level.

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_trees_block_and_nothing_leaves_over_the_walls() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate()
	var player: Node = level.get_node("Player")
	level.remove_child(player)
	player.free()
	tree.root.add_child(level)
	for i: int in 6:
		await tree.physics_frame
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	for at: Vector3 in [Vector3(5.0, 1.0, -27.0), Vector3(-5.1, 1.0, -72.0), Vector3(5.1, 1.0, -107.0)]:
		var point := PhysicsPointQueryParameters3D.new()
		point.position = at
		if space.intersect_point(point).is_empty():
			fail("the dead tree at %s is not solid" % at)
	# 12 m up: higher than a satchel jump's apex from the street.
	for z: float in [-10.0, -60.0, -105.0, -130.0, -150.0]:
		for side: float in [-1.0, 1.0]:
			var ray := PhysicsRayQueryParameters3D.create(Vector3(0.0, 12.0, z), Vector3(side * 12.0, 12.0, z))
			if space.intersect_ray(ray).is_empty():
				fail("nothing stops a jump over the %s wall at z %.0f" % ["west" if side < 0.0 else "east", z])
	var back := PhysicsRayQueryParameters3D.create(Vector3(0.0, 12.0, -25.0), Vector3(0.0, 12.0, 8.0))
	if space.intersect_ray(back).is_empty():
		fail("nothing stops a jump over the start wall")
	tree.root.remove_child(level)
	level.free()
