extends RefCounted

const C2A := "res://levels/level2/l2_c2a_riggers_gap.tscn"
const C2B := "res://levels/level2/l2_c2b_cable_catwalk.tscn"
const GRAPPLE_RANGE_M := 25.0
const MAX_WALK_SECONDS := 25.0
const MIN_WALK_SECONDS := 20.0
## Reserved gameplay colours (kb/art-bible.md): never used for wayfinding lights or glowing exits.
const RESERVED: Array[Color] = [
	Color(1.0, 0.698, 0.1216), Color(0.2118, 0.9412, 1.0), Color(1.0, 0.1765, 0.2275), Color(0.6157, 1.0, 0.2902),
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_c2a_riggers_gap() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, C2A)
	if scene == null:
		fail("failed to load C2A")
		return
	_check_common(scene, "C2A")
	var hook1: Node3D = scene.get_node_or_null("GrapplePoints/Hook1") as Node3D
	var hook2: Node3D = scene.get_node_or_null("GrapplePoints/Hook2") as Node3D
	if hook1 == null or hook2 == null:
		fail("C2A needs Hook1 and Hook2")
	else:
		var lip_z: float = -114.0
		var d1: float = absf(hook1.global_position.z - lip_z)
		var d2: float = absf(hook2.global_position.z - hook1.global_position.z)
		if absf(d1 - 16.0) > 0.5 or absf(d2 - 18.0) > 0.5:
			fail("C2A hook spacing %.1f / %.1f m, expected 16 / 18" % [d1, d2])
	# Missed swing: a capsule at the trench bottom must be able to walk back out (forgiving ramp).
	if not _capsule_walks_to(scene, Vector3(7, -10.0, -118.0), Vector3(7, 0, -156), 0.0, 2.0):
		fail("C2A capsule at the trench bottom cannot walk out via MissRamp")
	if not (scene is L2C2ARiggersGap):
		fail("C2A root is not L2C2ARiggersGap")
	else:
		# A player present when the gap loads starts without the grapple; touching the pickup grants it.
		var player: Node3D = load("res://player/player.tscn").instantiate() as Node3D
		player.add_to_group(&"player")
		var gap: Node3D = (load(C2A) as PackedScene).instantiate() as Node3D
		tree.root.add_child(player)
		tree.root.add_child(gap)
		await tree.physics_frame
		var unlocks: ToolUnlocks = player.get_node_or_null(^"ToolUnlocks") as ToolUnlocks
		var pickup: ToolPickup = gap.get_node_or_null(^"GrapplePickup") as ToolPickup
		if unlocks == null or pickup == null:
			fail("C2A needs a player ToolUnlocks and a ToolPickup GrapplePickup")
		else:
			if pickup.tool != &"grapple":
				fail("C2A GrapplePickup tool is %s, expected grapple" % pickup.tool)
			if unlocks.is_unlocked(&"grapple"):
				fail("C2A grapple must start locked")
			# The pickup polls overlaps, so stand the player inside it.
			player.global_position = pickup.global_position + Vector3(0, 0.7, 0)
			for i: int in range(10):
				await tree.physics_frame
			if not unlocks.is_unlocked(&"grapple"):
				fail("C2A touching the pickup did not unlock the grapple")
		_free(tree, gap)
		_free(tree, player)
	_free(tree, scene)


func test_c2b_cable_catwalk() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, C2B)
	if scene == null:
		fail("failed to load C2B")
		return
	_check_common(scene, "C2B")
	for n: String in ["SkillTerminal", "SmashableAltar", "A2Frame", "Geometry/Crane/DeadCraneArm"]:
		if scene.get_node_or_null(n) == null:
			fail("C2B missing %s" % n)
	var term: Node3D = scene.get_node_or_null("SkillTerminal") as Node3D
	if term != null and term.global_position.y < 14.0:
		fail("C2B SkillTerminal is not on the catwalk")
	# The catwalk is reachable only by grapple: no walkable route up from the yard.
	if _capsule_walks_to(scene, Vector3(0, 0, -5), Vector3(0, 15.0, -160), 15.0, 3.0):
		fail("C2B catwalk must not be reachable on foot from the yard")
	_free(tree, scene)


func _check_common(scene: Node3D, label: String) -> void:
	var start: Node3D = scene.get_node_or_null("Start") as Node3D
	var end: Node3D = scene.get_node_or_null("End") as Node3D
	if start == null or end == null:
		fail("%s missing Start/End" % label)
		return
	var wps: Array[Vector3] = [start.global_position]
	for c: Node in scene.get_node("PathWaypoints").get_children():
		wps.append((c as Node3D).global_position)
	wps.append(end.global_position)
	var len_m: float = 0.0
	for i: int in range(wps.size() - 1):
		len_m += wps[i].distance_to(wps[i + 1])
	var secs: float = len_m / Tune.data.player_run_speed
	if secs > MAX_WALK_SECONDS or secs < MIN_WALK_SECONDS:
		fail("%s walk %.1f s (%.0f m) outside %.0f-%.0f s" % [label, secs, len_m, MIN_WALK_SECONDS, MAX_WALK_SECONDS])
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for p: Vector3 in wps:
		var q := PhysicsRayQueryParameters3D.create(p + Vector3(0, 1.2, 0), p + Vector3(0, -1.5, 0))
		if space.intersect_ray(q).is_empty():
			fail("%s no floor under waypoint %s" % [label, str(p)])
	_check_contained(scene, wps, label)
	_check_grapple_reach(scene, label)
	_check_colours(scene, label)


## A capsule walking from Start and every waypoint in 8 directions never leaves the level.
func _check_contained(scene: Node3D, starts: Array[Vector3], label: String) -> void:
	var body: CharacterBody3D = _make_capsule(scene)
	for s: Vector3 in starts:
		for k: int in range(8):
			var dir := Vector3(sin(k * TAU / 8.0), 0, cos(k * TAU / 8.0))
			body.global_position = s + Vector3(0, 0.95, 0)
			for step: int in range(600):
				_step(body, dir * 30.0)
			var p: Vector3 = body.global_position
			if absf(p.x) > 16.0 or p.z > 7.0 or p.z < -240.0 or p.y < -14.0 or p.y > 40.0:
				fail("%s capsule left the level from %s heading %d: ended at %s" % [label, str(s), k, str(p)])
	scene.remove_child(body)
	body.free()


func _check_grapple_reach(scene: Node3D, label: String) -> void:
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var ground: Array[Vector3] = []
	var x: float = -14.0
	while x <= 14.0:
		var z: float = 4.0
		while z >= -214.0:
			var q := PhysicsRayQueryParameters3D.create(Vector3(x, 40, z), Vector3(x, -20, z))
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.7:
				ground.append(hit["position"])
			z -= 2.0
		x += 2.0
	var hooks: Array[Node] = []
	for n: Node in scene.get_tree().get_nodes_in_group(&"grapple_point"):
		if scene.is_ancestor_of(n):
			hooks.append(n)
	if hooks.is_empty():
		fail("%s has no GrapplePoints" % label)
	for h: Node in hooks:
		var hp: Vector3 = (h as Node3D).global_position
		var ok: bool = false
		for g: Vector3 in ground:
			var eye: Vector3 = g + Vector3(0, 1.6, 0)
			if eye.distance_to(hp) > GRAPPLE_RANGE_M:
				continue
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, hp)).is_empty():
				ok = true
				break
		if not ok:
			fail("%s %s has no walkable ground within %.0f m with line of sight" % [label, h.name, GRAPPLE_RANGE_M])


func _check_colours(scene: Node3D, label: String) -> void:
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is Light3D and _reserved((n as Light3D).light_color):
			fail("%s light %s uses a reserved colour" % [label, n.name])
		if n is CSGShape3D:
			var m: Material = (n as CSGShape3D).material
			if m is StandardMaterial3D:
				var sm := m as StandardMaterial3D
				if _reserved(sm.albedo_color) or (sm.emission_enabled and _reserved(sm.emission)):
					fail("%s material on %s uses a reserved colour" % [label, n.name])


func _reserved(c: Color) -> bool:
	for r: Color in RESERVED:
		if Vector3(c.r - r.r, c.g - r.g, c.b - r.b).length() < 0.22:
			return true
	return false


func _make_capsule(scene: Node3D) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	shape.shape = cap
	body.add_child(shape)
	scene.add_child(body)
	return body


func _step(body: CharacterBody3D, velocity: Vector3) -> void:
	body.velocity = velocity + Vector3(0, -9.0, 0)
	body.move_and_slide()


## True if a capsule starting at `from` walks to within `radius` (horizontally) of `target`, ending at floor height `ty`.
func _capsule_walks_to(scene: Node3D, from: Vector3, target: Vector3, ty: float, radius: float) -> bool:
	var body: CharacterBody3D = _make_capsule(scene)
	body.global_position = from + Vector3(0, 0.95, 0)
	var ok: bool = false
	for step: int in range(1200):
		var flat: Vector3 = target - body.global_position
		flat.y = 0.0
		if flat.length() < radius:
			ok = absf(body.global_position.y - 0.95 - ty) < 2.5
			break
		_step(body, flat.normalized() * 10.5)
	scene.remove_child(body)
	body.free()
	return ok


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
	tree.root.remove_child(node)
	node.free()
