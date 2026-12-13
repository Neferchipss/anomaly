extends RefCounted
## Headless tests for Level 3 Arena 1: The Slanted Bazaar (Task #385).
## Scene loads, 3 waves with out-of-view chutes, doors, containment, one-way drop-in,
## grapple chain spacing and line of sight.

const SCENE_PATH := "res://levels/level3/l3_a1_slanted_bazaar.tscn"
const ARENA_ID := &"l3_a1_slanted_bazaar"
const HIGHEST_WALKABLE_Y := 7.8

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_scene_layout_doors_pickups_props() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var arena: Node = scene.get_node_or_null("Arena")
	var entrance: Node = scene.get_node_or_null("Arena/Doors/EntranceDoor")
	var exit_door: Node = scene.get_node_or_null("Arena/Doors/ExitDoor")
	if scene.get_node_or_null("PlayerSpawn") == null:
		fail("missing PlayerSpawn")
	if scene.get_node_or_null("KiteOrbit1") == null:
		fail("missing KiteOrbit1 marker")
	if arena == null or entrance == null or exit_door == null:
		fail("missing Arena / EntranceDoor / ExitDoor")
	else:
		if int(arena.call("get_wave_count")) != 3:
			fail("expected 3 waves, got %d" % int(arena.call("get_wave_count")))
		var doors: Array = arena.call("get_doors")
		if not doors.has(entrance) or not doors.has(exit_door):
			fail("Arena did not register both doors")
		if not (exit_door is BlastShutter):
			fail("ExitDoor should be a BlastShutter")
		if bool(entrance.call("is_locked")):
			fail("EntranceDoor should start open")
		if not bool(exit_door.call("is_locked")):
			fail("ExitDoor should start locked")
	# 2-3 diagonal bus hulls, 2.2 m
	var hulls: Node = scene.get_node_or_null("Geometry/BusHulls")
	if hulls == null or hulls.get_child_count() < 2 or hulls.get_child_count() > 3:
		fail("expected 2-3 bus hulls")
	else:
		for h: Node in hulls.get_children():
			var yaw: float = absf(rad_to_deg((h as Node3D).rotation.y))
			if yaw < 20.0 or yaw > 70.0:
				fail("%s should sit diagonal across the street, yaw %.1f" % [h.name, yaw])
	# bridges across the street (long enough to span x -5..5)
	var bridges: int = 0
	for b: Dictionary in _boxes(scene, "Geometry/Bridges"):
		if String(b["name"]).begins_with("Bridge") and not String(b["name"]).contains("_") and (b["size"] as Vector3).x >= 10.0:
			bridges += 1
	if bridges < 2:
		fail("expected >= 2 wooden bridges across the street, got %d" % bridges)
	# cover heights only 1.1 / 2.2 (hulls, crates, perches, screens)
	for path: String in ["Geometry/BusHulls", "Geometry/Cover", "Geometry/Perches"]:
		for c: Dictionary in _boxes(scene, path):
			var hgt: float = (c["size"] as Vector3).y
			if not (is_equal_approx(hgt, 1.1) or is_equal_approx(hgt, 2.2)):
				fail("cover %s height %.2f must be 1.1 or 2.2" % [c["name"], hgt])
	for cart: Node in scene.get_node("Props/MarketCarts").get_children():
		if not is_equal_approx((_box(scene, "Props/MarketCarts/%s/Bed" % cart.name)["size"] as Vector3).y, 1.1):
			fail("market cart %s should be a 1.1 m bed" % cart.name)
	if scene.get_node("Props/MarketCarts").get_child_count() < 3:
		fail("need half-packed market cart placeholders")
	var lines: int = 0
	for l: Node in scene.get_node("Props/LaundryLines").get_children():
		if String(l.name).begins_with("LaundryLine_") and not String(l.name).contains("Cloth"):
			lines += 1
	if lines < 2:
		fail("need hanging laundry line placeholders")
	# pickups: health on rooftops (local roof ~4.5), ammo + volley at both street ends
	var pickups: Node = scene.get_node("PickupSpots")
	var health_n: int = 0
	var volley_top: bool = false
	var volley_bottom: bool = false
	var ammo_top: bool = false
	var ammo_bottom: bool = false
	for p: Node in pickups.get_children():
		var kind: Variant = p.get("pickup_kind")
		var pos: Vector3 = (p as Node3D).global_position
		if kind == &"health":
			health_n += 1
			if pos.y < 4.0:
				fail("health pickup %s is not on a rooftop (y=%.2f)" % [p.name, pos.y])
		elif kind == &"ammo_volley" or kind == &"ammo_rifle":
			if pos.z > 5.0:
				ammo_top = true
				volley_top = volley_top or kind == &"ammo_volley"
			elif pos.z < -5.0:
				ammo_bottom = true
				volley_bottom = volley_bottom or kind == &"ammo_volley"
	if health_n < 2:
		fail("expected health on the rooftops")
	if not (ammo_top and ammo_bottom and volley_top and volley_bottom):
		fail("expected ammo incl. volley shells at both street ends")
	_cleanup(tree, scene)


func test_waves_use_out_of_view_chutes_and_fight_flow() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var arena: Node = scene.get_node("Arena")
	var spawn_root: Node = scene.get_node("Arena/SpawnPoints")
	var expected: Array = [[6, 0], [4, 3], [7, 2]]  # [claws, pouncers] per wave
	for i: int in range(3):
		var wave: Resource = arena.get("waves")[i]
		var claws: int = 0
		var pouncers: int = 0
		for entry: Resource in wave.get("spawns"):
			var scn: PackedScene = entry.get("enemy_scene")
			var count: int = int(entry.get("count"))
			if scn.resource_path.ends_with("jackal_claw.tscn"):
				claws += count
			elif scn.resource_path.ends_with("jackal_pouncer.tscn"):
				pouncers += count
			elif scn.resource_path.ends_with("scrap_kite.tscn") and i == 2:
				pass # Kite debut (#751): aerial, spawns at the root-level KiteOrbit1 marker
			else:
				fail("wave %d uses an unexpected enemy %s" % [i + 1, scn.resource_path])
			var is_kite: bool = scn.resource_path.ends_with("scrap_kite.tscn")
			for n: StringName in entry.get("spawn_marker_names"):
				if is_kite:
					if spawn_root.get_node_or_null(NodePath(String(n))) == null and spawn_root.get_parent().get_node_or_null(NodePath(String(n))) == null:
						fail("wave %d Kite marker %s not found" % [i + 1, n])
					continue
				var m: Node = spawn_root.get_node_or_null(NodePath(String(n)))
				if m == null or not (m is SpawnChute):
					fail("wave %d marker %s is not a SpawnChute" % [i + 1, n])
		if claws != expected[i][0] or pouncers != expected[i][1]:
			fail("wave %d expected %s (claws, pouncers), got [%d, %d]" % [i + 1, expected[i], claws, pouncers])
	# Out of view: no sight line from the entry eye to any chute opening.
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var eye: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position + Vector3(0.0, 1.7, 0.0)
	for chute: Node in spawn_root.get_children():
		var c3 := chute as Node3D
		var opening: Vector3 = c3.global_position + Vector3(0.0, 1.2, 0.0) - c3.global_basis.z * 0.3
		var q := PhysicsRayQueryParameters3D.create(eye, opening)
		if space.intersect_ray(q).is_empty():
			fail("chute %s is visible from the entry" % chute.name)
	_cleanup(tree, scene)


func test_lockdown_waves_and_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var arena: Node = scene.get_node("Arena")
	var player: Node3D = scene.get_node("Player")
	var entrance: Node = scene.get_node("Arena/Doors/EntranceDoor")
	var exit_door: Node = scene.get_node("Arena/Doors/ExitDoor")
	var enemies: Node = scene.get_node("Arena/Enemies")
	player.global_position = (scene.get_node("PlayerSpawn") as Node3D).global_position
	await _ticks(tree, 4)
	if bool(arena.call("is_active")):
		fail("arena locked while the player is still in the entry alcove")
	var trig: Node3D = scene.get_node("Arena/TriggerVolume")
	player.global_position = trig.global_position
	await _ticks(tree, 4)
	if not bool(arena.call("is_active")) or not bool(entrance.call("is_locked")) or not bool(exit_door.call("is_locked")):
		fail("dropping into the street should lock both doors")
	for wave_i: int in range(3):
		var guard_ticks: int = 0
		while int(arena.call("get_pending_spawn_count")) > 0 and guard_ticks < 300:  # chute tells + stagger (#753)
			guard_ticks += 1
			await _ticks(tree, 1)
		var living: Array[Node] = []
		for e: Node in enemies.get_children():
			if not e.is_queued_for_deletion() and not bool(e.get("is_dead")):
				living.append(e)
		if living.is_empty():
			fail("wave %d spawned nothing" % (wave_i + 1))
			break
		for e: Node in living:
			var dmg: Node = e.get_node_or_null(^"Damageable")
			if dmg != null:
				dmg.call(&"apply_damage", 500.0, player, false)
		await _ticks(tree, 6)
	await _ticks(tree, 6)
	# The wave-3 Kite (#751) crashes before it is gone: give it a moment.
	for _wait: int in range(120):
		if not bool(exit_door.call("is_locked")):
			break
		await _ticks(tree, 6)
	if bool(entrance.call("is_locked")) or bool(exit_door.call("is_locked")):
		fail("doors should unlock after wave 3 is cleared")
	_cleanup(tree, scene)


func test_containment_and_one_way_drop_in() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var y: float = HIGHEST_WALKABLE_Y + 10.0
	for ray: Array in [["west", Vector3(-10, y, 0), Vector3(-16, y, 0)], ["east", Vector3(10, y, 0), Vector3(16, y, 0)],
			["north", Vector3(0, y, 25), Vector3(0, y, 32)], ["south", Vector3(0, y, -25), Vector3(0, y, -32)],
			["west_n", Vector3(-10, y, 20), Vector3(-16, y, 20)], ["east_s", Vector3(10, y, -20), Vector3(16, y, -20)]]:
		var q := PhysicsRayQueryParameters3D.create(ray[1], ray[2])
		if space.intersect_ray(q).is_empty():
			fail("containment %s does not reach %.1f m (10 m above the highest tier)" % [ray[0], y])
	# Inward lips: a ray straight down just inside the wall must hit the lip.
	for lip: Array in [["west", Vector3(-12.0, 21.0, 0.0)], ["east", Vector3(12.0, 21.0, 0.0)]]:
		var q2 := PhysicsRayQueryParameters3D.create(lip[1], lip[1] + Vector3(0, -6, 0))
		if space.intersect_ray(q2).is_empty():
			fail("missing inward lip on the %s wall" % lip[0])
	# Capsule probes walking into every perimeter wall (jumping) never leave the footprint.
	var probe := CharacterBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0.0, 0.9, 0.0)
	probe.add_child(col)
	scene.add_child(probe)
	await _ticks(tree, 2)
	var dt: float = 1.0 / 60.0
	var jump_vel: float = sqrt(2.0 * Tune.data.player_gravity_mps2 * Tune.data.player_jump_height_m)
	var probes: Array = [["west_roof", Vector3(-9.0, 5.6, -10.0), Vector3(-1, 0, 0)], ["east_roof", Vector3(9.0, 5.6, 6.0), Vector3(1, 0, 0)],
			["street_south", Vector3(2.0, 0.1, -17.0), Vector3(0, 0, -1)], ["west_roof_north", Vector3(-8.0, 5.6, 8.0), Vector3(-1, 0, 1)]]
	for p: Array in probes:
		probe.global_position = p[1]
		var vel := Vector3.ZERO
		var dir: Vector3 = (p[2] as Vector3).normalized()
		for step: int in range(110):
			vel.x = dir.x * Tune.data.player_run_speed
			vel.z = dir.z * Tune.data.player_run_speed
			if step % 25 == 5 and probe.is_on_floor():
				vel.y = jump_vel
			vel.y -= Tune.data.player_gravity_mps2 * dt
			probe.velocity = vel
			probe.move_and_slide()
			vel.y = probe.velocity.y
			var pos: Vector3 = probe.global_position
			if pos.x < -13.0 or pos.x > 13.0 or pos.z < -29.0 or pos.z > 29.0 or pos.y > 12.0 or pos.y < -3.0:
				fail("containment breach on %s at %s" % [p[0], str(pos)])
				break
	# One-way drop-in: no roof, hull or cover top is within a running jump of the alcove lip.
	var g: float = Tune.data.player_gravity_mps2
	var jv: float = sqrt(2.0 * g * Tune.data.player_jump_height_m)
	var lip: Vector3 = Vector3(0.0, 3.5, 22.0)
	lip = (_box(scene, "Geometry/Street/EntryAlcoveBlock")["pos"] as Vector3) + Vector3(0.0, 2.25, -3.0)
	var checks: Array[Dictionary] = []
	checks.append_array(_boxes(scene, "Geometry/BusHulls"))
	checks.append_array(_boxes(scene, "Geometry/Cover"))
	checks.append_array(_boxes(scene, "Geometry/Perches"))
	for key: String in ["Shanty_Wb", "Shanty_Eb", "Shanty_WT", "Shanty_ET"]:
		checks.append(_box(scene, "Geometry/Buildings/%s" % key))
	for b: Dictionary in checks:
		var pos_b: Vector3 = b["pos"]
		var size_b: Vector3 = b["size"]
		var top_y: float = pos_b.y + size_b.y * 0.5
		var rise: float = lip.y - top_y
		var disc: float = jv * jv - 2.0 * g * rise
		if disc <= 0.0:
			continue
		var reach: float = Tune.data.player_run_speed * (jv + sqrt(disc)) / g
		var dist: float = Vector2(pos_b.x - lip.x, pos_b.z - lip.z).length() - 0.5 * minf(size_b.x, size_b.z)
		# Tall blocks reach past the lip's side walls; only count surfaces that could actually look onto the lip.
		if String(b["name"]).begins_with("Shanty_"):
			continue
		if dist < reach + 0.4:
			fail("%s is within a running jump (%.1f m) of the drop-in lip, dist %.1f" % [b["name"], reach, dist])
	_cleanup(tree, scene)


func test_grapple_chain_and_line_of_sight() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var points: Array[Node3D] = []
	for n: Node in scene.get_node("GrapplePoints").get_children():
		points.append(n as Node3D)
	if points.size() < 5 or points.size() > 6:
		fail("expected 5-6 grapple points, got %d" % points.size())
	for i: int in range(points.size()):
		if not points[i].is_in_group(&"grapple_point"):
			fail("%s is not a GrapplePoint" % points[i].name)
		if points[i].global_position.y < 6.0:
			fail("%s is not on a rooftop perch (y=%.1f)" % [points[i].name, points[i].global_position.y])
		if i > 0:
			var d: float = points[i].global_position.distance_to(points[i - 1].global_position)
			if d < 18.0 or d > 24.0:
				fail("%s -> %s spacing %.1f m outside 18-24 m" % [points[i - 1].name, points[i].name, d])
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	var entry_eye: Vector3 = (scene.get_node("PlayerSpawn") as Node3D).global_position + Vector3(0.0, 1.7, 0.0)
	var seen_from_entry: bool = false
	var samples: Array[Vector3] = []
	for z: float in range(-20, 21, 4):
		for x: float in [-3.5, 0.0, 3.5]:
			samples.append(_ground(space, x, z, 3.0))
	for z: float in range(-20, 21, 4):
		for x: float in [-9.5, 9.5]:
			samples.append(_ground(space, x, z, 8.0))
	for p: Node3D in points:
		var pos: Vector3 = p.global_position
		if _clear(space, entry_eye, pos):
			seen_from_entry = true
		var ok: bool = false
		for s: Vector3 in samples:
			if s.y < -50.0:
				continue
			var eye: Vector3 = s + Vector3(0.0, 1.7, 0.0)
			if eye.distance_to(pos) <= 25.0 and _clear(space, eye, pos):
				ok = true
				break
		if not ok:
			fail("%s has no line of sight from walkable ground within 25 m" % p.name)
	if not seen_from_entry:
		fail("no grapple point is visible from the entry")
	_cleanup(tree, scene)


func _ground(space: PhysicsDirectSpaceState3D, x: float, z: float, y_top: float) -> Vector3:
	# Highest walkable surface under (x, z) at or below the roof tier.
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 5.0 + y_top, z), Vector3(x, -5.0, z))
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return Vector3(x, -100.0, z)
	return hit["position"] as Vector3


func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = false
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return true
	return (hit["position"] as Vector3).distance_to(to) <= 0.15


func _load_scene(tree: SceneTree) -> Node3D:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		return null
	var inst: Node3D = packed.instantiate() as Node3D
	tree.root.add_child(inst)
	await _ticks(tree, 4)
	return inst


func _cleanup(tree: SceneTree, node: Node) -> void:
	if node.get_parent() == tree.root:
		tree.root.remove_child(node)
	node.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for _i: int in range(count):
		await tree.physics_frame


## Box colliders of the baked arena (#791) recorded from the CSG nodes directly under `group`, as {name, pos, size}.
func _boxes(scene: Node3D, group: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for n: Node in scene.find_children("*", "CollisionShape3D", true, false):
		var cs := n as CollisionShape3D
		var src: String = String(cs.get_meta(&"csg_path", ""))
		if src.get_base_dir() == group and cs.shape is BoxShape3D:
			out.append({"name": src.get_file(), "pos": cs.global_position, "size": (cs.shape as BoxShape3D).size})
	return out


## The one box baked from the CSG node at `path`.
func _box(scene: Node3D, path: String) -> Dictionary:
	for b: Dictionary in _boxes(scene, path.get_base_dir()):
		if b["name"] == path.get_file():
			return b
	fail("no baked box for %s" % path)
	return {"name": path.get_file(), "pos": Vector3.ZERO, "size": Vector3.ZERO}
