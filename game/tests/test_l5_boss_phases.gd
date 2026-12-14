extends RefCounted
## Headless tests for the boss stage's phase behaviour (Task #563): slag only in Phase 2, geyser
## timing, refills on the damage window, the always-on satchel station, the per-phase add waves,
## ring-girder anchor reachability and the arms' reach against the outer 2 m of the catwalk.

const SCENE_PATH := "res://levels/level5/l5_boss_heart.tscn"
const GALLERY_Y := 6.5

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_slag_only_in_phase_2() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	var player: Node3D = stage.get_node("Player")
	var health: Node = player.get_node("Health")
	var floor_pt := Vector3(12.0, 0.05, 3.0)
	if stage.is_slag_active() or stage.is_slag_at(floor_pt):
		fail("slag is on before any phase")
	stage.start_phase(1)
	if stage.is_slag_at(floor_pt):
		fail("Phase 1 must have no slag")
	stage.start_phase(2)
	if not stage.is_slag_active() or not stage.is_slag_at(floor_pt):
		fail("Phase 2 must flood the floor ring with slag")
	if not (stage.get_node("Slag/SlagFloor") as Node3D).visible:
		fail("the slag floor must glow (be visible) in Phase 2")
	# Safe ground in Phase 2: gallery, fin tops, ramps, the plinth, the air (hooks, satchel jumps).
	var safe: Dictionary = {
		"gallery": Vector3(25.0, GALLERY_Y + 0.05, 0.0),
		"fin top": Vector3(17.5, 1.15, 0.0),
		"ramp": Vector3(9.9, 0.2, 9.9),
		"plinth": Vector3(2.0, 1.55, 0.0),
		"hook": stage.get_grapple_hooks()[0].global_position,
		"air": Vector3(12.0, 1.5, 3.0),
		"wall side": Vector3(22.6, 0.05, 0.0),
	}
	for label: String in safe:
		if stage.is_slag_at(safe[label]):
			fail("%s must be safe from slag" % label)
	# Standing in it hurts, a bite at a time.
	player.global_position = floor_pt
	var before: float = health.health
	stage.set_process(false)
	for _i: int in range(6):
		stage.step(0.1)
	if not (health.health < before - 5.0):
		fail("slag did not hurt a player on the floor (%.1f -> %.1f)" % [before, health.health])
	# Off the slag: no damage.
	player.global_position = Vector3(25.0, GALLERY_Y + 0.05, 0.0)
	before = health.health
	for _i: int in range(10):
		stage.step(0.1)
	if health.health < before - 0.01:
		fail("the catwalk hurt the player")
	stage.start_phase(3)
	if stage.is_slag_active() or stage.is_slag_at(floor_pt):
		fail("Phase 3 must have no slag")
	if (stage.get_node("Slag/SlagFloor") as Node3D).visible:
		fail("slag floor still visible in Phase 3")
	stage.start_phase(2)
	stage.end_fight()
	stage.reset_fight()
	if stage.is_slag_active():
		fail("reset must drain the slag")
	_cleanup(tree, stage)


## #1545: a broken valve clears the slag in its 120 degree sector for 15 s, then it returns.
func test_valve_clears_slag_sector() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	stage.set_process(false)
	stage.start_phase(2)
	var valve: Vector3 = stage.get_heart().core.get_valve_hitbox(0).global_position
	var bearing: float = atan2(valve.z, valve.x)
	var in_0 := Vector3(cos(bearing), 0.0, sin(bearing)) * 12.0 + Vector3(0.0, 0.05, 0.0)
	var in_1: Vector3 = in_0.rotated(Vector3.UP, TAU / 3.0)
	var in_2: Vector3 = in_0.rotated(Vector3.UP, -TAU / 3.0)
	for p: Vector3 in [in_0, in_1, in_2]:
		if not stage.is_slag_at(p):
			fail("slag missing before a valve breaks at %s" % p)
	Events.boss_weakpoint_destroyed.emit(&"valve_0", 2)
	if stage.is_slag_at(in_0):
		fail("valve 0's sector still has slag")
	if not stage.is_slag_at(in_1) or not stage.is_slag_at(in_2):
		fail("the other two sectors must keep their slag")
	var cleared_geysers: int = 0
	for g: SlagGeyser in stage.get_geysers():
		if g.is_suppressed():
			cleared_geysers += 1
			var off: float = angle_difference(bearing, atan2(g.global_position.z, g.global_position.x))
			if absf(off) > PI / 3.0:
				fail("a geyser outside the sector was suppressed")
	if cleared_geysers == 0:
		fail("no geyser stopped in the cleared sector")
	stage.step(14.0)
	if stage.is_slag_at(in_0):
		fail("the sector came back before 15 s")
	stage.step(1.1)
	if not stage.is_slag_at(in_0):
		fail("the sector did not return after 15 s")
	Events.boss_weakpoint_destroyed.emit(&"valve_1", 2)
	stage.reset_fight()
	stage.start_phase(2)
	if not stage.is_slag_at(in_1):
		fail("reset_fight must clear the cleared sectors")
	_cleanup(tree, stage)


## #1545: the cleared sector sits on the broken valve's side of the stage's own boss rig. The rig is
## turned so the valves are nowhere near the even-thirds fallback.
func test_real_rig_valve_clears_its_own_side() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	stage.set_process(false)
	var heart: BossController = stage.get_heart()
	heart.auto_advance = false
	heart.rotation.y = 1.9
	stage.start_phase(2)
	heart.start_phase(2)
	var valve: Vector3 = heart.core.get_valve_hitbox(0).global_position
	var bearing: float = atan2(valve.z, valve.x)
	# Offsets from the valve's bearing (degrees): the first three are inside its sector.
	var offsets: Array[float] = [-50.0, 0.0, 50.0, 75.0, 180.0, -75.0]
	var points: Array[Vector3] = []
	var before: Array[bool] = []
	for deg: float in offsets:
		var a: float = bearing + deg_to_rad(deg)
		points.append(Vector3(cos(a) * 12.0, 0.05, sin(a) * 12.0))
		before.append(stage.is_slag_at(points[-1]))
	if before.count(true) < 4:
		fail("slag missing before the valve breaks: %s" % str(before))
	heart.core.kill_valve(0)
	if stage.get_cleared_left_s(0) <= 0.0:
		fail("the real valve break did not clear a sector")
	for i: int in offsets.size():
		var want: bool = before[i] and absf(offsets[i]) > 60.0
		if stage.is_slag_at(points[i]) != want:
			fail("%d deg off the broken valve, slag=%s want %s" % [int(offsets[i]), not want, want])
	_cleanup(tree, stage)


func test_geyser_tell_then_column() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	stage.set_process(false)
	var geysers: Array[SlagGeyser] = stage.get_geysers()
	if geysers.size() < 6:
		fail("expected 6+ slag geysers, got %d" % geysers.size())
		_cleanup(tree, stage)
		return
	for g: SlagGeyser in geysers:
		if g.is_running():
			fail("%s runs before Phase 2" % g.name)
	stage.start_phase(2)
	var g0: SlagGeyser = geysers[0]
	var tell_time: float = 0.0
	var saw_active: bool = false
	var dt: float = 0.05
	for _i: int in range(400):
		g0.step(dt)
		if g0.is_telling():
			tell_time += dt
		elif g0.is_active():
			saw_active = true
			break
	if not saw_active:
		fail("geyser never reached its column")
	if absf(tell_time - 1.5) > 0.15:
		fail("geyser tell lasted %.2f s, want 1.5" % tell_time)
	if not g0.column_contains(g0.global_position + Vector3(0.0, 1.0, 0.0)):
		fail("column must hold a point 1 m above the vent")
	if g0.column_contains(g0.global_position + Vector3(5.0, 1.0, 0.0)):
		fail("column must not reach 5 m sideways")
	# Not every geyser is up at the same time.
	var up: int = 0
	for g: SlagGeyser in geysers:
		if g.is_active() or g.is_telling():
			up += 1
	if up >= geysers.size():
		fail("all geysers fire together")
	stage.start_phase(3)
	for g: SlagGeyser in geysers:
		if g.is_running():
			fail("%s still runs in Phase 3" % g.name)
	_cleanup(tree, stage)


func test_refill_on_boss_window_and_satchel_station() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	var player: Node3D = stage.get_node("Player")
	var health: Node = player.get_node("Health")
	var gun: Node = player.get_node("Camera/MultiF")
	var satchel: Node = player.get_node("Abilities/Satchel")
	health.apply_damage(70.0, null)
	satchel.set_satchel_count(0)
	var empty: Dictionary = {}
	for id: StringName in gun.ammo_snapshot():
		empty[id] = Vector2i(0, 0)
	gun.restore_ammo(empty)
	var dropped: Array[int] = [0]
	stage.refill_dropped.connect(func(_p: Node3D) -> void: dropped[0] += 1)
	Events.boss_window.emit(Tune.data.boss_window_s)
	if dropped[0] != 1:
		fail("boss_window should drop one refill, got %d" % dropped[0])
	if health.health < Tune.data.player_max_health - 0.01:
		fail("refill did not restore full health (%.1f)" % health.health)
	if satchel.get_satchel_count() != Tune.data.satchel_max:
		fail("refill did not restore satchels (%d)" % satchel.get_satchel_count())
	for mode: StringName in [&"rifle", &"volley"]:
		var snap: Vector2i = gun.ammo_snapshot()[mode]
		if snap.y != gun.reserve_max(mode):
			fail("%s reserve %d, want full %d" % [mode, snap.y, gun.reserve_max(mode)])
	for _i: int in 600: # the phase-end slow motion also slows the station's timer: let it end
		if Engine.time_scale == 1.0:
			break
		await tree.physics_frame
	# One rim station is always on, and comes back fast.
	var st: SupplyStation = stage.get_satchel_station()
	if st == null:
		fail("no always-on satchel rim station")
	else:
		if st.global_position.y < GALLERY_Y - 0.1:
			fail("the satchel station must be on the rim")
		var first: Node3D = st.get_pickup()
		if first == null or str(first.get("pickup_kind")) != "satchel":
			fail("the rim station must hold a satchel")
		else:
			st.respawn_s = 0.5
			first.emit_signal(&"collected", 1.0)
			first.queue_free()
			await _ticks(tree, 2)
			if st.has_pickup():
				fail("station should be empty right after the pickup is taken")
			await _ticks(tree, 45)
			var second: Node3D = st.get_pickup()
			if second == null or str(second.get("pickup_kind")) != "satchel":
				fail("the satchel station did not put a satchel back out")
	_cleanup(tree, stage)


func test_add_waves_per_phase() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	stage.set_process(false)
	var expect: Dictionary = {
		1: {"claw": 2, "pouncer": 2},
		2: {"brute": 1, "kite": 3},
		3: {"pouncer": 2, "claw": 2},
	}
	for phase: int in expect:
		var spawned: Array[Node3D] = []
		var cb := func(e: Node3D) -> void: spawned.append(e)
		stage.fodder_spawned.connect(cb)
		stage.start_phase(phase)
		await _ticks(tree, 80)
		stage.fodder_spawned.disconnect(cb)
		var counts: Dictionary = {}
		for e: Node3D in spawned:
			var kind: String = _kind_of(e)
			counts[kind] = int(counts.get(kind, 0)) + 1
		if counts != expect[phase]:
			fail("Phase %d adds %s, want %s" % [phase, str(counts), str(expect[phase])])
		for e: Node3D in spawned:
			if not is_instance_valid(e):
				continue
			if e.global_position.y > 21.5:
				fail("Phase %d add %s above the ceiling (y %.1f)" % [phase, e.name, e.global_position.y])
		for e: Node in stage.get_node("Enemies").get_children():
			e.queue_free()
		await _ticks(tree, 2)
	# Phase 3: one Brute, late.
	stage.late_wave_delay_s = 2.0
	stage.begin_fight(stage.get_node("Player"))
	await _ticks(tree, 2)
	var requests: Array[int] = []
	stage.spawn_wave_requested.connect(func(n: int, _c: Array) -> void: requests.append(n))
	stage.start_phase(3)
	stage.step(1.0)
	if requests != [4]:
		fail("Phase 3 should open with one 4-add wave, got %s" % str(requests))
	stage.step(1.5)
	if requests != [4, 1]:
		fail("Phase 3 should send one late Brute after the delay, got %s" % str(requests))
	stage.step(5.0)
	if requests.size() != 2:
		fail("the late Brute must come only once, got %s" % str(requests))
	_cleanup(tree, stage)



## #1569: killing the Heart (Phase 4) ends the fight in silence: no new adds, the live ones gone,
## the slag off, `fight_ended` once and the entry open.
func test_heart_kill_ends_the_fight_in_silence_with_the_entry_open() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	stage.set_process(false)
	var ended: Array[int] = [0]
	stage.fight_ended.connect(func() -> void: ended[0] += 1)
	var spawned_after: Array[Node3D] = []
	stage.begin_fight(stage.get_node("Player"))
	stage.start_phase(3)
	await _ticks(tree, 80) # Phase 3's adds are out of the chutes
	stage.start_phase(3) # a second wave still in its chute tell when the Heart dies
	await _ticks(tree, 2)
	var live_before: int = stage.get_node("Enemies").get_child_count()
	if live_before == 0:
		fail("setup: Phase 3 should have adds alive before the Heart dies")
	stage.fodder_spawned.connect(func(e: Node3D) -> void: spawned_after.append(e))
	stage.start_phase(4)
	await _ticks(tree, 120) # longer than a chute tell: anything pending would be out by now
	if not spawned_after.is_empty():
		fail("no add should leave a chute after the Heart dies, got %d" % spawned_after.size())
	if stage.get_node("Enemies").get_child_count() != 0:
		fail("no add should be alive after the Heart dies, %d left" % stage.get_node("Enemies").get_child_count())
	if ended[0] != 1:
		fail("fight_ended should fire once when the Heart dies, fired %d times" % ended[0])
	if stage.is_fight_active() or not stage.is_fight_over():
		fail("the fight should be over after Phase 4")
	if stage.is_slag_active():
		fail("the slag should be off after the Heart dies")
	var shutter: Node = stage.get_entry_shutter()
	if shutter != null and bool(shutter.call(&"is_locked")):
		fail("the entry shutter should open when the Heart dies")
	_cleanup(tree, stage)


## #1569: dying after the Heart is dead never restarts the fight, reseals the entry or sends adds.
func test_death_after_the_heart_is_dead_changes_nothing() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	stage.set_process(false)
	var ended: Array[int] = [0]
	stage.fight_ended.connect(func() -> void: ended[0] += 1)
	var player: Node3D = stage.get_node("Player")
	stage.begin_fight(player)
	stage.start_phase(4)
	await _ticks(tree, 2)
	var spawned_after: Array[Node3D] = []
	stage.fodder_spawned.connect(func(e: Node3D) -> void: spawned_after.append(e))
	var phases: Array[int] = []
	stage.phase_changed.connect(func(p: int) -> void: phases.append(p))
	Events.player_died.emit()
	Events.player_respawned.emit()
	await _ticks(tree, 2)
	stage.begin_fight(player) # walking back over the fight trigger
	await _ticks(tree, 120)
	if stage.is_fight_active() or stage.get_phase() != 4:
		fail("a death after the Heart is dead brought the fight back (active=%s phase=%d)" % [
			stage.is_fight_active(), stage.get_phase()])
	if not phases.is_empty():
		fail("no phase should start after the Heart is dead, got %s" % str(phases))
	if not spawned_after.is_empty() or stage.get_node("Enemies").get_child_count() != 0:
		fail("a death after the Heart is dead sent adds (%d)" % spawned_after.size())
	if ended[0] != 1:
		fail("fight_ended should still have fired once, fired %d times" % ended[0])
	var shutter: Node = stage.get_entry_shutter()
	if shutter != null and bool(shutter.call(&"is_locked")):
		fail("the entry shutter should stay open after a death once the Heart is dead")
	_cleanup(tree, stage)

func test_anchor_reachability() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	var anchors: Array[Marker3D] = stage.get_ring_anchors()
	# #2044: the anchors are cut from the Climb's perches, under them, not from the rim hooks
	var inner := stage.get_node("InnerHooks") as BossInnerHooks
	stage.phase_waves.clear()
	stage.phase_fodder_counts.clear()
	stage.start_phase(2)
	inner.step(inner.lower_s + 0.1)
	await _ticks(tree, 2)
	var hooks: Array[GrapplePoint] = inner.get_hooks()
	if anchors.size() != 4:
		fail("expected 4 ring anchors, got %d" % anchors.size())
	var g: float = Tune.data.player_gravity_mps2
	var blast: float = Tune.data.satchel_blast_jump_m
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	for a: Marker3D in anchors:
		var y: float = a.global_position.y
		if absf(y - Tune.data.boss_anchor_height_m) > 0.01 or y < 16.0 or y > 17.0:
			fail("%s at y=%.2f, want %.1f (16 to 17)" % [a.name, y, Tune.data.boss_anchor_height_m])
		var best_margin: float = -99.0
		var best_hook: String = ""
		for h: GrapplePoint in hooks:
			var flat: float = Vector2(h.global_position.x - a.global_position.x, h.global_position.z - a.global_position.z).length()
			if flat > 3.0:
				continue
			var apex: float = await _blast_apex(tree, stage, h.global_position + Vector3.DOWN * inner.perch_drop_m,
					sqrt(2.0 * g * blast))
			var margin: float = apex - y
			if margin > best_margin:
				best_margin = margin
				best_hook = h.name
			var from: Vector3 = h.global_position + Vector3(0.0, 1.0, 0.0)
			var q := PhysicsRayQueryParameters3D.create(from, a.global_position)
			q.collide_with_areas = false
			if not space.intersect_ray(q).is_empty():
				fail("something solid between %s and %s" % [h.name, a.name])
		if best_hook == "":
			fail("%s has no hook within 3 m of straight below it" % a.name)
		elif best_margin < 1.0:
			fail("%s: hook %s + blast jump clears it by only %.2f m (want 1.0+)" % [a.name, best_hook, best_margin])
		if y + 1.0 > inner.hook_height_m - inner.perch_drop_m + blast:
			fail("%s is above perch height + satchel blast jump - 1 m" % a.name)
	_cleanup(tree, stage)


func test_arms_cannot_reach_outer_catwalk() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	if stage == null:
		return
	var sockets: Array[Marker3D] = stage.get_wall_sockets()
	if sockets.size() != 4:
		fail("expected 4 wall sockets, got %d" % sockets.size())
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	var chute_angles: Array[float] = []
	for c: SpawnChute in stage.get_spawn_chutes():
		chute_angles.append(atan2(c.global_position.z, c.global_position.x))
	var reach: float = stage.arm_reach_m
	var floor_reach: int = 0
	for s: Marker3D in sockets:
		var flat := Vector2(s.global_position.x, s.global_position.z)
		if absf(flat.length() - 22.0) > 0.3:
			fail("%s is %.1f m from the axis, want the wall at 22" % [s.name, flat.length()])
		var toward: Vector3 = -s.global_transform.basis.z
		var inward := Vector3(-flat.x, 0.0, -flat.y).normalized()
		if toward.dot(inward) < 0.99:
			fail("%s does not face the core" % s.name)
		var ang: float = atan2(s.global_position.z, s.global_position.x)
		for ca: float in chute_angles:
			if absf(wrapf(ang - ca, -PI, PI)) < deg_to_rad(30.0):
				fail("%s is within 30 deg of a chute" % s.name)
		var mouth: Vector3 = s.global_position + toward * 0.5
		# The outer 2 m of the catwalk (r 26 to 28) is out of every arm's reach.
		for i: int in range(72):
			var a: float = TAU * float(i) / 72.0
			for r: float in [26.0, 27.0, 28.0]:
				var p := Vector3(cos(a) * r, GALLERY_Y + 0.1, sin(a) * r)
				if mouth.distance_to(p) <= reach and _clear(space, mouth, p):
					fail("%s reaches catwalk point r=%.0f, %.0f deg" % [s.name, r, rad_to_deg(a)])
		# Control: it does reach the floor ring in front of it.
		var floor_p := Vector3(flat.normalized().x * 9.0, 0.3, flat.normalized().y * 9.0)
		if mouth.distance_to(floor_p) <= reach and _clear(space, mouth, floor_p):
			floor_reach += 1
	if floor_reach < 4:
		fail("only %d of 4 sockets reach the floor ring (check is vacuous otherwise)" % floor_reach)
	_cleanup(tree, stage)


## Highest feet height reached by a capsule launched straight up from `feet` at `vy` (a satchel blast
## jump from a hook), stepped like the player body.
func _blast_apex(tree: SceneTree, stage: Node3D, feet: Vector3, vy: float) -> float:
	var probe := CharacterBody3D.new()
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	col.shape = cap
	col.position = Vector3(0.0, 0.9, 0.0)
	probe.add_child(col)
	stage.add_child(probe)
	probe.global_position = feet
	var g: float = Tune.data.player_gravity_mps2
	var dt: float = 1.0 / 60.0
	var vel := Vector3(0.0, vy, 0.0)
	var top: float = feet.y
	for _i: int in range(240):
		vel.y -= g * dt
		probe.velocity = vel
		probe.move_and_slide()
		vel.y = probe.velocity.y
		top = maxf(top, probe.global_position.y)
		if vel.y < 0.0:
			break
	probe.queue_free()
	await tree.physics_frame
	return top


func _kind_of(e: Node) -> String:
	var path: String = e.scene_file_path
	for kind: String in ["claw", "pouncer", "brute", "kite"]:
		if path.contains(kind):
			return kind
	return path.get_file()


func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = false
	var hit: Dictionary = space.intersect_ray(q)
	if hit.is_empty():
		return true
	return (hit["position"] as Vector3).distance_to(to) <= 0.15


func _load_stage(tree: SceneTree) -> BossHeartStage:
	var packed: PackedScene = load(SCENE_PATH) as PackedScene
	if packed == null:
		fail("failed to load %s" % SCENE_PATH)
		return null
	var inst: BossHeartStage = packed.instantiate() as BossHeartStage
	if inst == null:
		fail("root is not a BossHeartStage")
		return null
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
