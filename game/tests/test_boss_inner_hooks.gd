extends RefCounted
## Task #2044: the boss's Climb has four inner hooks with perches over the Core Valves (D-009 proposal C).
## They come down at Phase 2, a rim or inner hook reaches each one, a grapple ends on its perch, each
## valve is in volley range from it, standing 3 s burns, and each sits under a cable anchor.

const SCENE_PATH := "res://levels/level5/l5_boss_heart.tscn"
const PERCH_TOP_M := 11.5
const VOLLEY_RANGE_M := 8.0
const DT := 1.0 / 60.0

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_hooks_lower_at_phase_2_stay_for_phase_3_and_reset() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	var inner: BossInnerHooks = _inner(stage)
	if inner == null:
		_cleanup(tree, stage)
		return
	stage.start_phase(1)
	await _ticks(tree, 4)
	if not inner.get_hooks().is_empty():
		fail("Phase 1 must not have inner hooks")
	await _lower(tree, stage, inner)
	var hooks: Array[GrapplePoint] = inner.get_hooks()
	if hooks.size() != 4:
		fail("expected 4 inner hooks in Phase 2, got %d" % hooks.size())
	for h: GrapplePoint in hooks:
		var r: float = Vector2(h.global_position.x, h.global_position.z).length()
		if absf(r - 10.5) > 0.05 or absf(h.global_position.y - 13.0) > 0.05 or not h.enabled:
			fail("%s is at r %.2f, y %.2f, enabled %s" % [h.name, r, h.global_position.y, h.enabled])
	if not hooks.is_empty() and absf(hooks[0].global_position.z - 10.5) > 0.05:
		fail("one hook hangs over the entry side (+Z)")
	stage.start_phase(3)
	await _ticks(tree, 4)
	if inner.get_hooks().size() != 4:
		fail("the inner hooks stay through Phase 3")
	stage.reset_fight()
	_step(inner, DT)
	await _ticks(tree, 4)
	if not inner.get_hooks().is_empty():
		fail("a fight reset takes the inner hooks away")
	_cleanup(tree, stage)


func test_rim_and_inner_hooks_are_in_grapple_range_and_each_under_an_anchor() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	var inner: BossInnerHooks = _inner(stage)
	if inner == null:
		_cleanup(tree, stage)
		return
	await _lower(tree, stage, inner)
	var hooks: Array[GrapplePoint] = inner.get_hooks()
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	var rng: float = Tune.data.grapple_range_m
	var eye := Vector3(0.0, 1.7, 0.0) # the camera of a player hanging at a hook
	for i: int in hooks.size():
		var at: Vector3 = hooks[i].global_position
		var next: Vector3 = hooks[(i + 1) % hooks.size()].global_position
		if (at + eye).distance_to(next) > rng or not _clear(space, at + eye, next):
			fail("inner hook %d does not reach inner hook %d (%.1f m)" % [i, (i + 1) % 4, at.distance_to(next)])
		var from_rim: int = 0
		for rim: Node3D in stage.get_grapple_hooks():
			if (rim.global_position + eye).distance_to(at) <= rng and _clear(space, rim.global_position + eye, at):
				from_rim += 1
		if from_rim < 1:
			fail("no rim hook reaches inner hook %d" % i)
		var under: bool = false
		for a: Marker3D in stage.get_ring_anchors():
			if Vector2(a.global_position.x - at.x, a.global_position.z - at.z).length() < 0.1 \
					and a.global_position.y > at.y:
				under = true
		if not under:
			fail("inner hook %d is not under a cable anchor" % i)
	_cleanup(tree, stage)


func test_each_valve_is_within_volley_range_of_its_perch() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	var inner: BossInnerHooks = _inner(stage)
	var heart: BossController = stage.get_heart()
	if inner == null or heart == null:
		_cleanup(tree, stage)
		return
	await _lower(tree, stage, inner)
	heart.core.set_valves_enabled(true)
	var marker := Node3D.new()
	stage.add_child(marker)
	var space: PhysicsDirectSpaceState3D = stage.get_world_3d().direct_space_state
	for i: int in 4:
		var edge: Vector3 = inner.perch_point(i, inner.perch_inner_r)
		marker.global_position = inner.perch_point(i, 9.5)
		heart.core.set_target(marker) # the Core turns to whoever stands there
		await _ticks(tree, 150)
		var nearest := Vector3.INF
		var valve: Node3D = null
		for v: int in 3:
			var box: Node3D = heart.core.get_valve_hitbox(v)
			if edge.distance_to(box.global_position) < edge.distance_to(nearest):
				nearest = box.global_position
				valve = box
		if edge.distance_to(nearest) > 7.0:
			fail("perch %d inner edge is %.2f m from its valve, want 7 or less" % [i, edge.distance_to(nearest)])
		var eye: Vector3 = inner.perch_point(i, inner.perch_inner_r + 0.4) + Vector3.UP * 1.7
		if eye.distance_to(nearest) > VOLLEY_RANGE_M:
			fail("the volley from perch %d is %.2f m, want %.0f or less" % [i, eye.distance_to(nearest), VOLLEY_RANGE_M])
		var q := PhysicsRayQueryParameters3D.create(eye, nearest)
		q.collide_with_areas = true
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty() or hit["collider"] != valve:
			fail("perch %d has no shot at its valve, ray hits %s" % [i, hit.get("collider")])
	_cleanup(tree, stage)


func test_standing_3_s_burns_and_stepping_off_resets() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	var inner: BossInnerHooks = _inner(stage)
	if inner == null:
		_cleanup(tree, stage)
		return
	await _lower(tree, stage, inner)
	var player := stage.get_node("Player") as CharacterBody3D
	var health: Node = player.get_node("Health")
	await _stand(tree, player, inner.perch_point(1, 9.5))
	if inner.perch_at(player.global_position) != 1 or not player.is_on_floor():
		fail("the player does not stand on perch 1, at %s" % player.global_position)
	var full: float = health.health
	_step(inner, 2.9)
	if health.health < full:
		fail("the perch burned after %.1f s" % inner.get_heat_s())
	_step(inner, 1.0)
	if health.health >= full:
		fail("3.9 s of standing must burn")
	# step off, on to the next perch
	await _stand(tree, player, inner.perch_point(2, 9.5))
	var after: float = health.health
	_step(inner, 2.9)
	if health.health < after:
		fail("stepping off did not reset the heat")
	_cleanup(tree, stage)


## A real pull from a rim hook and from a neighbouring perch: the player ends up standing on the perch.
func test_a_grapple_ends_on_the_perch() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var stage: BossHeartStage = await _load_stage(tree)
	var inner: BossInnerHooks = _inner(stage)
	if inner == null:
		_cleanup(tree, stage)
		return
	await _lower(tree, stage, inner)
	inner.set_physics_process(true)
	var player := stage.get_node("Player") as CharacterBody3D
	var rim: Vector3 = stage.get_grapple_hooks()[2].global_position # +Z, over the entry side
	for case: Array in [["the rim", rim, 0], ["the gallery", Vector3(0.0, 6.6, 24.0), 0],
			["perch 0", inner.perch_point(0, 10.5), 1], ["perch 1", inner.perch_point(1, 10.5), 0]]:
		var from: Vector3 = case[1]
		var i: int = case[2]
		var hook: GrapplePoint = inner.get_hooks()[i]
		var grapple: Node = player.get_node("Abilities/Grapple")
		await _ticks(tree, 150) # past the hook lock of the last pull
		player.global_position = from
		player.velocity = Vector3.ZERO
		await _ticks(tree, 3)
		var to: Vector3 = hook.global_position - (from + Vector3.UP * 1.7)
		player.rotation.y = atan2(-to.x, -to.z)
		(player.get_node("Camera") as Node3D).rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
		await _ticks(tree, 2)
		grapple.call(&"refresh_target")
		if grapple.get(&"current_target") != hook or not bool(grapple.call(&"try_grapple")):
			fail("cannot grapple inner hook %d from %s (target %s)" % [i, case[0], grapple.get(&"current_target")])
			continue
		for _f: int in 100:
			await tree.physics_frame
			if not bool(grapple.call(&"is_pulling")) and player.is_on_floor():
				break
		await _ticks(tree, 10)
		if inner.perch_at(player.global_position) != i or not player.is_on_floor():
			fail("from %s the pull ended off perch %d, at %s" % [case[0], i, player.global_position])
	_cleanup(tree, stage)


func _inner(stage: Node) -> BossInnerHooks:
	var inner := stage.get_node_or_null("InnerHooks") as BossInnerHooks
	if inner == null:
		fail("the boss hall has no InnerHooks")
	return inner


func _load_stage(tree: SceneTree) -> BossHeartStage:
	var stage := (load(SCENE_PATH) as PackedScene).instantiate() as BossHeartStage
	tree.root.add_child(stage)
	stage.set_process(false)
	await _ticks(tree, 4)
	return stage


## Phase 2 without adds or slag damage in the way, the hooks all the way down.
func _lower(tree: SceneTree, stage: BossHeartStage, inner: BossInnerHooks) -> void:
	# the gallery starts of the pulls are beside the trigger: no fight start over the test
	(stage.get_node("FightTrigger") as Area3D).monitoring = false
	stage.phase_waves.clear()
	stage.phase_fodder_counts.clear()
	stage.start_phase(2)
	inner.set_physics_process(false)
	_step(inner, inner.lower_s + 0.1)
	await _ticks(tree, 2)


func _stand(tree: SceneTree, player: CharacterBody3D, at: Vector3) -> void:
	player.global_position = at + Vector3.UP * 0.05
	player.velocity = Vector3.ZERO
	await _ticks(tree, 8)


func _step(inner: BossInnerHooks, seconds: float) -> void:
	for _i: int in roundi(seconds / DT):
		inner.step(DT)


func _clear(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.collide_with_areas = false
	var hit: Dictionary = space.intersect_ray(q)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(to) <= 0.15


func _cleanup(tree: SceneTree, node: Node) -> void:
	tree.root.remove_child(node)
	node.free()


func _ticks(tree: SceneTree, count: int) -> void:
	for _i: int in range(count):
		await tree.physics_frame
