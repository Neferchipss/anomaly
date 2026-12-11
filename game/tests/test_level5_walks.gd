extends RefCounted
## Level 5 walks (#446): C5A Breach Intake and C5B Spine Catwalk. Loads, walk time (18-25 s at run speed),
## walkable on foot, containment, warm-white exit light, no reserved colours, pistons never block the path,
## fuse-bank / terminal / cache stubs, the wreck-wakes trigger.

const C5A := "res://levels/level5/l5_c5a_breach_intake.tscn"
const C5B := "res://levels/level5/l5_c5b_spine_catwalk.tscn"
const PLAYER := "res://player/player.tscn"
const MAX_WALK_SECONDS := 25.0
const MIN_WALK_SECONDS := 18.0
## Reserved gameplay colours (kb/art-bible.md): never used for wayfinding lights or glowing exits.
const RESERVED: Array[Color] = [
	Color(1.0, 0.698, 0.1216), Color(0.2118, 0.9412, 1.0), Color(1.0, 0.1765, 0.2275), Color(0.6157, 1.0, 0.2902),
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_c5a_breach_intake() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, C5A)
	if scene == null:
		fail("failed to load C5A")
		return
	_check_common(scene, "C5A", Vector3(-16, -53, -295), Vector3(16, 41, 7))
	if not (scene is L5C5ABreachIntake):
		fail("C5A root is not L5C5ABreachIntake")
		_free(tree, scene)
		return
	if scene.get_node_or_null("StoryBeat_WhatTheWreckWasHarvesting") == null:
		fail("C5A missing the 'what the wreck was harvesting' story-beat marker")
	if tree.get_nodes_in_group(&"fuse_bank").size() < 6:
		fail("C5A needs >= 6 fuse-bank stubs along the descent")
	for fb: Node in tree.get_nodes_in_group(&"fuse_bank"):
		if not fb.get_meta(&"salvage_prop", false):
			fail("fuse bank %s lacks salvage_prop meta" % fb.name)
	for l: String in ["L1", "L2", "L3", "L4"]:
		var found: bool = false
		for c: Node in tree.get_nodes_in_group(&"siphon_cable"):
			if c.name.begins_with("Cable_%s_" % l):
				found = true
		if not found:
			fail("C5A missing a siphon cable from %s" % l)
	# Pistons: visible moving geometry that never gets near the walkway.
	var a: L5C5ABreachIntake = scene as L5C5ABreachIntake
	var pistons: Array[Node3D] = a.pistons()
	if pistons.size() < 8:
		fail("C5A needs >= 8 pistons, has %d" % pistons.size())
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var lows: Dictionary = {}
	var highs: Dictionary = {}
	var min_clear: float = INF
	for k: int in range(0, 68):
		a.set_time(k * 0.05)
		for p: Node3D in pistons:
			var y: float = p.global_position.y
			lows[p] = minf(float(lows.get(p, INF)), y)
			highs[p] = maxf(float(highs.get(p, -INF)), y)
			var bottom: Vector3 = p.global_position - Vector3(0, 1.5, 0)
			var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(bottom, bottom - Vector3(0, 60, 0)))
			if hit.is_empty():
				fail("piston %s has no floor under it" % p.name)
				continue
			min_clear = minf(min_clear, bottom.y - (hit["position"] as Vector3).y)
	for p: Node3D in pistons:
		if float(highs[p]) - float(lows[p]) < 2.0:
			fail("piston %s barely moves (stroke %.2f m)" % [p.name, float(highs[p]) - float(lows[p])])
	if min_clear < 8.0:
		fail("a piston comes within %.2f m of the floor (must stay >= 8 m)" % min_clear)
	if not _walk_route(scene, "C5A", 2.0):
		fail("C5A: a capsule cannot walk Start to End on foot")
	_free(tree, scene)


func test_c5b_spine_catwalk() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, C5B)
	if scene == null:
		fail("failed to load C5B")
		return
	_check_common(scene, "C5B", Vector3(-45, -36, -245), Vector3(45, 41, 8))
	if not (scene is L5C5BSpineCatwalk):
		fail("C5B root is not L5C5BSpineCatwalk")
		_free(tree, scene)
		return
	if scene.get_node_or_null("StoryBeat_TheWreckWakesUp") == null:
		fail("C5B missing the 'The Wreck Wakes Up' story-beat marker")
	if scene.get_node_or_null("BossHallEntryFrame") == null:
		fail("C5B missing BossHallEntryFrame")
	var terminal: Node = scene.get_node_or_null("SkillTerminal")
	if terminal == null or not terminal.is_in_group(&"skill_terminal") or not terminal.get_meta(&"skill_terminal", false):
		fail("C5B needs the D-005 SkillTerminal stub")
	var cache: Node = scene.get_node_or_null("SupplyCache")
	if cache == null or cache.get_child_count() < 4:
		fail("C5B needs a SupplyCache with health, ammo and satchel pickups")
	else:
		var names: String = ""
		for c: Node in cache.get_children():
			names += c.scene_file_path + " "
		for need: String in ["health_large", "ammo_rifle_pickup", "ammo_volley_pickup", "satchel_pickup"]:
			if not names.contains(need):
				fail("C5B cache lacks %s" % need)
	# The wreck wakes once, and the arches ahead move.
	var b: L5C5BSpineCatwalk = scene as L5C5BSpineCatwalk
	var count: Array[int] = [0]
	b.wreck_woke.connect(func() -> void: count[0] += 1)
	var arch: Node3D = scene.get_node("Geometry/Ribs/Arches/Arch0") as Node3D
	var rest: Vector3 = arch.position
	b.wake()
	b.wake()
	b.shudder_step(0.1)
	if count[0] != 1:
		fail("wreck_woke should fire once, fired %d" % count[0])
	if arch.position.is_equal_approx(rest):
		fail("rib arches did not shudder after the wreck woke")
	var player: CharacterBody3D = _add_player(scene, Vector3(0, 0.05, -2))
	scene.remove_child(player)
	player.free()
	if not _walk_route(scene, "C5B", 2.0):
		fail("C5B: a capsule cannot walk Start to End on foot")
	_free(tree, scene)


func _check_common(scene: Node3D, label: String, bmin: Vector3, bmax: Vector3) -> void:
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
	_check_contained(scene, wps, label, bmin, bmax)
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
func _check_contained(scene: Node3D, starts: Array[Vector3], label: String, bmin: Vector3, bmax: Vector3) -> void:
	var body: CharacterBody3D = _make_capsule(scene)
	for s: Vector3 in starts:
		for k: int in range(8):
			var dir := Vector3(sin(k * TAU / 8.0), 0, cos(k * TAU / 8.0))
			body.global_position = s + Vector3(0, 0.95, 0)
			for step: int in range(600):
				_step(body, dir * 30.0)
			var p: Vector3 = body.global_position
			if p.x < bmin.x or p.x > bmax.x or p.z < bmin.z or p.z > bmax.z or p.y < bmin.y or p.y > bmax.y:
				fail("%s capsule left the level from %s heading %d: ended at %s" % [label, str(s), k, str(p)])
	scene.remove_child(body)
	body.free()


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


func _add_player(scene: Node3D, pos: Vector3) -> CharacterBody3D:
	var player := (load(PLAYER) as PackedScene).instantiate() as CharacterBody3D
	scene.add_child(player)
	player.global_position = pos
	return player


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
	var ok: bool = _drive(body, target, ty, radius)
	scene.remove_child(body)
	body.free()
	return ok


func _drive(body: CharacterBody3D, target: Vector3, ty: float, radius: float) -> bool:
	for step: int in range(1200):
		var flat: Vector3 = target - body.global_position
		flat.y = 0.0
		if flat.length() < radius:
			return absf(body.global_position.y - 0.95 - ty) < 2.5
		_step(body, flat.normalized() * 10.5)
	return false


## One capsule walks Start, every waypoint, End in order.
func _walk_route(scene: Node3D, _label: String, radius: float) -> bool:
	var wps: Array[Vector3] = _waypoints(scene)
	var body: CharacterBody3D = _make_capsule(scene)
	body.global_position = wps[0] + Vector3(0, 0.95, 0)
	var ok: bool = true
	for i: int in range(1, wps.size()):
		if not _drive(body, wps[i], wps[i].y, radius):
			ok = false
			break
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


func _ticks(tree: SceneTree, count: int) -> void:
	for i: int in count:
		await tree.physics_frame


func _free(tree: SceneTree, node: Node) -> void:
	tree.root.remove_child(node)
	node.free()
