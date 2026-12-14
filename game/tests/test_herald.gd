extends RefCounted
## Headless tests for the Herald (Task #442): cables at most 3 eligible allies within 20 m and never
## a Kite, a cabled Claw takes 25% of a body hit and 100% of a mask hit, breaking the horn crown
## removes every cable and staggers the allies for 2 s, the horn blast only fires within 4 m, and a
## second Herald never spawns while one is alive.

const HeraldScene := preload("res://enemies/herald/herald.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")

var _failed: Array[String] = []


class DummyTarget:
	extends Node3D
	var hits: int = 0
	var last_launch: Vector3 = Vector3.ZERO

	func apply_damage(_amount: float, _source: Node = null) -> void:
		hits += 1

	func launch(v: Vector3) -> void:
		last_launch = v


## A target with a real body on layer 1, like the player.
class BodyTarget:
	extends CharacterBody3D

	func apply_damage(_amount: float, _source: Node = null) -> void:
		pass

	func launch(_v: Vector3) -> void:
		pass


func fail(msg: String) -> void:
	_failed.append(msg)


func test_cables_at_most_3_and_never_a_kite() -> void:
	var root := _make_arena_root()
	var herald: Node3D = _add_herald(root, false)
	var target := _add_target(root, Vector3(0.0, 0.0, 12.0))
	herald.call(&"set_target", target)
	# A Kite right next to the player would be the first pick if Kites were allowed.
	var kite: Node3D = KiteScene.instantiate()
	kite.set("ai_enabled", false)
	kite.position = Vector3(0.0, 4.0, 10.0)
	root.add_child(kite)
	var claws: Array[Node3D] = []
	for i: int in 5:
		claws.append(_add_claw(root, Vector3(-6.0 + float(i) * 3.0, 0.0, 6.0)))
	var far_claw: Node3D = _add_claw(root, Vector3(0.0, 0.0, -26.0)) # 26 m behind: out of the 20 m range
	await _frames(2)

	herald.call(&"refresh_cables_now")
	var cabled: Array = herald.call(&"get_cabled_allies")
	if cabled.size() != 3:
		fail("expected exactly 3 cables, got %d" % cabled.size())
	if cabled.has(kite) or bool(herald.call(&"is_cabled", kite)):
		fail("a Kite must never be cabled")
	if bool(herald.call(&"is_cabled", far_claw)):
		fail("a Claw 26 m away must not be cabled (range is 20 m)")
	if bool(herald.call(&"is_cabled", herald)):
		fail("a Herald must not cable itself")
	for ally: Node in cabled:
		if not claws.has(ally):
			fail("cabled something that is not one of the Claws: %s" % ally.name)
	# Every cable is a visible tether line.
	var lines: int = 0
	for child: Node in herald.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).top_level:
			lines += 1
	if lines != 3:
		fail("expected 3 visible cable lines, found %d" % lines)
	# Running again never goes past 3.
	herald.call(&"refresh_cables_now")
	if int(herald.call(&"get_cable_count")) != 3:
		fail("a second pass changed the cable count to %d" % int(herald.call(&"get_cable_count")))
	_cleanup(root)


func test_cabled_claw_takes_25_percent_body_and_full_weakpoint() -> void:
	var root := _make_arena_root()
	var herald: Node3D = _add_herald(root, false)
	var cabled_claw: Node3D = _add_claw(root, Vector3(0.0, 0.0, 6.0))
	var plain_claw: Node3D = _add_claw(root, Vector3(0.0, 0.0, -30.0)) # out of range: never cabled
	await _frames(2)
	var body_free: float = float(plain_claw.call(&"damage_for", 20.0, false))
	var mask_free: float = float(plain_claw.call(&"damage_for", 20.0, true))
	herald.call(&"refresh_cables_now")
	if not bool(herald.call(&"is_cabled", cabled_claw)):
		fail("the near Claw should be cabled")
	var body_cabled: float = float(cabled_claw.call(&"damage_for", 20.0, false))
	var mask_cabled: float = float(cabled_claw.call(&"damage_for", 20.0, true))
	if not is_equal_approx(body_cabled, body_free * 0.25):
		fail("cabled body hit should be 25%% of %s, got %s" % [body_free, body_cabled])
	if not is_equal_approx(mask_cabled, mask_free) or mask_free <= 0.0:
		fail("cabled mask hit should stay 100%% (%s), got %s" % [mask_free, mask_cabled])
	# Blasts go through the same scale as body hits.
	var before: float = float(cabled_claw.get("health"))
	var dealt: float = float(cabled_claw.call(&"apply_damage", 20.0, null, false))
	if not is_equal_approx(dealt, 5.0) or not is_equal_approx(before - float(cabled_claw.get("health")), 5.0):
		fail("a 20 damage blast on a cabled Claw should deal 5, dealt %s" % dealt)
	_cleanup(root)


func test_crown_break_removes_cables_and_staggers_allies_for_1s() -> void:
	var root := _make_arena_root()
	var herald: Node3D = _add_herald(root, false)
	var claws: Array[Node3D] = []
	for i: int in 3:
		claws.append(_add_claw(root, Vector3(-3.0 + float(i) * 3.0, 0.0, 6.0)))
	await _frames(2)
	herald.call(&"refresh_cables_now")
	if int(herald.call(&"get_cable_count")) != 3:
		fail("setup: expected 3 cables")
	var crown: Node = herald.call(&"get_crown_hitbox")
	if not bool(crown.get(&"is_weakpoint")):
		fail("the horn crown must be a weakpoint")
	# A pistol shot (30 raw, x2.5 = 75) at a time: four break nothing, the fifth breaks it (#2254).
	for shot: int in 4:
		crown.call(&"hit", Tune.data.pistol_damage, null)
		await _real_seconds(0.08)
	if bool(herald.call(&"is_crown_broken")) or int(herald.call(&"get_cable_count")) != 3:
		fail("the crown broke early at %s weakpoint damage" % crown.get(&"weakpoint_damage_taken"))
	crown.call(&"hit", Tune.data.pistol_damage, null)
	await _real_seconds(0.08)
	if not bool(herald.call(&"is_crown_broken")):
		fail("the crown should break at 375 weakpoint damage (taken %s)" % crown.get(&"weakpoint_damage_taken"))
	if int(herald.call(&"get_cable_count")) != 0:
		fail("breaking the crown must remove every cable")
	for claw: Node3D in claws:
		var left: float = float(claw.call(&"get_stagger_remaining_s"))
		if left < 1.6 or left > 2.0:
			fail("a cabled Claw should be staggered for ~2 s, has %s" % left)
		if not is_equal_approx(float(claw.get("body_damage_scale")), 1.0):
			fail("a freed Claw should take full body damage again")
	if not bool(herald.call(&"get_visual").horn_crown_broken.visible) or bool(herald.call(&"get_visual").horn_crown.visible):
		fail("horn_crown_broken should replace horn_crown")
	# Gone for good: a new pass never re-cables.
	herald.call(&"refresh_cables_now")
	if int(herald.call(&"get_cable_count")) != 0:
		fail("a Herald with a broken crown must not cable again")
	# The Herald fights on: it is still alive.
	if not bool(herald.call(&"is_alive")):
		fail("the Herald should live on without its crown")
	_cleanup(root)


func test_horn_blast_only_fires_within_4m() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, 12.0))
	var herald: Node3D = _add_herald(root, true)
	herald.call(&"set_target", target)
	await _frames(2)
	var tells: Array[float] = []
	herald.connect(&"blast_tell_started", func(d: float) -> void: tells.append(d))
	# 12 m away, inside the hold band: no blast.
	await _real_seconds(1.3)
	if int(herald.call(&"get_blast_tells_started")) != 0 or int(herald.call(&"get_blasts_fired")) != 0:
		fail("no blast should start while the player is 12 m away")
	if bool(herald.call(&"is_parryable")):
		fail("the horn blast must not be parryable")
	# Player steps within 4 m: the 0.7 s tell starts, then the blast lands.
	target.position = herald.position + Vector3(0.0, 0.0, 3.0) # it backs off a 12 m player now
	await _real_seconds(0.25)
	if int(herald.call(&"get_blast_tells_started")) != 1 or not bool(herald.call(&"is_blast_telling")):
		fail("a blast tell should start within 4 m")
	if int(herald.call(&"get_blasts_fired")) != 0:
		fail("the blast must wait out its tell")
	if tells.is_empty() or absf(tells[0] - Tune.data.herald_blast_tell_s) > 0.01 or tells[0] < 0.65:
		fail("the tell should last ~0.7 s, got %s" % [tells])
	await _real_seconds(0.9)
	if int(herald.call(&"get_blasts_fired")) != 1:
		fail("the blast should have fired once, fired %d" % int(herald.call(&"get_blasts_fired")))
	if target.hits != 1 or target.last_launch.length() < 5.0:
		fail("the blast should hurt and launch the player (hits %d, launch %s)" % [target.hits, target.last_launch])
	_cleanup(root)


func test_blast_does_not_hurt_a_player_who_left_the_radius() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, 3.0))
	var herald: Node3D = _add_herald(root, true)
	herald.call(&"set_target", target)
	await _frames(2)
	await _real_seconds(0.2)
	if int(herald.call(&"get_blast_tells_started")) != 1:
		fail("setup: the tell should have started")
	target.position = Vector3(0.0, 0.0, 9.0) # jumped out before the blast
	await _real_seconds(0.8)
	if target.hits != 0 or target.last_launch != Vector3.ZERO:
		fail("a player outside 4 m when the blast lands must not be hit")
	_cleanup(root)


func test_second_herald_never_spawns_while_one_lives() -> void:
	var root := _make_arena_root()
	var first: Node3D = _add_herald(root, false)
	await _frames(2)
	var second: Node3D = _add_herald(root, false)
	# The duplicate is rejected in _ready() and queue_free()s itself, so ask it before the next frame:
	# calling it after the frames below hits a freed instance, which aborts this test before _cleanup().
	if not bool(second.call(&"is_rejected_duplicate")):
		fail("the second Herald should have been rejected")
	await _frames(3)
	var alive: int = Herald.count_alive(Engine.get_main_loop() as SceneTree)
	if alive != 1:
		fail("expected 1 live Herald, found %d" % alive)
	if is_instance_valid(second):
		fail("the rejected second Herald should be gone")
	if bool(first.call(&"is_rejected_duplicate")):
		fail("the first Herald must stay")
	# Once the first is dead, a new one may spawn.
	first.get(&"damageable").call(&"force_kill", null, false)
	await _frames(2)
	var third: Node3D = _add_herald(root, false)
	if bool(third.call(&"is_rejected_duplicate")):
		fail("a Herald may spawn once the previous one is dead")
	await _frames(2)
	if not is_instance_valid(third):
		fail("a Herald spawned after the previous one died must stay")
	_cleanup(root)


func test_recables_two_seconds_after_an_ally_dies_and_burst_snaps() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, 12.0))
	var herald: Node3D = _add_herald(root, true)
	herald.call(&"set_target", target)
	var claws: Array[Node3D] = []
	for i: int in 4:
		claws.append(_add_claw(root, Vector3(-4.5 + float(i) * 3.0, 0.0, 6.0)))
	await _wait_for_cables(herald, 3, 5.0) # first cast after ~1 s
	if int(herald.call(&"get_cable_count")) != 3:
		fail("the Herald should have cabled 3 Claws by now, has %d" % int(herald.call(&"get_cable_count")))
	var victim: Node3D = (herald.call(&"get_cabled_allies") as Array)[0] as Node3D
	victim.get(&"damageable").call(&"force_kill", null, false)
	await _frames(2)
	if int(herald.call(&"get_cable_count")) != 2:
		fail("a dead ally's cable should drop, count is %d" % int(herald.call(&"get_cable_count")))
	await _real_seconds(1.2)
	if int(herald.call(&"get_cable_count")) != 2:
		fail("the replacement must wait 2 s, count is %d after 1.2 s" % int(herald.call(&"get_cable_count")))
	await _wait_for_cables(herald, 3, 3.0)
	if int(herald.call(&"get_cable_count")) != 3:
		fail("a new ally should be cabled ~2 s after the death, count is %d" % int(herald.call(&"get_cable_count")))
	# Rage Burst snaps every cable and keeps them down (fired next to the Herald: it needs to reach, #1583).
	Events.rage_burst.emit(herald.global_position + Vector3.UP, 8.0)
	if int(herald.call(&"get_cable_count")) != 0 or not bool(herald.call(&"is_burst_snapped")):
		fail("a Rage Burst should snap all cables")
	await _real_seconds(0.6)
	if int(herald.call(&"get_cable_count")) != 0:
		fail("cables must stay snapped during the Burst window")
	if bool(herald.call(&"is_crown_broken")):
		fail("a Burst does not break the crown")
	_cleanup(root)


func test_blast_waits_for_a_free_melee_token() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, 3.0))
	var pool := AttackTokenPool.get_for_tree(Engine.get_main_loop() as SceneTree)
	pool.clear_all()
	var fillers: Array[Node3D] = []
	for i: int in Tune.data.enemy_attack_tokens_melee:
		var f := Node3D.new()
		root.add_child(f)
		fillers.append(f)
		if not pool.request_token(f, AttackTokenPool.AttackKind.MELEE):
			fail("setup: filler %d got no token" % i)
	var herald: Node3D = _add_herald(root, true)
	herald.call(&"set_target", target)
	await _frames(2)
	await _real_seconds(0.4)
	if int(herald.call(&"get_blast_tells_started")) != 0 or bool(herald.call(&"is_blast_telling")):
		fail("a Herald under 4 m must not start a blast tell while the melee pool is full")
	if herald.call(&"start_blast_now"):
		fail("start_blast_now must be refused while the melee pool is full")
	pool.release_token(fillers[0])
	target.position = herald.position + Vector3(0.0, 0.0, 3.0) # it backed off while refused
	await _real_seconds(0.3)
	if int(herald.call(&"get_blast_tells_started")) != 1:
		fail("the blast tell should start once a token is free")
	if not bool(herald.call(&"has_attack_token", AttackTokenPool.AttackKind.MELEE)):
		fail("the Herald should hold a melee token during its tell")
	await _real_seconds(0.8)
	target.position = herald.position + Vector3(0.0, 0.0, 12.0) # no second blast
	await _real_seconds(1.5)
	if int(herald.call(&"get_blasts_fired")) < 1:
		fail("the blast should have fired")
	if bool(herald.call(&"has_attack_token")):
		fail("the melee token must be released after recovery")
	pool.clear_all()
	_cleanup(root)


func test_blast_never_starts_off_screen() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, 3.0))
	var cam := Camera3D.new()
	cam.name = "Camera"
	cam.rotation.y = PI # looking +z... away from the Herald at the origin
	target.add_child(cam)
	cam.make_current()
	var herald: Node3D = _add_herald(root, true)
	herald.call(&"set_target", target)
	await _frames(2)
	AttackTokenPool.get_for_tree(Engine.get_main_loop() as SceneTree).clear_all()
	var facing_away: bool = cam.is_position_behind(herald.global_position + Vector3(0, 1, 0))
	if not facing_away:
		cam.rotation.y = 0.0
		facing_away = cam.is_position_behind(herald.global_position + Vector3(0, 1, 0))
	if not facing_away:
		fail("setup: the Herald should be behind the camera")
	await _real_seconds(0.5)
	if int(herald.call(&"get_blast_tells_started")) != 0:
		fail("a Herald outside the camera frustum must not start a blast tell")
	_cleanup(root)


func test_herald_stays_no_nearer_than_its_farthest_claw() -> void:
	var root := _make_arena_root()
	var target := _add_target(root, Vector3(0.0, 0.0, 20.0))
	var herald: Node3D = _add_herald(root, true)
	herald.position = Vector3(0.0, 0.0, 0.0)
	herald.call(&"set_target", target)
	var claws: Array[Node3D] = []
	for i: int in 3:
		claws.append(_add_claw(root, Vector3(-7.0 + float(i) * 5.0, 0.0, -1.0)))
	await _frames(2)
	herald.call(&"refresh_cables_now")
	if int(herald.call(&"get_cable_count")) != 3:
		fail("setup: expected 3 cables")
	# The Claws start behind the Herald; the player walks in (2 m/s from z=20 to z=12) and the
	# Herald must back off to the Claws' line instead of standing in front of them.
	var clock: float = 0.0
	var tree := Engine.get_main_loop() as SceneTree
	var closest_gap: float = 0.0
	while clock < 5.0:
		await tree.physics_frame
		var dt: float = (1.0 / float(Engine.physics_ticks_per_second)) * Engine.time_scale
		clock += dt
		target.position.z = maxf(12.0, 20.0 - 2.0 * clock)
		var far_claw: float = 0.0
		for c: Node3D in claws:
			far_claw = maxf(far_claw, c.global_position.distance_to(target.global_position))
		closest_gap = herald.global_position.distance_to(target.global_position) - far_claw
	if closest_gap < -0.5:
		fail("the Herald was %.2f m nearer the player than its farthest Claw after 5 s" % -closest_gap)
	_cleanup(root)


func test_holds_distance_from_a_target_with_a_body() -> void:
	var root := _make_arena_root()
	var start_m: float = (Tune.data.herald_hold_min_m + Tune.data.herald_hold_max_m) * 0.5
	var target := _add_body_target(root, Vector3(0.0, 0.0, start_m))
	var herald: Node3D = _add_herald(root, true)
	herald.call(&"set_target", target)
	await _frames(2)
	await _real_seconds(1.5)
	if int(herald.call(&"get_cable_count")) != 0:
		fail("setup: there should be no cabled allies")
	var dist: float = herald.global_position.distance_to(target.global_position)
	if dist < start_m - 0.1:
		fail("the Herald crept from %.2f m to %.2f m inside its hold band" % [start_m, dist])
	_cleanup(root)


func test_wall_still_blocks_sight_of_a_target_with_a_body() -> void:
	var root := _make_arena_root()
	var start_m: float = (Tune.data.herald_hold_min_m + Tune.data.herald_hold_max_m) * 0.5
	var target := _add_body_target(root, Vector3(0.0, 0.0, start_m))
	var herald: Node3D = _add_herald(root, false)
	herald.call(&"set_target", target)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(20.0, 10.0, 0.5)
	shape.shape = box
	wall.position = Vector3(0.0, 5.0, start_m * 0.5)
	wall.add_child(shape)
	root.add_child(wall)
	var tree := Engine.get_main_loop() as SceneTree
	await tree.physics_frame
	await tree.physics_frame
	if bool(herald.call(&"_has_line_of_sight")):
		fail("a wall between the Herald and its target must block line of sight")
	_cleanup(root)


func _add_body_target(root: Node3D, pos: Vector3) -> BodyTarget:
	var target := BodyTarget.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position = Vector3(0.0, 0.9, 0.0)
	target.add_child(shape)
	target.collision_layer = 1
	target.position = pos
	root.add_child(target)
	return target


func _wait_for_cables(herald: Node, count: int, timeout_s: float) -> void:
	var waited: float = 0.0
	while waited < timeout_s and int(herald.call(&"get_cable_count")) != count:
		await _real_seconds(0.1)
		waited += 0.1


func _add_herald(root: Node3D, ai: bool) -> Node3D:
	var herald: Node3D = HeraldScene.instantiate()
	herald.set("ai_enabled", ai)
	herald.set("apply_gravity", false)
	root.add_child(herald)
	return herald


func _add_claw(root: Node3D, pos: Vector3) -> Node3D:
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	claw.set("apply_gravity", false)
	claw.position = pos
	root.add_child(claw)
	return claw


func _add_target(root: Node3D, pos: Vector3) -> DummyTarget:
	var target := DummyTarget.new()
	target.position = pos
	root.add_child(target)
	return target


func _make_arena_root() -> Node3D:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(120.0, 1.0, 120.0)
	floor_shape.shape = box
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	floor_body.add_child(floor_shape)
	root.add_child(floor_body)
	tree.root.add_child(root)
	return root


func _cleanup(root: Node) -> void:
	if is_instance_valid(root):
		if root.get_parent() != null:
			root.get_parent().remove_child(root)
		root.free()


func _frames(count: int) -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.process_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout
