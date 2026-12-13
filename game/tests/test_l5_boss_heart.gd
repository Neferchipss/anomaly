extends RefCounted
## Headless tests for the boss stage, the Heart of the Wreck (Task #448).
## Hook chain within grapple range, 4 ramps reach the gallery, entering seals the shutter,
## start_phase(2) sends a fodder wave out of the chutes, containment from floor / gallery / orbit.

const SCENE_PATH := "res://levels/level5/l5_boss_heart.tscn"
const GALLERY_Y := 6.5
const HALL_R := 29.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_layout_and_hooks() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	if not (scene.get_node_or_null("BossAnchor") is Marker3D):
		fail("missing BossAnchor Marker3D")
	elif (scene.get_node("BossAnchor") as Node3D).get_child_count() != 0:
		fail("BossAnchor must be an empty marker")
	if scene.get_node_or_null("PlayerSpawn") == null:
		fail("missing PlayerSpawn")
	var stage := scene as BossHeartStage
	if stage == null:
		fail("root is not a BossHeartStage")
		_cleanup(tree, scene)
		return
	if tree.get_first_node_in_group(&"boss_stage") != stage:
		fail("stage is not in group boss_stage (boss contract)")
	var hooks: Array[Node3D] = stage.get_grapple_hooks()
	if hooks.size() != 8:
		fail("expected 8 grapple hooks, got %d" % hooks.size())
	var rng: float = Tune.data.grapple_range_m
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for i: int in range(hooks.size()):
		var a: Node3D = hooks[i]
		var b: Node3D = hooks[(i + 1) % hooks.size()]
		if not a.is_in_group(&"grapple_point"):
			fail("%s is not a GrapplePoint" % a.name)
		if absf(a.global_position.y - 10.0) > 0.01:
			fail("%s must hang at 10 m, is %.2f" % [a.name, a.global_position.y])
		var d: float = a.global_position.distance_to(b.global_position)
		if d > rng:
			fail("%s -> %s is %.1f m, beyond grapple range %.1f" % [a.name, b.name, d, rng])
		if d < 15.0 or d > 22.0:
			fail("%s -> %s is %.1f m, want about 20 m spacing" % [a.name, b.name, d])
		if not _clear(space, a.global_position, b.global_position):
			fail("%s -> %s has no line of sight" % [a.name, b.name])
		# Hooked from above the gallery: the player can start the chain from walkable ground.
		var under := Vector3(a.global_position.x, GALLERY_Y, a.global_position.z)
		if not _clear(space, under + Vector3(0.0, 1.7, 0.0), a.global_position):
			fail("%s is not reachable from the gallery below it" % a.name)
	# 2.5 m clearance around each hook (grapple-point contract).
	for h: Node3D in hooks:
		var q := PhysicsShapeQueryParameters3D.new()
		var s := SphereShape3D.new()
		s.radius = 2.4
		q.shape = s
		q.transform = Transform3D(Basis.IDENTITY, h.global_position)
		if not space.intersect_shape(q, 1).is_empty():
			fail("%s has solid geometry within 2.4 m" % h.name)
	# Chutes and stations.
	if stage.get_spawn_chutes().size() != 4:
		fail("expected 4 spawn chutes, got %d" % stage.get_spawn_chutes().size())
	for c: SpawnChute in stage.get_spawn_chutes():
		if Vector2(c.global_position.x, c.global_position.z).length() < 24.0:
			fail("%s is not on the outer rim" % c.name)
	if stage.get_supply_stations().size() < 4:
		fail("expected 4+ supply stations")
	_cleanup(tree, scene)


func test_floor_lanes_and_cover() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var tall: int = 0
	var low: int = 0
	# #792: the fins are baked, each a `BoxShape3D` collision shape of the same name under `BakedCollision`.
	for fin_shape: Node in scene.find_children("Fin_*", "CollisionShape3D", true, false):
		var fin := fin_shape as CollisionShape3D
		var h: float = (fin.shape as BoxShape3D).size.y
		if is_equal_approx(h, 2.2):
			tall += 1
		elif is_equal_approx(h, 1.1):
			low += 1
		else:
			fail("fin %s height %.2f must be 1.1 or 2.2" % [fin.name, h])
		var r: float = Vector2(fin.global_position.x, fin.global_position.z).length()
		if r < 14.0 or r > 21.0:
			fail("fin %s at r=%.1f is not in the outer lane" % [fin.name, r])
	if tall < 4 or low < 4:
		fail("need 4+ tall and 4+ low fins, got %d / %d" % [tall, low])
	# Inner sprint lane (r 6.6 .. 13) is open ground: a floor-height ray never hits anything.
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	for i: int in range(24):
		var ang: float = TAU * float(i) / 24.0
		var from := Vector3(cos(ang) * 6.8, 0.6, sin(ang) * 6.8)
		var to := Vector3(cos(ang) * 12.8, 0.6, sin(ang) * 12.8)
		if int(roundf(rad_to_deg(ang))) % 90 == 45:
			continue # the 4 ramps start in the inner lane
		if not _clear(space, from, to):
			fail("inner lane blocked at %.0f deg" % rad_to_deg(ang))
	_cleanup(tree, scene)


func test_four_ramps_lead_to_gallery() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var ramps: Array[Node] = scene.find_children("Ramp_*", "CollisionShape3D", true, false)  # baked (#792)
	if ramps.size() != 4:
		fail("expected 4 ramps, got %d" % ramps.size())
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
	for ramp: Node in ramps:
		var r3 := ramp as Node3D
		var dir := Vector3(r3.global_position.x, 0.0, r3.global_position.z).normalized()
		probe.global_position = dir * 7.5 + Vector3(0.0, 0.05, 0.0)
		var vel := Vector3.ZERO
		for _s: int in range(420):
			vel.x = dir.x * 4.0
			vel.z = dir.z * 4.0
			vel.y -= Tune.data.player_gravity_mps2 * dt
			probe.velocity = vel
			probe.move_and_slide()
			vel.y = probe.velocity.y
		var p: Vector3 = probe.global_position
		if p.y < GALLERY_Y - 0.2 or Vector2(p.x, p.z).length() < 22.0:
			fail("%s does not lead to the gallery (ended at %s)" % [ramp.name, str(p)])
	probe.queue_free()
	_cleanup(tree, scene)


func test_entering_seals_the_shutter() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var stage := scene as BossHeartStage
	var shutter: BlastShutter = stage.get_entry_shutter()
	var player: Node3D = scene.get_node("Player")
	var started: Array[bool] = [false]
	stage.fight_started.connect(func(_b: Node3D) -> void: started[0] = true)
	var phases: Array[int] = []
	stage.phase_changed.connect(func(p: int) -> void: phases.append(p))
	if shutter == null:
		fail("no entry BlastShutter")
		_cleanup(tree, scene)
		return
	player.global_position = (scene.get_node("PlayerSpawn") as Node3D).global_position
	await _ticks(tree, 6)
	if shutter.is_locked() or stage.is_fight_active():
		fail("shutter sealed before the player entered the hall")
	player.global_position = (scene.get_node("FightTrigger") as Node3D).global_position
	await _ticks(tree, 8)
	if not stage.is_fight_active() or not started[0]:
		fail("crossing the trigger did not start the fight")
	if not shutter.is_locked():
		fail("entering the hall did not seal the entry shutter")
	if phases != [1]:
		fail("fight start should emit phase_changed(1) only, got %s" % str(phases))
	stage.end_fight()
	await _ticks(tree, 4)
	if shutter.is_locked():
		fail("end_fight should unseal the shutter")
	_cleanup(tree, scene)


func test_start_phase_2_spawns_wave_from_chutes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var stage := scene as BossHeartStage
	var phases: Array[int] = []
	stage.phase_changed.connect(func(p: int) -> void: phases.append(p))
	var requested: Array[int] = [0]
	stage.spawn_wave_requested.connect(func(n: int, _c: Array) -> void: requested[0] = n)
	var spawned: Array[Node3D] = []
	var spawned_at: Array[Vector3] = [] # where each one appeared: a Kite flies off at once
	stage.fodder_spawned.connect(func(e: Node3D) -> void:
		spawned.append(e)
		spawned_at.append(e.global_position))
	stage.start_phase(2)
	if phases != [2]:
		fail("start_phase(2) should emit phase_changed(2), got %s" % str(phases))
	if requested[0] != 4:
		fail("start_phase(2) should request a 4-enemy wave, requested %d" % requested[0])
	# 0.7 s tell, then the enemies appear.
	await _ticks(tree, 70)
	var enemies: Node = scene.get_node("Enemies")
	if enemies.get_child_count() != 4 or spawned.size() != 4:
		fail("expected 4 fodder from the chutes, got %d (%d signals)" % [enemies.get_child_count(), spawned.size()])
	var chutes: Array[SpawnChute] = stage.get_spawn_chutes()
	for i: int in spawned.size():
		var nearest: float = 999.0
		for c: SpawnChute in chutes:
			nearest = minf(nearest, spawned_at[i].distance_to(c.global_position))
		if nearest > 3.0:
			fail("fodder %s spawned %.1f m from the nearest chute" % [spawned[i].name, nearest])
	if phases.size() != 1:
		fail("phase_changed should have fired once")
	_cleanup(tree, scene)


func test_supply_stations_rotate_and_respawn() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var stage := scene as BossHeartStage
	var station: SupplyStation = stage.get_supply_stations()[0]
	station.respawn_s = 1.0
	var first: Node3D = station.get_pickup()
	if first == null:
		fail("station starts empty")
		_cleanup(tree, scene)
		return
	var first_kind: Variant = first.get("pickup_kind")
	first.emit_signal(&"collected", 1.0)
	first.queue_free()
	await _ticks(tree, 4)
	if station.has_pickup():
		fail("station should be empty right after a pickup is taken")
	await _ticks(tree, 75)
	var second: Node3D = station.get_pickup()
	if second == null:
		fail("station did not respawn within its timer")
	elif second.get("pickup_kind") == first_kind:
		fail("station should rotate to a different kind, got %s again" % str(first_kind))
	_cleanup(tree, scene)


func test_containment_floor_gallery_and_orbit() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node3D = await _load_scene(tree)
	if scene == null:
		fail("failed to load %s" % SCENE_PATH)
		return
	var space: PhysicsDirectSpaceState3D = scene.get_world_3d().direct_space_state
	# Radial rays from the centre at floor jump height, the grapple orbit and 10 m above the gallery.
	for y: float in [3.0, 10.0, GALLERY_Y + 10.0, 21.0]:
		for i: int in range(32):
			var ang: float = TAU * float(i) / 32.0
			var to := Vector3(cos(ang) * 35.0, y, sin(ang) * 35.0)
			if _clear(space, Vector3(0.0, y, 0.0), to):
				fail("no wall at y=%.1f, %.0f deg" % [y, rad_to_deg(ang)])
	# Ceiling over every spot of the hall.
	for r: float in [0.0, 10.0, 20.0, 26.0]:
		var q := PhysicsRayQueryParameters3D.create(Vector3(r, 14.0, 0.0), Vector3(r, 30.0, 0.0))
		if space.intersect_ray(q).is_empty():
			fail("no ceiling above r=%.0f" % r)
	# Capsule probes fired outward from the floor, gallery and the grapple orbit never leave the hall.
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
	var g: float = Tune.data.player_gravity_mps2
	var jump_vel: float = sqrt(2.0 * g * Tune.data.player_jump_height_m)
	var blast_vel: float = sqrt(2.0 * g * Tune.data.satchel_blast_jump_m)
	var starts: Array = [["floor", Vector3(12.0, 0.1, 0.0), 0.0], ["gallery", Vector3(26.0, GALLERY_Y + 0.1, 0.0), blast_vel],
			["gallery_diag", Vector3(-18.0, GALLERY_Y + 0.1, -18.0), blast_vel], ["orbit", Vector3(24.0, 10.0, 0.0), 0.0],
			["orbit_up", Vector3(0.0, 10.0, -24.0), jump_vel]]
	for s: Array in starts:
		probe.global_position = s[1]
		var out_dir := Vector3(probe.global_position.x, 0.0, probe.global_position.z).normalized()
		var vel := Vector3(0.0, s[2], 0.0)
		for step: int in range(240):
			vel.x = out_dir.x * Tune.data.player_run_speed
			vel.z = out_dir.z * Tune.data.player_run_speed
			vel.y -= g * dt
			probe.velocity = vel
			probe.move_and_slide()
			vel.y = probe.velocity.y
			if probe.is_on_floor() and step % 30 == 0:
				vel.y = jump_vel
			var p: Vector3 = probe.global_position
			if Vector2(p.x, p.z).length() > HALL_R or p.y > 22.0 or p.y < -2.0:
				fail("containment breach from %s at %s" % [s[0], str(p)])
				break
	probe.queue_free()
	_cleanup(tree, scene)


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
