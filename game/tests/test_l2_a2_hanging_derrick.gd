extends RefCounted
## Headless tests for Level 2 Arena 2: The Hanging Derrick (Task #384).
## Scene loads, 3 waves, doors, containment, grapple spacing + line of sight, exit hook gated on clear.

const SCENE_PATH := "res://levels/level2/l2_a2_hanging_derrick.tscn"
const ARENA_ID := &"l2_a2_hanging_derrick"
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

	# Cover heights are only 1.1 m or 2.2 m.
	for c: Node in scene.get_node("Geometry/Cover").get_children():
		var top: float = (c as CSGBox3D).global_position.y + (c as CSGBox3D).size.y * 0.5
		if absf(top - 1.1) > 0.01 and absf(top - 2.2) > 0.01:
			fail("cover %s top %.2f, expected 1.1 or 2.2" % [c.name, top])

	# KiteOrbit markers 6-12 m above the floor.
	for nm: String in ["KiteOrbit1", "KiteOrbit2"]:
		var m: Node3D = scene.get_node_or_null(nm) as Node3D
		if m == null:
			fail("missing %s" % nm)
		elif m.global_position.y < 6.0 or m.global_position.y > 12.0:
			fail("%s at y=%.1f, expected 6-12 m" % [nm, m.global_position.y])

	# 5-6 grapple points; jib tips 18-24 m apart; every hook has a partner 18-24 m away.
	var gps: Array[Node3D] = []
	for n: Node in tree.get_nodes_in_group(&"grapple_point"):
		if scene.is_ancestor_of(n):
			gps.append(n as Node3D)
	if gps.size() < 5 or gps.size() > 6:
		fail("expected 5-6 GrapplePoints, got %d" % gps.size())
	var jibs: Array[Node3D] = []
	for nm: String in ["Grapple_Jib1", "Grapple_Jib2", "Grapple_Jib3"]:
		var j: Node3D = scene.get_node_or_null("GrapplePoints/%s" % nm) as Node3D
		if j == null:
			fail("missing %s" % nm)
		else:
			jibs.append(j)
	for i: int in range(jibs.size()):
		var d: float = jibs[i].global_position.distance_to(jibs[(i + 1) % jibs.size()].global_position)
		if d < 18.0 or d > 24.0:
			fail("%s -> next jib spacing %.1f m outside 18-24" % [jibs[i].name, d])
	for a: Node3D in gps:
		if not bool(a.get("enabled")):
			continue  # the disabled exit hook is not a hook until the clear; test_arena_hook_rules.gd owns the rule
		var has_partner := false
		for b: Node3D in gps:
			if a == b or not bool(b.get("enabled")):
				continue
			var dd: float = a.global_position.distance_to(b.global_position)
			if dd >= 18.0 and dd <= 24.0:
				has_partner = true
		if not has_partner:
			fail("%s has no other hook 18-24 m away" % a.name)

	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for gp: Node3D in gps:
		var seen := false
		for gx: int in range(-16, 17, 4):
			for gz: int in range(-14, 15, 4):
				var from := Vector3(gx, 1.7, gz)
				if from.distance_to(gp.global_position) > 25.0:
					continue
				var q := PhysicsRayQueryParameters3D.create(from, gp.global_position + Vector3.UP * 0.3)
				if space.intersect_ray(q).is_empty():
					seen = true
		if not seen:
			fail("%s has no line of sight from walkable ground within 25 m" % gp.name)
	var eye: Vector3 = scene.get_node("PlayerSpawn").global_position + Vector3(0, 1.7, -2.5)
	var any_visible := false
	for gp2: Node3D in gps:
		var q2 := PhysicsRayQueryParameters3D.create(eye, gp2.global_position + Vector3.UP * 0.3)
		if space.intersect_ray(q2).is_empty():
			any_visible = true
	if not any_visible:
		fail("no GrapplePoint visible from the entry")

	# Exit hook starts disabled and turns on at arena_cleared (and only for this arena).
	var exit_hook: Node = scene.get_node_or_null("GrapplePoints/Grapple_ExitGate")
	if exit_hook == null:
		fail("missing Grapple_ExitGate")
	else:
		if bool(exit_hook.get("enabled")):
			fail("exit hook must start disabled")
		Events.arena_cleared.emit(&"some_other_arena")
		if bool(exit_hook.get("enabled")):
			fail("exit hook enabled by another arena's clear")
		Events.arena_cleared.emit(ARENA_ID)
		if not bool(exit_hook.get("enabled")):
			fail("exit hook should enable on arena_cleared")

	# Health on the rim and one jib landing; ammo on two berms.
	var health_rim := 0
	var health_landing := 0
	var ammo_berm := 0
	for p: Node in scene.get_node("PickupSpots").get_children():
		var y: float = (p as Node3D).global_position.y
		var kind: Variant = p.get("pickup_kind")
		if kind == &"health":
			if y < 0.5:
				health_rim += 1
			elif y > 5.0:
				health_landing += 1
		elif kind == &"ammo_rifle" and y > 2.0:
			ammo_berm += 1
	if health_rim < 1 or health_landing < 1:
		fail("need health on the outer rim and a jib landing (rim %d, landing %d)" % [health_rim, health_landing])
	if ammo_berm != 2:
		fail("expected 2 berm ammo pickups, got %d" % ammo_berm)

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

	await _ticks(tree, 4)
	if bool(arena.call("is_active")):
		fail("arena locked while the player is still in the entry alcove")
	player.global_position = Vector3(0.0, 0.1, 13.0)
	await _ticks(tree, 4)
	if not bool(arena.call("is_active")):
		fail("drop-in did not lock the arena")

	var expect: Array = [[5, 0], [4, 2], [4, 3]]  # [claws, pouncers] per wave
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
				if pos.y < 2.0 or absf(pos.x) < 12.0:
					fail("Pouncer should spawn on a berm top by the rim, got %s" % str(pos))
		for e: Node in alive:
			var dmg: Node = e.get_node_or_null(^"Damageable")
			if dmg != null:
				dmg.call(&"apply_damage", 500.0, player, false)
		await _ticks(tree, 6)
		# #2041: a shot-down Kite counts toward the live threat until it hits the ground.
		var crash_ticks: int = 0
		while w < 2 and int(arena.call("get_current_wave")) == w + 1 and crash_ticks < 600:
			crash_ticks += 1
			await _ticks(tree, 1)

	# The Kites (#751) crash before they are gone: give them a moment.
	for _wait: int in range(120):
		if not bool(arena.call("is_active")):
			break
		await _ticks(tree, 6)
	if bool(arena.call("is_active")):
		fail("arena should be cleared after wave 3")
	var entrance: Node = scene.get_node("Arena/Doors/EntranceDoor")
	var exit_door: Node = scene.get_node("Arena/Doors/ExitDoor")
	if bool(entrance.call("is_locked")) or bool(exit_door.call("is_locked")):
		fail("doors should unlock after wave 3")
	if not bool(scene.get_node("GrapplePoints/Grapple_ExitGate").get("enabled")):
		fail("exit hook should be enabled after the arena is cleared")
	_cleanup(tree, scene)


func test_containment_and_one_way_entry() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	# Highest walkable tier is the jib landing deck top (6.0 m): walls must reach >= 16 m.
	var rays: Array[Dictionary] = [
		{"n": "west", "from": Vector3(-14, 15.8, 0), "to": Vector3(-20, 15.8, 0)},
		{"n": "east", "from": Vector3(14, 15.8, 0), "to": Vector3(20, 15.8, 0)},
		{"n": "north", "from": Vector3(-8, 15.8, -12), "to": Vector3(-8, 15.8, -19)},
		{"n": "north_exit", "from": Vector3(0, 15.8, -12), "to": Vector3(0, 15.8, -19)},
		{"n": "south", "from": Vector3(-8, 15.8, 12), "to": Vector3(-8, 15.8, 19)},
		{"n": "south_entry", "from": Vector3(0, 15.8, 12), "to": Vector3(0, 15.8, 19)},
	]
	for r: Dictionary in rays:
		var q := PhysicsRayQueryParameters3D.create(r["from"], r["to"])
		if space.intersect_ray(q).is_empty():
			fail("containment wall ray %s missed (wall lower than 10 m above the top tier)" % r["n"])

	var player: CharacterBody3D = scene.get_node("Player") as CharacterBody3D
	player.global_position = Vector3(0.0, 0.1, 13.0)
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
		{"n": "north_exit", "s": Vector3(0, 0.05, -12.0), "d": Vector3(0, 0, -1), "jump": false},
		{"n": "south_lane", "s": Vector3(3, 0.05, 12.0), "d": Vector3(0, 0, 1), "jump": true},
		{"n": "west", "s": Vector3(-12, 0.05, 13.0), "d": Vector3(-1, 0, 0), "jump": true},
		{"n": "east", "s": Vector3(12, 0.05, -13.0), "d": Vector3(1, 0, 0), "jump": true},
	]
	var dt: float = 1.0 / 60.0
	var jump_vel: float = sqrt(2.0 * Tune.data.player_gravity_mps2 * Tune.data.player_jump_height_m)
	for p: Dictionary in probes:
		probe.global_position = p["s"]
		var vel := Vector3.ZERO
		var d: Vector3 = p["d"]
		var grounded := true
		for i: int in range(120):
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
			if pos.x < -19.1 or pos.x > 19.1 or pos.z < -17.9 or pos.z > 17.9:
				fail("containment breach on %s at %s" % [p["n"], str(pos)])
				break

	if 3.5 <= Tune.data.player_jump_height_m:
		fail("entry lip must exceed jump height")
	if not bool(scene.get_node("Arena/Doors/EntranceDoor").call("is_locked")):
		fail("EntranceDoor should be shut during the fight")
	_cleanup(tree, scene)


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
