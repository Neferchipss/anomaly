extends RefCounted
## #2256: the Slanted Bazaar is open and shows the way up: a clear lane down the middle, a wide ramp to the roofs in
## sight from the start that the real player can run up, a wave-1 Claw on a roof, ground enemies that reach street and
## roofs, no surfaces lying in one plane (flicker), and the Ledger's crates on the crates you see (in Level 2).
## Points are in the street's frame (tilted with the street slab): x across, y above the floor, z towards the start.

const SCENE := "res://levels/level3/l3_a1_slanted_bazaar.tscn"
const LEVEL := "res://levels/level2/level_2.tscn"
const ROOF_Y := 4.5
## Street-frame points on the ramp's surface, low to head (x is its middle). The entry ledge's lip hides the lowest
## 1.5 m of it (and the floor there) from the very spot the player starts on.
const RAMP_POINTS: Array[Vector3] = [Vector3(2.9, 1.73, 15.5), Vector3(2.9, 2.81, 13.0), Vector3(2.9, 3.89, 10.5)]
## Roof edge beside the north bridge, both sides.
const ROOF_EDGES: Array[Vector3] = [Vector3(-4.9, 4.55, 9.5), Vector3(4.9, 4.55, 9.5)]
const ROOF_GOALS: Array[Vector3] = [Vector3(-9, 4.5, -12), Vector3(-8, 4.5, 6), Vector3(9, 4.5, -12), Vector3(8, 4.5, 4)]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_a_clear_lane_runs_down_the_middle() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, SCENE)
	var box := BoxShape3D.new()
	box.size = Vector3(2.1, 1.5, 38.0)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = 1
	query.transform = _frame(scene) * Transform3D(Basis.IDENTITY, Vector3(0, 1.15, -1.0))
	var found: Array[String] = []
	for hit: Dictionary in scene.get_world_3d().direct_space_state.intersect_shape(query, 16):
		found.append(str((hit["collider"] as Node).name))
	if not found.is_empty():
		fail("the middle of the street (x -1.05..1.05) is blocked by %s" % ", ".join(found))
	for hull: Node3D in scene.get_node("Geometry/BusHulls").get_children():
		var at: Vector3 = _frame(scene).affine_inverse() * hull.global_position
		if absf(at.x) < 2.0 or absf(rad_to_deg(hull.rotation.y)) > 5.0:
			fail("%s should lie along the street against a side, at x %.1f" % [hull.name, at.x])
	_free(tree, scene)


func test_the_player_runs_up_the_street_ramp_and_down_again() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, SCENE)
	var player := scene.get_node("Player") as Player
	var frame: Transform3D = _frame(scene)
	var up: float = await _run(tree, player, frame, Vector3(2.9, 0.05, 21.0), -1.0, 8.2)
	if up < ROOF_Y - 0.15:
		fail("running up the ramp from the street ends %.2f m up, not on the north bridge (%.1f)" % [up, ROOF_Y])
	var down: float = await _run(tree, player, frame, Vector3(2.9, ROOF_Y + 0.05, 8.3), 1.0, 20.5)
	if down > 0.3:
		fail("running down the ramp ends %.2f m up, not on the street" % down)
	_free(tree, scene)


func test_the_way_up_is_in_the_first_view() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, SCENE)
	var frame: Transform3D = _frame(scene)
	var eye: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position + Vector3(0, 1.7, 0)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for p: Vector3 in RAMP_POINTS:
		var to: Vector3 = frame * p
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, to + (to - eye).normalized()))
		if hit.is_empty() or (hit["position"] as Vector3).distance_to(to) > 0.3:
			fail("no ramp surface in sight from the start at %s" % str(p))
	var hung: Array[Node] = scene.get_node("Props/LaundryLines").find_children("*", "MeshInstance3D", true, false)
	for p: Vector3 in RAMP_POINTS + ROOF_EDGES:
		for n: Node in hung:
			var mi := n as MeshInstance3D
			if mi.mesh != null and (mi.global_transform * mi.mesh.get_aabb()).intersects_segment(eye, frame * p):
				fail("washing hangs between the start and %s (%s)" % [str(p), mi.get_parent().name])
	_free(tree, scene)


func test_wave_1_puts_a_claw_on_a_roof_and_ground_enemies_reach_street_and_roofs() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, SCENE)
	for i: int in 30:
		await tree.physics_frame
	var frame: Transform3D = _frame(scene)
	var arena: Node = scene.get_node("Arena")
	var chutes: Node = arena.get_node("SpawnPoints")
	var high: int = 0
	for spawn: Resource in (arena.get("waves")[0] as Resource).get("spawns"):
		for marker: StringName in spawn.get("spawn_marker_names"):
			var chute := chutes.get_node_or_null(NodePath(String(marker))) as Node3D
			if chute != null and (frame.affine_inverse() * chute.global_position).y > ROOF_Y - 0.5:
				high += mini(int(spawn.get("count")), 1)
	if high < 1:
		fail("wave 1 has no enemy starting on a roof")
	var map: RID = scene.get_world_3d().navigation_map
	var street: Vector3 = (arena.get_node("CheckpointSpawn") as Node3D).global_position
	var starts: Array = [["the checkpoint", street]]
	for chute: Node3D in chutes.get_children():
		starts.append([str(chute.name), chute.global_position])
	for start: Array in starts:
		var goals: Array = [["the street", street]]
		for g: Vector3 in ROOF_GOALS:
			goals.append(["the roof at %s" % str(g), frame * g])
		for goal: Array in goals:
			var path: PackedVector3Array = NavigationServer3D.map_get_path(map, start[1], goal[1], true)
			if path.is_empty() or path[path.size() - 1].distance_to(goal[1]) > 1.2:
				fail("no walking way from %s to %s" % [start[0], goal[0]])
	_free(tree, scene)


func test_no_two_surfaces_lie_in_one_plane() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, SCENE)
	var to_street: Transform3D = _frame(scene).affine_inverse()
	var boxes: Array = []
	for n: Node in scene.find_children("*", "CSGBox3D", true, false):
		var box := n as CSGBox3D
		var t: Transform3D = to_street * box.global_transform
		if box.layers == 0 or not t.basis.is_equal_approx(Basis.IDENTITY):
			continue
		boxes.append([box, AABB(t.origin - box.size * 0.5, box.size)])
	for i: int in boxes.size():
		for j: int in range(i + 1, boxes.size()):
			if (boxes[i][0] as CSGBox3D).material == (boxes[j][0] as CSGBox3D).material:
				continue # the same paint at the same spot looks the same whichever wins
			var a: AABB = boxes[i][1]
			var b: AABB = boxes[j][1]
			# sides and tops: nobody sees an underside lying on an underside
			for face: Array in [[0, a.position.x - b.position.x], [0, a.end.x - b.end.x], [1, a.end.y - b.end.y],
					[2, a.position.z - b.position.z], [2, a.end.z - b.end.z]]:
				var axis: int = face[0]
				var u: int = (axis + 1) % 3
				var v: int = (axis + 2) % 3
				var wide: float = minf(a.end[u], b.end[u]) - maxf(a.position[u], b.position[u])
				var tall: float = minf(a.end[v], b.end[v]) - maxf(a.position[v], b.position[v])
				if absf(face[1]) < 0.006 and wide > 0.05 and tall > 0.05 and _seen(a.intersection(b), axis, a, b, boxes):
					fail("%s and %s lie in one plane (%.1f m2): they flicker" % [boxes[i][0].name, boxes[j][0].name, wide * tall])
	_free(tree, scene)


func test_the_ledger_crates_are_the_crates_you_see_in_level_2() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level: Node3D = await _load(tree, LEVEL)
	for i: int in 3:
		var crate := level.get_node_or_null("L3Ledger/Breakables/CoverCrate_A1_%d" % (i + 1)) as Node3D
		var step := level.get_node_or_null("A1SlantedBazaar/Geometry/Cover/BusHull_%d_StepCrate" % (i + 1)) as Node3D
		if crate == null or step == null:
			fail("crate %d is missing" % (i + 1))
		elif crate.global_position.distance_to(step.global_position) > 0.05:
			fail("CoverCrate_A1_%d stands %.2f m from the crate you see" % [i + 1, crate.global_position.distance_to(step.global_position)])
	# and the ramp is there to run up in the level as played, not only in the stand-alone piece
	var frame: Transform3D = _frame(level.get_node("A1SlantedBazaar") as Node3D)
	var up: float = await _run(tree, level.get_node("Player") as Player, frame, Vector3(2.9, 0.05, 21.0), -1.0, 8.2)
	if up < ROOF_Y - 0.15:
		fail("in Level 2 running up the ramp ends %.2f m up, not on the north bridge" % up)
	_free(tree, level)


## Whether the shared face of `a` and `b` (across `axis`) can be seen: above the street, and not buried in a third box.
func _seen(shared: AABB, axis: int, a: AABB, b: AABB, boxes: Array) -> bool:
	if shared.end.y < 0.05:
		return false
	# just outside the face the two share
	var at: Vector3 = shared.get_center()
	var high: bool = axis == 1 or absf(a.end[axis] - b.end[axis]) < 0.006
	at[axis] = (a.end[axis] + 0.008) if high else (a.position[axis] - 0.008)
	for entry: Array in boxes:
		var other: AABB = entry[1]
		if other != a and other != b and other.has_point(at):
			return false
	return true


## Runs the real player along z (direction -1 or 1) until it passes `end_z`; returns its height over the street.
func _run(tree: SceneTree, player: Player, frame: Transform3D, from: Vector3, direction: float, end_z: float) -> float:
	Input.action_release(&"move_forward")
	player.global_position = frame * from
	player.velocity = Vector3.ZERO
	for i: int in 30:
		await tree.physics_frame
	player.rotation.y = 0.0 if direction < 0.0 else PI
	Input.action_press(&"move_forward")
	for i: int in 240:
		await tree.physics_frame
		var z: float = (frame.affine_inverse() * player.global_position).z
		if (z - end_z) * direction >= 0.0:
			break
	Input.action_release(&"move_forward")
	return (frame.affine_inverse() * player.global_position).y


## Street frame -> world.
func _frame(piece: Node3D) -> Transform3D:
	var slab := piece.get_node("Geometry/Street/StreetSlab") as Node3D
	return Transform3D(slab.global_basis, piece.global_position)


## The scene without its waves: geometry only (the wave resources stay readable on the Arena).
func _load(tree: SceneTree, path: String) -> Node3D:
	var scene: Node3D = (load(path) as PackedScene).instantiate() as Node3D
	tree.root.add_child(scene)
	for i: int in 10:
		await tree.physics_frame
	return scene


func _free(tree: SceneTree, scene: Node3D) -> void:
	tree.root.remove_child(scene)
	scene.free()
