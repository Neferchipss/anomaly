extends RefCounted
## Level 3 connectors (#393): C3A Shanty Overpass (volley pickup) and C3B Blast Breach (satchel pickup,
## cracked barricade, 6.5 m balcony + side stair). Loads, walk time, tool locks, barricade, blast-jump, stair.

const PLAYER := "res://player/player.tscn"
const C3A := "res://levels/level3/l3_c3a_shanty_overpass.tscn"
const C3B := "res://levels/level3/l3_c3b_blast_breach.tscn"
const MAX_WALK_SECONDS := 25.0
const MIN_WALK_SECONDS := 20.0
## Reserved gameplay colours (kb/art-bible.md): never used for wayfinding lights or glowing exits.
const RESERVED: Array[Color] = [
	Color(1.0, 0.698, 0.1216), Color(0.2118, 0.9412, 1.0), Color(1.0, 0.1765, 0.2275), Color(0.6157, 1.0, 0.2902),
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_c3a_shanty_overpass() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, C3A)
	if scene == null:
		fail("failed to load C3A")
		return
	_check_common(scene, "C3A")
	if not (scene is L3C3AShantyOverpass):
		fail("C3A root is not L3C3AShantyOverpass")
	if scene.get_node_or_null("WreckFrame") == null:
		fail("C3A needs a WreckFrame marker (the wreck at the avenue's vanishing point)")
	var pickup: Node3D = scene.get_node_or_null("VolleyPickup") as Node3D
	if pickup == null or pickup.get(&"tool") != &"volley":
		fail("C3A needs a VolleyPickup (tool_pickup, tool = volley)")
	else:
		var player: CharacterBody3D = _add_player(scene, Vector3(0, 0.05, -2))
		var gun: Node = player.get_node(^"Camera/MultiF")
		var unlocks: Node = player.get_node(^"ToolUnlocks")
		scene.call(&"apply_entry_tools", player)
		gun.call(&"set_mode", &"volley")
		if gun.call(&"current_mode") == &"volley":
			fail("C3A: volley mode selectable before the pickup")
		if not unlocks.call(&"is_unlocked", &"grapple"):
			fail("C3A: grapple should be owned on entry")
		player.global_position = pickup.global_position
		player.velocity = Vector3.ZERO
		await _ticks(tree, 12)
		if not unlocks.call(&"is_unlocked", &"volley"):
			fail("C3A: touching the crate pickup did not unlock the volley")
		gun.call(&"set_mode", &"volley")
		if gun.call(&"current_mode") != &"volley":
			fail("C3A: volley mode not selectable after the pickup")
		scene.remove_child(player)
		player.free()
	if not _walk_route(scene, "C3A", 2.0):
		fail("C3A: a capsule cannot walk Start to End on foot")
	_free(tree, scene)


func test_c3b_blast_breach() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, C3B)
	if scene == null:
		fail("failed to load C3B")
		return
	_check_common(scene, "C3B")
	for n: String in ["SecretBillboardCatwalk", "A2Frame", "SatchelPickup", "CrackedBarricade"]:
		if scene.get_node_or_null(n) == null:
			fail("C3B missing %s" % n)
			_free(tree, scene)
			return
	# Satchel locked before / unlocked after its pickup.
	var player: CharacterBody3D = _add_player(scene, Vector3(0, 0.05, -2))
	var unlocks: Node = player.get_node(^"ToolUnlocks")
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	scene.call(&"apply_entry_tools", player)
	if unlocks.call(&"is_unlocked", &"satchel") or satchel.call(&"throw_charge"):
		fail("C3B: satchel usable before the pickup")
	var pickup: Node3D = scene.get_node("SatchelPickup") as Node3D
	player.global_position = pickup.global_position - Vector3(0, 0.7, 0)
	player.velocity = Vector3.ZERO
	await _ticks(tree, 12)
	if not unlocks.call(&"is_unlocked", &"satchel"):
		fail("C3B: touching the satchel pickup did not unlock it")
	# Barricade: a capsule cannot walk through; a far explosion and bullets do not open it.
	var barricade: L3CrackedBarricade = scene.get_node("CrackedBarricade") as L3CrackedBarricade
	if _capsule_walks_to(scene, Vector3(4, 0, -112), Vector3(4, 0, -130), 0.0, 1.0):
		fail("C3B: barricade does not block the ground route")
	Events.explosion.emit(Vector3(4.5, 0, -60), 5.0, 16.0, null)
	if barricade.is_open:
		fail("C3B: barricade opened to an explosion 60 m away")
	# Real satchel blast against it.
	player.global_position = Vector3(4.5, 0.05, -117.0)
	player.velocity = Vector3.ZERO
	await _ticks(tree, 4)
	if not satchel.call(&"throw_charge"):
		fail("C3B: could not throw the satchel at the barricade")
	else:
		var charge: Node3D = satchel.call(&"get_live_charge")
		charge.call(&"stick_at", Vector3(4.5, 1.5, -121.6), Vector3(0, 0, 1), barricade)
		await _ticks(tree, 2)
		satchel.call(&"detonate")
		await _ticks(tree, 4)
		if not barricade.is_open:
			fail("C3B: satchel blast did not open the barricade")
	scene.remove_child(player)
	player.free()
	if not _capsule_walks_to(scene, Vector3(4, 0, -112), Vector3(4, 0, -130), 0.0, 1.0):
		fail("C3B: opened barricade still blocks the ground route")
	_free(tree, scene)


func test_c3b_balcony_blast_jump_and_stair() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load(tree, C3B)
	if scene == null:
		fail("failed to load C3B")
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-10, 12, -122), Vector3(-10, -1, -122)))
	if hit.is_empty() or absf((hit["position"] as Vector3).y - 6.5) > 0.05:
		fail("C3B balcony top is not 6.5 m: %s" % str(hit.get("position")))
	if 6.5 < Tune.data.player_jump_height_m + 3.0:
		fail("balcony should be out of reach of a plain jump")
	# Scripted blast-jump: stand 0.8 m off the balcony face, satchel at the feet, hold move_left in the air.
	var player: CharacterBody3D = _add_player(scene, Vector3(-5.2, 0.05, -112))
	await _ticks(tree, 6)
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	var saved_cd: float = Tune.data.satchel_throw_cooldown_s
	Tune.data.satchel_throw_cooldown_s = 0.0
	if not satchel.call(&"throw_charge"):
		fail("blast-jump: could not throw the satchel")
	else:
		var charge: Node3D = satchel.call(&"get_live_charge")
		charge.call(&"stick_at", Vector3(player.global_position.x, 0.0, player.global_position.z), Vector3.UP, null)
		await _ticks(tree, 2)
		satchel.call(&"detonate")
		var apex: float = 0.0
		for i: int in 150:
			await _ticks(tree, 1)
			apex = maxf(apex, player.global_position.y)
			# steer toward the balcony once above its edge (a real player leans in near the apex)
			if player.global_position.y > 6.6 and not Input.is_action_pressed(&"move_left"):
				Input.action_press(&"move_left")
			if i > 20 and player.is_on_floor():
				break
		Input.action_release(&"move_left")
		var p: Vector3 = player.global_position
		if apex < 7.0 or p.y < 6.4 or p.x > -6.0:
			fail("blast-jump did not land on the balcony: apex %.2f, ended at %s" % [apex, str(p)])
	Tune.data.satchel_throw_cooldown_s = saved_cd
	Input.action_release(&"move_left")
	scene.remove_child(player)
	player.free()
	# Side stair fallback: a capsule walks from street level up onto the balcony.
	if not _capsule_walks_to(scene, Vector3(-12.5, 0, -85), Vector3(-12.5, 6.5, -112), 6.5, 2.0):
		fail("C3B: side stair does not lead up to the balcony")
	# And the whole route (stair, balcony, ramps, overlook) is walkable without a satchel.
	if not _walk_route(scene, "C3B", 2.0):
		fail("C3B: a capsule cannot walk Start to End on foot")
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
	var body: CharacterBody3D = _make_capsule(scene)
	for s: Vector3 in starts:
		for k: int in range(8):
			var dir := Vector3(sin(k * TAU / 8.0), 0, cos(k * TAU / 8.0))
			body.global_position = s + Vector3(0, 0.95, 0)
			for step: int in range(600):
				_step(body, dir * 30.0)
			var p: Vector3 = body.global_position
			if absf(p.x) > 16.0 or p.z > 7.0 or p.z < -238.0 or p.y < -1.0 or p.y > 40.0:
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
