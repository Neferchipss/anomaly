extends RefCounted
## Headless tests for the boss hall's two ceiling oculi and the machine grinding past (#1115).

const STAGE_PATH := "res://levels/level5/l5_boss_heart.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_two_openings_over_the_outer_ring() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: Node3D = await _load_stage(tree)
	var oculi: Array[Node3D] = _oculi(stage)
	if oculi.size() != 2:
		fail("expected 2 oculi, got %d" % oculi.size())
		_cleanup(stage)
		return
	# Baked (#792): the hall shell is one mesh in hall coordinates instead of a live CSG combiner.
	var hall := stage.get_node("BakedMeshes/Baked_Hall") as MeshInstance3D
	var baked: TriangleMesh = hall.mesh.generate_triangle_mesh()
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	for o: Node3D in oculi:
		var p: Vector3 = o.global_position
		var r: float = Vector2(p.x, p.z).length()
		if p.y <= 20.0:
			fail("%s is not above 20 m (y %.2f)" % [o.name, p.y])
		if r < 13.0 or r > 22.0:
			fail("%s is not over the outer floor ring (r %.1f)" % [o.name, r])
		# The ceiling is really cut: nothing of the hall mesh between 21 m and 22.9 m.
		for off: Vector3 in [Vector3.ZERO, Vector3(2.8, 0, 0), Vector3(0, 0, -2.8)]:
			var from := Vector3(p.x, 21.0, p.z) + off
			if not baked.intersect_segment(from, from + Vector3(0.0, 1.9, 0.0)).is_empty():
				fail("%s: the ceiling is still closed at %s" % [o.name, str(off)])
		# Containment stays: an unseen lid keeps the player in.
		var q := PhysicsRayQueryParameters3D.create(Vector3(p.x, 18.0, p.z), Vector3(p.x, 30.0, p.z))
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty() or absf((hit["position"] as Vector3).y - 22.0) > 0.05:
			fail("%s has no lid at ceiling height" % o.name)
		# Clear of the cable anchors, hooks and the core's line.
		for group: String in ["RingAnchors", "GrapplePoints"]:
			for n: Node in stage.get_node(group).get_children():
				var a: Vector3 = (n as Node3D).global_position
				if Vector2(a.x - p.x, a.z - p.z).length() < 6.0:
					fail("%s is too close to %s" % [o.name, n.name])
	if oculi[0].global_position.x * oculi[1].global_position.x + oculi[0].global_position.z * oculi[1].global_position.z >= 0.0:
		fail("the oculi are not on opposite sides")
	_cleanup(stage)


func test_machine_is_scenery_only() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: Node3D = await _load_stage(tree)
	var oculi: Array[Node3D] = _oculi(stage)
	if oculi.is_empty():
		fail("no oculi")
	for o: Node3D in oculi:
		var machine: Node = o.get_node_or_null("Machine")
		if machine == null or machine.get_child_count() == 0:
			fail("%s has no machine" % o.name)
			continue
		var nodes: Array[Node] = machine.find_children("*", "", true, false)
		for n: Node in nodes:
			if n is CollisionObject3D or n is CollisionShape3D or (n is CSGShape3D and (n as CSGShape3D).use_collision):
				fail("%s collides" % n.name)
			if n is GrapplePoint or n.is_in_group(&"grapple_point"):
				fail("%s is grappleable" % n.name)
			if n is Light3D:
				fail("%s is a light" % n.name)
	_cleanup(stage)


func test_pose_is_deterministic_loops_and_is_slow() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: Node3D = await _load_stage(tree)
	var root: Node = stage.get_node_or_null("Oculi")
	if root == null or not root.has_method(&"set_time"):
		fail("no Oculi node with set_time")
		_cleanup(stage)
		return
	root.set_process(false)
	var period: float = root.get(&"PERIOD_S")
	var a: Array[Transform3D] = _pose(root, 0.0)
	var b: Array[Transform3D] = _pose(root, 30.0)
	if a.is_empty() or _same(a, b):
		fail("set_time(0) and set_time(30) give the same pose")
	for t: float in [0.0, 7.3, 30.0]:
		if not _same(_pose(root, t), _pose(root, t + period)):
			fail("set_time(%.1f) differs from one period later" % t)
	# Well under 1 m/s: no machine node moves more than 0.06 m in 0.1 s (loop wraps excluded).
	for i: int in range(int(period)):
		var p0: Array[Transform3D] = _pose(root, float(i))
		var p1: Array[Transform3D] = _pose(root, float(i) + 0.1)
		for k: int in range(p0.size()):
			var d: float = p0[k].origin.distance_to(p1[k].origin)
			if d > 0.06 and d < 1.0:
				fail("a machine part moves %.2f m/s" % (d * 10.0))
				_cleanup(stage)
				return
	_cleanup(stage)


func _pose(root: Node, t: float) -> Array[Transform3D]:
	root.call(&"set_time", t)
	var out: Array[Transform3D] = []
	for n: Node in root.find_children("*", "Node3D", true, false):
		out.append((n as Node3D).global_transform)
	return out


func _same(a: Array[Transform3D], b: Array[Transform3D]) -> bool:
	if a.size() != b.size():
		return false
	for i: int in range(a.size()):
		if not a[i].is_equal_approx(b[i]):
			return false
	return true


func _oculi(stage: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var root: Node = stage.get_node_or_null("Oculi")
	if root != null:
		for c: Node in root.get_children():
			if c is Node3D:
				out.append(c as Node3D)
	return out


func _load_stage(tree: SceneTree) -> Node3D:
	var stage := (load(STAGE_PATH) as PackedScene).instantiate() as Node3D
	tree.root.add_child(stage)
	for _i: int in range(4):
		await tree.physics_frame
	return stage


func _cleanup(stage: Node3D) -> void:
	stage.get_parent().remove_child(stage)
	stage.free()
