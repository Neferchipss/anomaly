extends RefCounted
## Level 4 walks (#445): C4A the Perimeter Trench and C4B the Armory Gallery. Load, containment, walk time
## (waypoint length and a measured capsule run at run speed), floor under every waypoint, warm-white exit,
## no reserved colours, story/D-005/D-006 stubs, the one-way chute.

const C4A := "res://levels/level4/l4_c4a_perimeter_trench.tscn"
const C4B := "res://levels/level4/l4_c4b_armory_gallery.tscn"
const MAX_WALK_SECONDS := 27.0
const MIN_WALK_SECONDS := 18.0
## Reserved gameplay colours (kb/art-bible.md): never used for wayfinding lights or glowing exits.
const RESERVED: Array[Color] = [
	Color(1.0, 0.698, 0.1216), Color(0.2118, 0.9412, 1.0), Color(1.0, 0.1765, 0.2275), Color(0.6157, 1.0, 0.2902),
]
## Level extents (x min, x max, z min, z max) per walk.
const BOUNDS := {
	"C4A": Rect2(-16.0, -272.0, 32.0, 280.0),
	"C4B": Rect2(-80.0, -202.0, 96.0, 210.0),
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_c4a_perimeter_trench() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, C4A)
	if scene == null:
		fail("failed to load C4A")
		return
	_check_common(scene, "C4A")
	for n: String in ["A1Frame", "WreckFrame", "StoryBeat_FailedLastStand", "PlayerSpawn"]:
		if scene.get_node_or_null(n) == null and scene.find_child(n, true, false) == null:
			fail("C4A missing %s" % n)
	if scene.find_child("Tooth_0_0", true, false) == null:
		fail("C4A needs dragon's teeth")
	if not _baked_mesh_covers(scene, "res://levels/level4/blockout/l4_c4a_perimeter_trench_blockout.tscn", "GunBarrel_0"):
		fail("C4A needs gun emplacements")
	if not _walk_route(scene, "C4A", 2.0):
		fail("C4A: a capsule cannot walk Start to End on foot")
	var secs: float = _measure_walk_seconds(scene)
	if secs < MIN_WALK_SECONDS or secs > MAX_WALK_SECONDS:
		fail("C4A measured capsule run %.1f s outside %.0f-%.0f s" % [secs, MIN_WALK_SECONDS, MAX_WALK_SECONDS])
	# A1 is entered by a drop of at least 3.5 m (arena template: one-way survey drop-in).
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var end: Vector3 = (scene.get_node("End") as Node3D).global_position
	if end.y < 3.5:
		fail("C4A End should be on a >= 3.5 m rim above A1, got y=%.2f" % end.y)
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(0, 20, -227), Vector3(0, -2, -227)))
	if hit.is_empty() or absf((hit["position"] as Vector3).y - end.y) > 0.05:
		fail("C4A gate lip is not flush with End: %s" % str(hit.get("position")))
	_free(tree, scene)


func test_c4b_armory_gallery() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, C4B)
	if scene == null:
		fail("failed to load C4B")
		return
	_check_common(scene, "C4B")
	for n: String in ["A2Frame", "WreckFrame", "SkillTerminalStub", "AmmoCrateStub_1", "AmmoCrateStub_2", "AmmoCrateStub_3",
			"StoryPlaceholder_CommandBunkerStatusBoard", "StoryBeat_FailedLastStandGallery", "GrapplePoints"]:
		if scene.find_child(n, true, false) == null:
			fail("C4B missing %s" % n)
	var hooks: Node = scene.get_node_or_null("GrapplePoints")
	if hooks == null or hooks.get_child_count() != 6:
		fail("C4B needs 6 gantry GrapplePoints for the yard preview")
	else:
		for i: int in range(5):
			var d: float = (hooks.get_child(i) as Node3D).global_position.distance_to((hooks.get_child(i + 1) as Node3D).global_position)
			if d < 17.0 or d > 25.0:
				fail("C4B gantry hook %d -> %d spacing %.1f m outside 17-25 m" % [i + 1, i + 2, d])
	if not _walk_route(scene, "C4B", 2.0):
		fail("C4B: a capsule cannot walk Start to End on foot")
	var secs: float = _measure_walk_seconds(scene)
	if secs < MIN_WALK_SECONDS or secs > MAX_WALK_SECONDS:
		fail("C4B measured capsule run %.1f s outside %.0f-%.0f s" % [secs, MIN_WALK_SECONDS, MAX_WALK_SECONDS])
	# The chute is one-way: from End a capsule cannot climb back to the gallery deck.
	var end: Vector3 = (scene.get_node("End") as Node3D).global_position
	var top: Vector3 = (scene.find_child("ExitFrame", true, false) as Node3D).global_position
	if _capsule_walks_to(scene, end, Vector3(-4.0, 7.68, -178.0), 7.68, 2.0):
		fail("C4B: the blast chute is not one-way (walked back up to the gallery)")
	if top.y < 7.0:
		fail("C4B chute hatch should sit at the gallery deck")
	# Gallery edge blocks a walk off the deck except through the chute hatch.
	if _capsule_walks_to(scene, Vector3(-6.0, 7.68, -150.0), Vector3(-30.0, 0.0, -150.0), 0.0, 3.0):
		fail("C4B: gallery fence lets a capsule walk off the deck away from the chute")
	_free(tree, scene)


func _check_common(scene: Node3D, label: String) -> void:
	var start: Node3D = scene.get_node_or_null("Start") as Node3D
	var end: Node3D = scene.get_node_or_null("End") as Node3D
	if start == null or end == null:
		fail("%s missing Start/End" % label)
		return
	var wps: Array[Vector3] = _waypoints(scene)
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
	_check_exit_light(scene, label)
	_check_colours(scene, label)


func _waypoints(scene: Node3D) -> Array[Vector3]:
	var wps: Array[Vector3] = [(scene.get_node("Start") as Node3D).global_position]
	for c: Node in scene.get_node("PathWaypoints").get_children():
		wps.append((c as Node3D).global_position)
	wps.append((scene.get_node("End") as Node3D).global_position)
	return wps


## The exit is lit by a warm-white light close to `End`.
func _check_exit_light(scene: Node3D, label: String) -> void:
	var exit_light: Light3D = scene.get_node_or_null("ExitWarm") as Light3D
	if exit_light == null:
		fail("%s missing ExitWarm light" % label)
		return
	var c: Color = exit_light.light_color
	if c.r < 0.9 or c.g < 0.88 or c.b < 0.75 or _reserved(c):
		fail("%s exit light is not warm-white: %s" % [label, str(c)])
	if exit_light.global_position.distance_to((scene.get_node("End") as Node3D).global_position) > 8.0:
		fail("%s ExitWarm is not at the exit" % label)


## A capsule walking from every waypoint in 8 directions never leaves the level.
func _check_contained(scene: Node3D, starts: Array[Vector3], label: String) -> void:
	var rect: Rect2 = BOUNDS[label]
	var body: CharacterBody3D = _make_capsule(scene)
	for s: Vector3 in starts:
		for k: int in range(8):
			var dir := Vector3(sin(k * TAU / 8.0), 0, cos(k * TAU / 8.0))
			body.global_position = s + Vector3(0, 0.95, 0)
			for step: int in range(600):
				_step(body, dir * 30.0)
			var p: Vector3 = body.global_position
			if not rect.has_point(Vector2(p.x, p.z)) or p.y < -1.0 or p.y > 40.0:
				fail("%s capsule left the level from %s heading %d: ended at %s" % [label, str(s), k, str(p)])
	scene.remove_child(body)
	body.free()


## #792: the pieces are baked, so a part without collision (a gun barrel) is no node any more, only a bit of a
## merged mesh. True when `part` of the CSG blockout sits inside the bounds of some baked mesh of `scene`.
func _baked_mesh_covers(scene: Node3D, blockout_path: String, part: String) -> bool:
	var root: Node3D = (load(blockout_path) as PackedScene).instantiate() as Node3D
	var node := root.find_child(part, true, false) as Node3D
	var found: bool = false
	if node != null:
		var xf: Transform3D = Transform3D.IDENTITY
		var cur: Node = node
		while cur != null and cur != root:
			xf = (cur as Node3D).transform * xf
			cur = cur.get_parent()
		var point: Vector3 = scene.global_transform * xf.origin
		for mi: Node in scene.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			if m.mesh != null and (m.global_transform * m.mesh.get_aabb()).grow(0.05).has_point(point):
				found = true
				break
	root.free()
	return found


func _check_colours(scene: Node3D, label: String) -> void:
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n is MeshInstance3D and (n as MeshInstance3D).mesh != null and n.name.begins_with("BakedMesh"):
			var baked_mesh: Mesh = (n as MeshInstance3D).mesh
			for s: int in baked_mesh.get_surface_count():
				var bm := baked_mesh.surface_get_material(s) as StandardMaterial3D
				if bm != null and (_reserved(bm.albedo_color) or (bm.emission_enabled and _reserved(bm.emission))):
					fail("%s baked material on %s uses a reserved colour" % [label, n.name])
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
	var ok: bool = _drive(body, target, ty, radius) >= 0
	scene.remove_child(body)
	body.free()
	return ok


## Steps toward `target`; returns the number of physics steps taken, or -1 if it never got there.
func _drive(body: CharacterBody3D, target: Vector3, ty: float, radius: float) -> int:
	for step: int in range(1500):
		var flat: Vector3 = target - body.global_position
		flat.y = 0.0
		if flat.length() < radius:
			return step if absf(body.global_position.y - 0.95 - ty) < 2.5 else -1
		_step(body, flat.normalized() * Tune.data.player_run_speed)
	return -1


## One capsule walks Start, every waypoint, End in order.
func _walk_route(scene: Node3D, _label: String, radius: float) -> bool:
	return _run_route(scene, radius) >= 0


## Measured walk time (seconds) of a capsule running Start -> End at run speed; -1 on failure.
func _measure_walk_seconds(scene: Node3D) -> float:
	var steps: int = _run_route(scene, 1.0)
	if steps < 0:
		return -1.0
	return steps * get_physics_delta()


func get_physics_delta() -> float:
	return 1.0 / float(Engine.physics_ticks_per_second)


func _run_route(scene: Node3D, radius: float) -> int:
	var wps: Array[Vector3] = _waypoints(scene)
	var body: CharacterBody3D = _make_capsule(scene)
	body.global_position = wps[0] + Vector3(0, 0.95, 0)
	var total: int = 0
	for i: int in range(1, wps.size()):
		var n: int = _drive(body, wps[i], wps[i].y, radius)
		if n < 0:
			total = -1
			break
		total += n
	scene.remove_child(body)
	body.free()
	return total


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
