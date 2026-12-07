extends RefCounted

const SCENE := "res://levels/test/test_arena.tscn"
const EYE := 1.7

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_sizes_and_markers() -> void:
	var arena: Node3D = (load(SCENE) as PackedScene).instantiate()
	for wall: CSGBox3D in arena.get_node("Walls").get_children():
		if not is_equal_approx(wall.position.y + wall.size.y / 2.0, 6.0):
			fail("wall %s is not 6 m high" % wall.name)
	for height: int in [2, 4, 6]:
		var platform: CSGBox3D = arena.get_node("Platforms/Platform%dm" % height)
		if not is_equal_approx(platform.position.y + platform.size.y / 2.0, float(height)):
			fail("%s top is not at %d m" % [platform.name, height])
	var cover_heights: Dictionary = {}
	for cover: CSGBox3D in arena.get_node("Cover").get_children():
		var h: float = snappedf(cover.size.y, 0.01)
		cover_heights[h] = true
		if not (is_equal_approx(h, 1.1) or is_equal_approx(h, 2.2)):
			fail("cover %s is %s m, expected 1.1 or 2.2" % [cover.name, h])
	if cover_heights.size() != 2:
		fail("expected both waist-high and full-height cover")
	if not (arena.get_node_or_null("PlayerSpawn") is Marker3D):
		fail("PlayerSpawn Marker3D missing")
	if arena.get_node("TargetSpots").get_child_count() != 6:
		fail("expected 6 target spots")
	if arena.find_children("*", "DirectionalLight3D").size() != 1:
		fail("expected exactly one DirectionalLight3D")
	if arena.find_children("*", "WorldEnvironment").size() != 1:
		fail("expected a WorldEnvironment")
	arena.free()


func test_targets_stand_on_something_and_are_visible_from_spawn() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Node3D = await _add_arena(tree)
	var space: PhysicsDirectSpaceState3D = arena.get_world_3d().direct_space_state
	var eye: Vector3 = (arena.get_node("PlayerSpawn") as Marker3D).position + Vector3.UP * EYE
	var heights: Dictionary = {}
	for spot: Marker3D in arena.get_node("TargetSpots").get_children():
		var p: Vector3 = spot.position
		heights[p.y] = true
		var distance: float = eye.distance_to(p)
		if distance < 5.0 or distance > 30.0:
			fail("%s is %.1f m from spawn, expected 5-30" % [spot.name, distance])
		var down: Dictionary = space.intersect_ray(
			PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.5, p + Vector3.DOWN * 0.5))
		if down.is_empty() or absf((down["position"] as Vector3).y - p.y) > 0.05:
			fail("%s does not stand on a surface" % spot.name)
		# chest height of a 1.8 m target
		var sight: Dictionary = space.intersect_ray(
			PhysicsRayQueryParameters3D.create(eye, p + Vector3.UP * 1.2))
		if not sight.is_empty():
			fail("%s is hidden from spawn by %s" % [spot.name, sight["collider"]])
	if heights.size() < 4:
		fail("target spots use only %d heights" % heights.size())
	_remove_arena(tree, arena)


func test_player_sized_body_can_walk_up_to_6m() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Node3D = await _add_arena(tree)
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	body.add_child(shape)
	body.floor_snap_length = 0.4
	body.position = Vector3(-13, 0.05, 12)
	arena.add_child(body)

	var route: Array[Vector3] = [
		Vector3(-13, 2, 3), Vector3(-11, 2, -1), Vector3(-11, 4, -9.5), Vector3(7, 6, -9.5)]
	for target: Vector3 in route:
		var arrived := false
		for i: int in 600:
			await tree.physics_frame
			var flat := Vector3(target.x - body.position.x, 0, target.z - body.position.z)
			if flat.length() < 0.3:
				arrived = true
				break
			var move: Vector3 = flat.normalized() * 6.0
			body.velocity = Vector3(move.x, body.velocity.y - 20.0 / Engine.physics_ticks_per_second, move.z)
			body.move_and_slide()
		if not arrived or absf(body.position.y - target.y) > 0.2:
			fail("could not walk to %s, stopped at %s" % [target, body.position])
			break
	_remove_arena(tree, arena)


func _add_arena(tree: SceneTree) -> Node3D:
	var arena: Node3D = (load(SCENE) as PackedScene).instantiate()
	tree.root.add_child(arena)
	# CSG builds its collision shapes a frame after entering the tree
	for i: int in 3:
		await tree.physics_frame
	return arena


func _remove_arena(tree: SceneTree, arena: Node3D) -> void:
	tree.root.remove_child(arena)
	arena.free()
