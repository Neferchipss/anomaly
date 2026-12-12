extends RefCounted

const C1A_SCENE_PATH := "res://levels/level1/l1_c1a_sunlit_ridge.tscn"
const C1B_SCENE_PATH := "res://levels/level1/l1_c1b_siphon_culvert.tscn"
const MAX_WALK_SECONDS := 25.0
const MIN_PATH_METERS := 210.0
const GRAPPLE_GROUP := &"grapple_point"

# Reserved gameplay colours (kb/art-bible.md): never used on connector wayfinding or lights.
const RESERVED_COLORS: Array[Color] = [
	Color(1.0, 0.6980, 0.1216, 1.0), # #ffb21f weakpoint amber
	Color(0.2118, 0.9412, 1.0, 1.0), # #36f0ff parry cyan
	Color(1.0, 0.1765, 0.2275, 1.0), # #ff2d3a rage red
	Color(0.6157, 1.0, 0.2902, 1.0), # #9dff4a grapple acid green
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_c1a_sunlit_ridge_loads_walk_time_and_beats() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree, C1A_SCENE_PATH)
	if scene == null:
		fail("failed to load %s" % C1A_SCENE_PATH)
		return

	var start_node: Node3D = scene.get_node_or_null("Start") as Node3D
	var end_node: Node3D = scene.get_node_or_null("End") as Node3D
	if start_node == null or end_node == null:
		fail("C1A missing Start or End Marker3D")
		_cleanup_node(tree, scene)
		return

	var path_pts: Array[Vector3] = _collect_path_points(scene, start_node, end_node)
	var walk_m: float = _polyline_length(path_pts)
	var run_speed: float = Tune.data.player_run_speed
	var walk_s: float = walk_m / run_speed
	if walk_m < MIN_PATH_METERS:
		fail("C1A path length %.1f m is too short for a 20 s ridge walk" % walk_m)
	if walk_s >= MAX_WALK_SECONDS:
		fail("C1A walk %.2f s (%.1f m at %.1f m/s) exceeds %.0f s limit" % [walk_s, walk_m, run_speed, MAX_WALK_SECONDS])

	# Verify solid floor under Start, all waypoints, and End, plus unobstructed path.
	_check_floor_and_clearance(scene, path_pts, "C1A")

	# Verify 3 m one-way drop onto the cistern rim (cannot jump back up at 1.6 m jump height).
	var drop_m: float = start_node.global_position.y - end_node.global_position.y
	if drop_m < 2.9:
		fail("C1A end drop is %.2f m, expected >= 3.0 m one-way drop" % drop_m)
	if drop_m <= Tune.data.player_jump_height_m:
		fail("C1A drop %.2f m is not one-way above player_jump_height_m (%.2f m)" % [drop_m, Tune.data.player_jump_height_m])

	# Verify required beats exist: wreck silhouette, overturned buggy with supplies strewn AWAY from wreck (+Z), static scrap crate.
	var wreck: Node3D = scene.get_node_or_null("Geometry/VistaBackdrop/WreckSilhouette") as Node3D
	var buggy: Node3D = scene.get_node_or_null("Geometry/Story_OverturnedBuggy") as Node3D
	var supplies: Node3D = scene.get_node_or_null("Geometry/Story_OverturnedBuggy/StrewnSuppliesAwayFromWreck") as Node3D
	var crate: Node3D = scene.get_node_or_null("Geometry/Prop_ScrapCrate") as Node3D
	if wreck == null:
		fail("C1A missing WreckSilhouette")
	if buggy == null or supplies == null or supplies.get_child_count() < 4:
		fail("C1A missing Story_OverturnedBuggy or strewn supplies")
	elif wreck != null:
		# Wreck sits north (-Z); supplies strewn AWAY from wreck must sit south (+Z) of the buggy hull.
		var away_dir: float = signf(buggy.global_position.z - wreck.global_position.z)
		var away_count: int = 0
		for item: Node in supplies.get_children():
			if item is Node3D:
				var dz: float = (item as Node3D).global_position.z - buggy.global_position.z
				if dz * away_dir > 0.5:
					away_count += 1
		if away_count < 4:
			fail("C1A strewn supplies should trail away from the wreck (found %d)" % away_count)
	if crate == null:
		fail("C1A missing static Prop_ScrapCrate")
	elif crate.get_script() != null:
		fail("C1A Prop_ScrapCrate must be a static prop with no script logic")

	_check_connector_purity(scene, "C1A")
	_cleanup_node(tree, scene)


func test_c1b_siphon_culvert_loads_walk_time_and_teasers() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree, C1B_SCENE_PATH)
	if scene == null:
		fail("failed to load %s" % C1B_SCENE_PATH)
		return

	var start_node: Node3D = scene.get_node_or_null("Start") as Node3D
	var end_node: Node3D = scene.get_node_or_null("End") as Node3D
	if start_node == null or end_node == null:
		fail("C1B missing Start or End Marker3D")
		_cleanup_node(tree, scene)
		return

	var path_pts: Array[Vector3] = _collect_path_points(scene, start_node, end_node)
	var walk_m: float = _polyline_length(path_pts)
	var run_speed: float = Tune.data.player_run_speed
	var walk_s: float = walk_m / run_speed
	if walk_m < MIN_PATH_METERS:
		fail("C1B path length %.1f m is too short for a 25 s tunnel walk" % walk_m)
	if walk_s >= MAX_WALK_SECONDS:
		fail("C1B walk %.2f s (%.1f m at %.1f m/s) exceeds %.0f s limit" % [walk_s, walk_m, run_speed, MAX_WALK_SECONDS])

	_check_floor_and_clearance(scene, path_pts, "C1B")

	# Verify severed black power cable, closer wreck silhouette, skylight chamber, and survey ledge exist.
	var cable: Node3D = scene.get_node_or_null("Geometry/SeveredPowerCable") as Node3D
	var wreck: Node3D = scene.get_node_or_null("Geometry/WreckSilhouetteCloser") as Node3D
	var skylight: Node3D = scene.get_node_or_null("Geometry/Section3_SkylightChamber") as Node3D
	var survey_ledge: Node3D = scene.get_node_or_null("Geometry/Section6_ExitSurveyLedge") as Node3D
	if cable == null or cable.get_child_count() < 5:
		fail("C1B missing SeveredPowerCable segments")
	if wreck == null:
		fail("C1B missing WreckSilhouetteCloser")
	if skylight == null:
		fail("C1B missing Section3_SkylightChamber")
	if survey_ledge == null:
		fail("C1B missing Section6_ExitSurveyLedge")

	# Verify Secret Teaser 1: iron grapple ring ~10 m up in recessed alcove, unreachable & disabled in L1.
	var ring: Node3D = scene.get_node_or_null("Geometry/Section3_SkylightChamber/SecretTeaser_GrappleRingAlcove/IronGrappleRing") as Node3D
	if ring == null:
		fail("C1B missing IronGrappleRing teaser")
	elif ring.global_position.y < 9.5:
		fail("C1B IronGrappleRing height %.2f m is below 10 m unreachable alcove spec" % ring.global_position.y)

	# Verify Secret Teaser 2: cracked bulkhead leaking dust is solid (unreachable without satchel).
	var bulkhead_slab: Node3D = scene.get_node_or_null("Geometry/Section5_LowerCulvert/SecretTeaser_CrackedBulkhead/BulkheadSlab") as Node3D
	if bulkhead_slab == null:
		fail("C1B missing SecretTeaser_CrackedBulkhead/BulkheadSlab")
	else:
		var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
		var ray_from := Vector3(-1.5, 1.5, bulkhead_slab.global_position.z)
		var ray_to := Vector3(-5.5, 1.5, bulkhead_slab.global_position.z)
		var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(ray_from, ray_to))
		if hit.is_empty():
			fail("C1B cracked bulkhead did not block passage (must be sealed/unreachable in L1)")

	_check_connector_purity(scene, "C1B")
	_cleanup_node(tree, scene)


func _collect_path_points(scene: Node3D, start_node: Node3D, end_node: Node3D) -> Array[Vector3]:
	var pts: Array[Vector3] = [start_node.global_position]
	var container: Node = scene.get_node_or_null("PathWaypoints")
	if container != null:
		for child: Node in container.get_children():
			if child is Node3D:
				pts.append((child as Node3D).global_position)
	pts.append(end_node.global_position)
	return pts


func _polyline_length(pts: Array[Vector3]) -> float:
	var total: float = 0.0
	for i: int in range(pts.size() - 1):
		total += pts[i].distance_to(pts[i + 1])
	return total


func _check_floor_and_clearance(scene: Node3D, pts: Array[Vector3], label: String) -> void:
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for i: int in range(pts.size()):
		var p: Vector3 = pts[i]
		var down_q := PhysicsRayQueryParameters3D.create(p + Vector3(0.0, 1.2, 0.0), p + Vector3(0.0, -1.5, 0.0))
		var hit: Dictionary = space.intersect_ray(down_q)
		if hit.is_empty():
			fail("%s waypoint %d at %s has no walkable floor collision underneath" % [label, i, str(p)])
	for i: int in range(pts.size() - 1):
		var a: Vector3 = pts[i] + Vector3(0.0, 1.4, 0.0)
		var b: Vector3 = pts[i + 1] + Vector3(0.0, 1.4, 0.0)
		# For a downward drop segment, cast horizontally at the upper elevation to verify clear drop lip.
		if b.y < a.y - 0.5:
			b.y = a.y
		var seg_q := PhysicsRayQueryParameters3D.create(a, b)
		var seg_hit: Dictionary = space.intersect_ray(seg_q)
		if not seg_hit.is_empty():
			fail("%s path segment %d->%d blocked at %s" % [label, i, i + 1, str(seg_hit["position"])])


func _check_connector_purity(scene: Node3D, label: String) -> void:
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		for child: Node in cur.get_children():
			stack.append(child)
		if cur.is_in_group(GRAPPLE_GROUP):
			if bool(cur.get("enabled")):
				fail("%s contains an enabled GrapplePoint (%s); L1 connectors must not expose active acid-green grapple points" % [label, cur.name])
		if cur.get_script() != null:
			var spath: String = String((cur.get_script() as Script).resource_path)
			if spath.contains("/enemies/") or spath.contains("arena.gd") or spath.contains("arena_door.gd"):
				fail("%s connector must have no enemies or arena locks (found %s)" % [label, spath])
		if cur is Light3D:
			var lc: Color = (cur as Light3D).light_color
			if _is_near_reserved_color(lc):
				fail("%s light %s uses reserved gameplay colour %s" % [label, cur.name, str(lc)])


func _is_near_reserved_color(c: Color) -> bool:
	for r: Color in RESERVED_COLORS:
		var dist: float = Vector3(c.r - r.r, c.g - r.g, c.b - r.b).length()
		if dist < 0.22:
			return true
	return false


func _load_scene(tree: SceneTree, path: String) -> Node3D:
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	for i: int in range(4):
		await tree.physics_frame
	return inst


func _cleanup_node(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()
