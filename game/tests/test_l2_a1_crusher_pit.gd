extends RefCounted
## Headless tests for Level 2 Arena 1: The Crusher Pit (Task #373).
## Scene loads, 3 waves with real Claws / Pouncers, doors, containment, grapple spacing + line of sight.

const SCENE_PATH := "res://levels/level2/l2_a1_crusher_pit.tscn"
const ARENA_ID := &"l2_a1_crusher_pit"
const CAPSULE_RADIUS_M := 0.4
const CAPSULE_HEIGHT_M := 1.8

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_layout_doors_grapples_pickups() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	if scene.get_node_or_null("PlayerSpawn") == null:
		fail("missing PlayerSpawn")
	var arena: Node = scene.get_node_or_null("Arena")
	var entrance: Node = scene.get_node_or_null("Arena/Doors/EntranceDoor")
	var exit_door: Node = scene.get_node_or_null("Arena/Doors/ExitDoor")
	if arena == null or entrance == null or exit_door == null:
		fail("missing Arena / EntranceDoor / ExitDoor")
	else:
		if not (exit_door is BlastShutter):
			fail("ExitDoor must be a BlastShutter")
		var doors: Array = arena.call("get_doors")
		if not doors.has(entrance) or not doors.has(exit_door):
			fail("Arena did not register both doors")
		if bool(entrance.call("is_locked")):
			fail("EntranceDoor should start open")
		if not bool(exit_door.call("is_locked")):
			fail("ExitDoor should start locked")
		if int(arena.call("get_wave_count")) != 3:
			fail("expected 3 waves, got %d" % int(arena.call("get_wave_count")))

	# Cover heights are only 1.1 m or 2.2 m. (#1780: the pit is baked, so sizes come from BakedCollision.)
	for nm: String in ["LowCover_N", "LowCover_S", "LowCover_W", "LowCover_E", "LowCover_NWi", "LowCover_SEi"]:
		var top: float = _box_top(scene, nm)
		if not is_equal_approx(top, 1.1):
			fail("low cover %s top %.2f, expected 1.1" % [nm, top])
	for nm: String in ["CrusherBlock_W_Cap", "CrusherBlock_E_Cap"]:
		var top2: float = _box_top(scene, nm)
		if absf(top2 - 2.2) > 0.01:
			fail("%s top %.2f, expected 2.2" % [nm, top2])

	# 4 grapple points: 18-22 m apart around the ring, each on a balcony roof, one visible from entry.
	var gps: Array[Node3D] = []
	for n: Node in tree.get_nodes_in_group(&"grapple_point"):
		if scene.is_ancestor_of(n):
			gps.append(n as Node3D)
	if gps.size() != 4:
		fail("expected 4 GrapplePoints, got %d" % gps.size())
	else:
		var order: Array[String] = ["Grapple_NW", "Grapple_NE", "Grapple_SE", "Grapple_SW"]
		for i: int in range(4):
			var a: Node3D = scene.get_node("GrapplePoints/%s" % order[i])
			var b: Node3D = scene.get_node("GrapplePoints/%s" % order[(i + 1) % 4])
			var d: float = a.global_position.distance_to(b.global_position)
			if d < 18.0 or d > 22.0:
				fail("%s -> %s spacing %.1f m outside 18-22" % [a.name, b.name, d])
		var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
		for gp: Node3D in gps:
			# lands on a balcony roof: solid just below, open above
			var down := PhysicsRayQueryParameters3D.create(gp.global_position + Vector3.UP * 1.0, gp.global_position + Vector3.DOWN * 0.5)
			var hit: Dictionary = space.intersect_ray(down)
			if hit.is_empty() or absf((hit["position"] as Vector3).y - gp.global_position.y) > 0.05:
				fail("%s does not sit on a roof surface" % gp.name)
			if gp.global_position.y < 2.5:
				fail("%s is not at balcony height" % gp.name)
			# line of sight from a walkable spot within 25 m (pit floor grid, eye height 1.7)
			var seen := false
			for gx: int in range(-14, 15, 4):
				for gz: int in range(-12, 13, 4):
					var from := Vector3(gx, 1.7, gz)
					if from.distance_to(gp.global_position) > 25.0:
						continue
					var q := PhysicsRayQueryParameters3D.create(from, gp.global_position + Vector3.UP * 0.3)
					if space.intersect_ray(q).is_empty():
						seen = true
			if not seen:
				fail("%s has no line of sight from a walkable spot within 25 m" % gp.name)
		# visible from the entry (drop-in lip)
		var eye: Vector3 = scene.get_node("PlayerSpawn").global_position + Vector3(0, 1.7, -2.5)
		var any_visible := false
		for gp2: Node3D in gps:
			var q2 := PhysicsRayQueryParameters3D.create(eye, gp2.global_position + Vector3.UP * 0.3)
			if space.intersect_ray(q2).is_empty():
				any_visible = true
		if not any_visible:
			fail("no GrapplePoint visible from the entry")

	# Health on rim + top balcony; ammo on 2 balconies.
	var health_rim := 0
	var health_top := 0
	var ammo_balcony := 0
	for p: Node in scene.get_node("PickupSpots").get_children():
		var y: float = (p as Node3D).global_position.y
		var kind: Variant = p.get("pickup_kind")
		if kind == &"health":
			if y < 0.5:
				health_rim += 1
			elif y > 5.0:
				health_top += 1
		elif kind == &"ammo_rifle" and y > 2.5:
			ammo_balcony += 1
	if health_rim < 1 or health_top < 1:
		fail("need health on the outer rim and the top balcony (rim %d, top %d)" % [health_rim, health_top])
	if ammo_balcony != 2:
		fail("expected 2 balcony ammo pickups, got %d" % ammo_balcony)

	_cleanup(tree, scene)


func test_waves_use_real_enemies_and_chutes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var arena: Node = scene.get_node("Arena")
	var enemies: Node = scene.get_node("Arena/Enemies")
	var player: Node3D = scene.get_node("Player")

	# Standing on the entry alcove must not trigger the lock-in.
	await _ticks(tree, 4)
	if bool(arena.call("is_active")):
		fail("arena locked while the player is still in the entry alcove")
	player.global_position = Vector3(0.0, 0.1, 10.0)
	await _ticks(tree, 4)
	if not bool(arena.call("is_active")):
		fail("drop-in did not lock the arena")

	var expect: Array = [[4, 0], [3, 2], [4, 2]]  # [claws, pouncers] per wave
	for w: int in range(3):
		var guard_ticks: int = 0
		while int(arena.call("get_pending_spawn_count")) > 0 and guard_ticks < 300:  # chute tells + stagger (#753)
			guard_ticks += 1
			await _ticks(tree, 1)
		var claws := 0
		var pouncers := 0
		var alive: Array[Node] = []
		for e: Node in enemies.get_children():
			if e.is_queued_for_deletion() or bool(e.get("is_dead")):
				continue
			alive.append(e)
			if e.is_in_group(&"jackal_claw"):
				claws += 1
			elif e.is_in_group(&"jackal_pouncer"):
				pouncers += 1
		if int(arena.call("get_current_wave")) != w + 1:
			fail("expected wave %d, got %d" % [w + 1, int(arena.call("get_current_wave"))])
		if claws < int(expect[w][0]) or pouncers != int(expect[w][1]):
			fail("wave %d expected >=%d claws and %d pouncers, got %d/%d" % [w + 1, expect[w][0], expect[w][1], claws, pouncers])
		for e: Node in alive:
			if e.is_in_group(&"jackal_pouncer"):
				var pos: Vector3 = (e as Node3D).global_position
				if pos.y < 2.5 or absf(pos.x) < 12.0:
					fail("Pouncer should spawn on a container roof by the rim, got %s" % str(pos))
		# kill everything alive this wave
		for e: Node in alive:
			var dmg: Node = e.get_node_or_null(^"Damageable")
			if dmg != null:
				dmg.call(&"apply_damage", 500.0, player, false)
		await _ticks(tree, 6)

	if bool(arena.call("is_active")):
		fail("arena should be cleared after wave 3")
	var entrance: Node = scene.get_node("Arena/Doors/EntranceDoor")
	var exit_door: Node = scene.get_node("Arena/Doors/ExitDoor")
	if bool(entrance.call("is_locked")) or bool(exit_door.call("is_locked")):
		fail("doors should unlock after wave 3")
	_cleanup(tree, scene)


func test_containment_and_one_way_entry() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	# Walls reach >= 10 m above the highest walkable tier (5.2 m) on every side.
	var rays: Array[Dictionary] = [
		{"n": "west", "from": Vector3(-14, 15.4, 0), "to": Vector3(-19, 15.4, 0)},
		{"n": "east", "from": Vector3(14, 15.4, 0), "to": Vector3(19, 15.4, 0)},
		{"n": "north", "from": Vector3(-8, 15.4, -12), "to": Vector3(-8, 15.4, -17)},
		{"n": "north_exit", "from": Vector3(0, 15.4, -12), "to": Vector3(0, 15.4, -17)},
		{"n": "south", "from": Vector3(-8, 15.4, 12), "to": Vector3(-8, 15.4, 17)},
		{"n": "south_entry", "from": Vector3(0, 15.4, 12), "to": Vector3(0, 15.4, 17)},
	]
	for r: Dictionary in rays:
		var q := PhysicsRayQueryParameters3D.create(r["from"], r["to"])
		if space.intersect_ray(q).is_empty():
			fail("containment wall ray %s missed (wall shorter than 10 m above tier 3)" % r["n"])

	# Locked arena: a capsule cannot leave through exit or entry, nor over the side walls.
	var arena: Node = scene.get_node("Arena")
	var player: CharacterBody3D = scene.get_node("Player") as CharacterBody3D
	player.global_position = Vector3(0.0, 0.1, 10.0)
	await _ticks(tree, 4)
	await _ticks(tree, ceili(Tune.data.arena_door_close_s * Engine.physics_ticks_per_second) + 6)
	player.set("input_enabled", false)
	player.global_position = Vector3(0.0, 0.1, 0.0)
	for e: Node in scene.get_node("Arena/Enemies").get_children():
		e.set("ai_enabled", false)
	var probe := CharacterBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = CAPSULE_RADIUS_M
	cap.height = CAPSULE_HEIGHT_M
	col.shape = cap
	col.position = Vector3(0, CAPSULE_HEIGHT_M * 0.5, 0)
	probe.add_child(col)
	scene.add_child(probe)
	await _ticks(tree, 2)
	var probes: Array[Dictionary] = [
		{"n": "north_exit", "s": Vector3(0, 0.05, -10.0), "d": Vector3(0, 0, -1), "jump": false},
		{"n": "south_lane", "s": Vector3(0, 0.05, 12.0), "d": Vector3(0, 0, 1), "jump": true},
		{"n": "west", "s": Vector3(-12, 0.05, 6.0), "d": Vector3(-1, 0, 0), "jump": true},
		{"n": "east", "s": Vector3(12, 0.05, -6.0), "d": Vector3(1, 0, 0), "jump": true},
	]
	var dt: float = 1.0 / 60.0
	var jump_vel: float = sqrt(2.0 * Tune.data.player_gravity_mps2 * Tune.data.player_jump_height_m)
	for p: Dictionary in probes:
		probe.global_position = p["s"]
		var vel := Vector3.ZERO
		var d: Vector3 = p["d"]
		var grounded := true
		for i: int in range(90):
			vel.x = d.x * Tune.data.player_run_speed
			vel.z = d.z * Tune.data.player_run_speed
			if bool(p["jump"]) and i % 20 == 5 and grounded:
				vel.y = jump_vel
			vel.y -= Tune.data.player_gravity_mps2 * dt
			var rem: Vector3 = vel * dt
			grounded = false
			for _s: int in range(3):
				var hit: KinematicCollision3D = probe.move_and_collide(rem)
				if hit == null:
					break
				var n: Vector3 = hit.get_normal()
				if n.y > 0.7:
					grounded = true
					if vel.y < 0.0:
						vel.y = 0.0
				rem = hit.get_remainder().slide(n)
			var pos: Vector3 = probe.global_position
			if pos.x < -17.1 or pos.x > 17.1 or pos.z < -15.1 or pos.z > 15.1:
				fail("containment breach on %s at %s" % [p["n"], str(pos)])
				break

	# One-way: the entry lip (3.5 m) is above jump height and the closed door seals it.
	if 3.5 <= Tune.data.player_jump_height_m:
		fail("entry lip must exceed jump height")
	if not bool(scene.get_node("Arena/Doors/EntranceDoor").call("is_locked")):
		fail("EntranceDoor should be shut during the fight")
	_cleanup(tree, scene)


func _box_top(scene: Node3D, nm: String) -> float:
	var cs := scene.get_node("BakedCollision/%s" % nm) as CollisionShape3D
	return cs.global_position.y + (cs.shape as BoxShape3D).size.y * 0.5


func _load_scene(tree: SceneTree) -> Node3D:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	await _ticks(tree, 4)
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	var arena: Node = node.get_node_or_null("Arena")
	if arena != null:
		arena.set("_tearing_down", true)
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()


func test_no_spawn_chute_is_visible_from_the_entry() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	await _ticks(tree, 2)
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var eye: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position + Vector3(0.0, 1.7, 0.0)
	var chutes: int = 0
	for chute: Node in scene.get_node("Arena/SpawnPoints").get_children():
		var c3 := chute as Node3D
		if c3 == null:
			continue
		chutes += 1
		var opening: Vector3 = c3.global_position + Vector3(0.0, 1.2, 0.0) - c3.global_basis.z * 0.3
		var q := PhysicsRayQueryParameters3D.create(eye, opening)
		if space.intersect_ray(q).is_empty():
			fail("chute %s is visible from the entry" % chute.name)
	if chutes == 0:
		fail("no spawn chutes found")
	_cleanup(tree, scene)


func _ticks(tree: SceneTree, count: int) -> void:
	for _i: int in range(count):
		await tree.physics_frame
