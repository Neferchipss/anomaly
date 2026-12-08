extends RefCounted

const PROP_SCENE := "res://levels/props/grapple_point.tscn"
const ARENA_SCENE := "res://levels/test/test_arena.tscn"
const GrapplePointScript := preload("res://levels/props/grapple_point.gd")
const GROUP_NAME: StringName = &"grapple_point"
const MAX_HORIZONTAL_REACH_M := 25.0
const MIN_HEIGHT_M := 2.0
const MAX_HEIGHT_M := 10.0
const EYE_HEIGHT_M := 1.7

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_prop_scene_contract_and_group() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var packed: PackedScene = load(PROP_SCENE) as PackedScene
	if packed == null:
		fail("could not load %s" % PROP_SCENE)
		return

	var point: Node3D = packed.instantiate() as Node3D
	if point == null:
		fail("grapple_point.tscn root is not a Node3D")
		return

	if not (point is GrapplePointScript):
		fail("grapple_point.tscn root script is not GrapplePoint")
	if not point.is_in_group(GROUP_NAME):
		fail("grapple_point.tscn root is not in group &\"grapple_point\"")
	if not point.has_method("set_highlighted"):
		fail("GrapplePoint missing set_highlighted(on: bool) method")

	tree.root.add_child(point)
	await tree.process_frame

	if not point.get("enabled"):
		fail("expected enabled to default to true")
	if point.call("is_highlighted"):
		fail("expected highlighted to default to false")

	var found: Array[Node] = tree.get_nodes_in_group(GROUP_NAME)
	if not found.has(point):
		fail("SceneTree.get_nodes_in_group(&\"grapple_point\") did not return the prop")

	tree.root.remove_child(point)
	point.free()


func test_enabled_and_highlight_toggles_and_instance_isolation() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var packed: PackedScene = load(PROP_SCENE) as PackedScene
	var point_a: Node3D = packed.instantiate() as Node3D
	var point_b: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(point_a)
	tree.root.add_child(point_b)
	await tree.process_frame

	point_a.call("set_highlighted", true)
	if not point_a.call("is_highlighted"):
		fail("set_highlighted(true) did not activate highlight on point_a")
	if point_b.call("is_highlighted"):
		fail("highlighting point_a leaked state onto point_b")

	var ring_a: MeshInstance3D = point_a.get_node("SignifierRing") as MeshInstance3D
	var ring_b: MeshInstance3D = point_b.get_node("SignifierRing") as MeshInstance3D
	var mat_a: ShaderMaterial = ring_a.material_override as ShaderMaterial
	var mat_b: ShaderMaterial = ring_b.material_override as ShaderMaterial
	if mat_a == null or mat_b == null:
		fail("SignifierRing missing unique ShaderMaterial override")
	else:
		if not is_equal_approx(float(mat_a.get_shader_parameter("highlighted")), 1.0):
			fail("highlighted point_a ring shader parameter != 1.0")
		if not is_equal_approx(float(mat_b.get_shader_parameter("highlighted")), 0.0):
			fail("unhighlighted point_b ring shader parameter leaked to %s" % mat_b.get_shader_parameter("highlighted"))

	var core_a: MeshInstance3D = point_a.get_node("VisualRoot/CoreOrb") as MeshInstance3D
	var core_mat_a: StandardMaterial3D = core_a.material_override as StandardMaterial3D
	if core_mat_a == null or not core_mat_a.albedo_color.is_equal_approx(GrapplePointScript.HIGHLIGHT_COLOR):
		fail("highlighted core albedo did not switch to acid green #9dff4a")

	point_a.call("set_highlighted", false)
	if point_a.call("is_highlighted"):
		fail("set_highlighted(false) did not turn highlight off")
	if mat_a != null and not is_equal_approx(float(mat_a.get_shader_parameter("highlighted")), 0.0):
		fail("unhighlighted point_a ring shader parameter did not reset to 0.0")

	# Disabling while highlighted must turn highlight off and hide the signifier ring.
	point_a.call("set_highlighted", true)
	point_a.set("enabled", false)
	if point_a.get("enabled"):
		fail("enabled = false did not stick")
	if point_a.call("is_highlighted"):
		fail("disabling a highlighted point must clear its highlight")
	if ring_a.visible:
		fail("disabled grapple point should hide its signifier ring")

	# Calling set_highlighted(true) while disabled must stay unhighlighted.
	point_a.call("set_highlighted", true)
	if point_a.call("is_highlighted"):
		fail("disabled grapple point must ignore set_highlighted(true)")

	# Re-enabling restores normal highlight capability.
	point_a.set("enabled", true)
	point_a.call("set_highlighted", true)
	if not point_a.call("is_highlighted") or not ring_a.visible:
		fail("re-enabled grapple point failed to highlight")

	tree.root.remove_child(point_a)
	tree.root.remove_child(point_b)
	point_a.free()
	point_b.free()


func test_arena_has_three_valid_reachable_grapple_points() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Node3D = (load(ARENA_SCENE) as PackedScene).instantiate() as Node3D
	tree.root.add_child(arena)
	for i: int in 3:
		await tree.physics_frame

	var spawn: Marker3D = arena.get_node_or_null("PlayerSpawn") as Marker3D
	if spawn == null:
		fail("test_arena.tscn missing PlayerSpawn")
		_cleanup_node(tree, arena)
		return

	var points: Array[Node3D] = []
	for node: Node in tree.get_nodes_in_group(GROUP_NAME):
		if arena.is_ancestor_of(node) and node is Node3D:
			points.append(node as Node3D)

	if points.size() != 3:
		fail("expected 3 grapple_point nodes in test_arena.tscn, found %d" % points.size())

	var space: PhysicsDirectSpaceState3D = arena.get_world_3d().direct_space_state
	var eye: Vector3 = spawn.global_position + Vector3.UP * EYE_HEIGHT_M

	for p: Node3D in points:
		if not (p is GrapplePointScript):
			fail("%s in grapple_point group is not a GrapplePoint instance" % p.name)
		if not p.get("enabled"):
			fail("%s should be enabled by default in test_arena.tscn" % p.name)

		var pos: Vector3 = p.global_position
		if pos.y < MIN_HEIGHT_M or pos.y > MAX_HEIGHT_M:
			fail("%s height %.2f m is outside 2-10 m range" % [p.name, pos.y])

		var horiz_dist: float = Vector2(
			pos.x - spawn.global_position.x,
			pos.z - spawn.global_position.z
		).length()
		if horiz_dist > MAX_HORIZONTAL_REACH_M:
			fail("%s horizontal reach from spawn is %.2f m (> %.1f m)" % [p.name, horiz_dist, MAX_HORIZONTAL_REACH_M])

		var sight: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, pos))
		if not sight.is_empty():
			fail("%s sightline from spawn is blocked by %s" % [p.name, sight["collider"]])

		var landing: Dictionary = space.intersect_ray(
			PhysicsRayQueryParameters3D.create(pos, Vector3(pos.x, -1.0, pos.z))
		)
		if landing.is_empty():
			fail("%s has no safe landing surface below" % p.name)
		elif (landing["normal"] as Vector3).y < 0.9:
			fail("%s landing surface below is not flat (normal=%s)" % [p.name, landing["normal"]])

	_cleanup_node(tree, arena)


func _cleanup_node(tree: SceneTree, node: Node) -> void:
	tree.root.remove_child(node)
	node.free()
