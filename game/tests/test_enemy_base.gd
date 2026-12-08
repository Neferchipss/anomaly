extends RefCounted

const PROOF_SCENE := "res://enemies/base/proof/enemy_base_proof.tscn"

var _failed: Array[String] = []
var _world: Node3D
var _hits: Array = []
var _kills: Array = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_attack_token_caps_melee_and_ranged() -> void:
	_setup_world()
	var pool := AttackTokenPool.new()
	pool.allow_when_no_camera = true
	_world.add_child(pool)

	var enemies: Array[EnemyBase] = []
	for i: int in 4:
		var e: EnemyBase = _spawn_enemy("E%d" % i, Vector3(float(i) * 2.0, 0.0, -5.0), 100.0)
		e.set_attack_token_pool(pool)
		enemies.append(e)
	await _ticks(2)

	if pool.get_cap(AttackTokenPool.AttackKind.MELEE) != Tune.data.enemy_attack_tokens_melee:
		fail("melee cap does not match Tune.data")
	if pool.get_cap(AttackTokenPool.AttackKind.RANGED) != Tune.data.enemy_attack_tokens_ranged:
		fail("ranged cap does not match Tune.data")
	if Tune.data.enemy_attack_tokens_melee != 2 or Tune.data.enemy_attack_tokens_ranged != 1:
		fail("expected D-001 default caps 2 melee / 1 ranged, got %d / %d" % [
			Tune.data.enemy_attack_tokens_melee, Tune.data.enemy_attack_tokens_ranged])

	# First 2 melee succeed, 3rd denied.
	if not enemies[0].request_attack_token(AttackTokenPool.AttackKind.MELEE):
		fail("melee token 1 should be granted")
	if not enemies[1].request_attack_token(AttackTokenPool.AttackKind.MELEE):
		fail("melee token 2 should be granted")
	if enemies[2].request_attack_token(AttackTokenPool.AttackKind.MELEE):
		fail("melee token 3 should be denied at cap 2")
	# Re-request by existing holder is idempotent.
	if not enemies[0].request_attack_token(AttackTokenPool.AttackKind.MELEE):
		fail("re-requesting an already-held melee token should succeed")
	if pool.active_count(AttackTokenPool.AttackKind.MELEE) != 2:
		fail("expected 2 active melee tokens, got %d" % pool.active_count(AttackTokenPool.AttackKind.MELEE))

	# First ranged succeeds, 2nd denied.
	if not enemies[2].request_attack_token(AttackTokenPool.AttackKind.RANGED):
		fail("ranged token 1 should be granted")
	if enemies[3].request_attack_token(AttackTokenPool.AttackKind.RANGED):
		fail("ranged token 2 should be denied at cap 1")
	if pool.active_count(AttackTokenPool.AttackKind.RANGED) != 1:
		fail("expected 1 active ranged token, got %d" % pool.active_count(AttackTokenPool.AttackKind.RANGED))

	# Releasing one melee slot lets enemy 3 claim it.
	enemies[0].release_attack_token()
	if pool.available_count(AttackTokenPool.AttackKind.MELEE) != 1:
		fail("expected 1 available melee token after release")
	if not enemies[3].request_attack_token(AttackTokenPool.AttackKind.MELEE):
		fail("enemy 3 should acquire freed melee token")

	_cleanup_world()


func test_attack_token_blocks_offscreen_attackers() -> void:
	_setup_world()
	var pool := AttackTokenPool.new()
	_world.add_child(pool)

	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 1.7, 0.0)
	cam.fov = 70.0
	_world.add_child(cam)
	cam.look_at(Vector3(0.0, 1.7, -10.0), Vector3.UP)
	cam.current = true

	var front: EnemyBase = _spawn_enemy("Front", Vector3(0.0, 0.0, -8.0), 100.0)
	var behind: EnemyBase = _spawn_enemy("Behind", Vector3(0.0, 0.0, 8.0), 100.0)
	var off_side: EnemyBase = _spawn_enemy("OffSide", Vector3(30.0, 0.0, -4.0), 100.0)
	for e: EnemyBase in [front, behind, off_side]:
		e.set_attack_token_pool(pool)
	await _ticks(2)

	var prev_req: bool = Tune.data.enemy_attack_require_onscreen
	Tune.data.enemy_attack_require_onscreen = true

	if not front.request_attack_token(AttackTokenPool.AttackKind.MELEE, cam):
		fail("on-screen enemy in front of camera should get attack token")
	if behind.request_attack_token(AttackTokenPool.AttackKind.MELEE, cam):
		fail("enemy behind camera must be blocked from starting an attack")
	if off_side.request_attack_token(AttackTokenPool.AttackKind.RANGED, cam):
		fail("enemy outside horizontal camera frustum must be blocked")

	Tune.data.enemy_attack_require_onscreen = prev_req
	_cleanup_world()


func test_attack_token_releases_on_stagger_and_death() -> void:
	_setup_world()
	var pool := AttackTokenPool.new()
	pool.allow_when_no_camera = true
	_world.add_child(pool)

	var a: EnemyBase = _spawn_enemy("A", Vector3(-2.0, 0.0, -5.0), 60.0)
	var b: EnemyBase = _spawn_enemy("B", Vector3(0.0, 0.0, -5.0), 60.0)
	var c: EnemyBase = _spawn_enemy("C", Vector3(2.0, 0.0, -5.0), 60.0)
	for e: EnemyBase in [a, b, c]:
		e.set_attack_token_pool(pool)
		e.auto_cleanup_on_death = false
	await _ticks(2)

	a.request_attack_token(AttackTokenPool.AttackKind.MELEE)
	b.request_attack_token(AttackTokenPool.AttackKind.MELEE)
	if c.request_attack_token(AttackTokenPool.AttackKind.MELEE):
		fail("C should be blocked while A and B hold both melee tokens")

	# Stagger immediately frees A's token and blocks A from reclaiming while staggered.
	a.apply_stagger(1.5, 2.0)
	if a.has_attack_token():
		fail("staggered enemy must release its attack token")
	if a.request_attack_token(AttackTokenPool.AttackKind.MELEE):
		fail("staggered enemy must not be able to request a token")
	if not c.request_attack_token(AttackTokenPool.AttackKind.MELEE):
		fail("C should acquire the token freed by A's stagger")

	# Death immediately frees B's token.
	b.damageable.apply_damage(100.0, null, false)
	if b.has_attack_token():
		fail("dead enemy must release its attack token")
	if pool.active_count(AttackTokenPool.AttackKind.MELEE) != 1:
		fail("expected 1 active melee token after B died, got %d" % pool.active_count(AttackTokenPool.AttackKind.MELEE))

	_cleanup_world()


func test_weakpoint_and_stagger_bonus_multiplier() -> void:
	_setup_world()
	var enemy: EnemyBase = _spawn_enemy("Target", Vector3(0.0, 0.0, -6.0), 1000.0)
	var wp: EnemyWeakpoint = enemy.get_weakpoints()[0]
	await _ticks(2)

	var damaged_events: Array = []
	enemy.damaged.connect(func(amt: float, _src: Node, is_wp: bool) -> void: damaged_events.append([amt, is_wp]))

	# Normal weakpoint hit: 20 * 2.5 = 50.
	var dealt_normal: float = wp.hit(20.0, _world)
	var expected_normal: float = 20.0 * Tune.data.weakpoint_multiplier
	if not is_equal_approx(dealt_normal, expected_normal):
		fail("normal weakpoint hit dealt %.2f, expected %.2f" % [dealt_normal, expected_normal])
	if damaged_events.size() != 1 or not bool(damaged_events[0][1]) or not is_equal_approx(float(damaged_events[0][0]), expected_normal):
		fail("expected enemy.damaged with is_weakpoint=true and damage %.2f, got %s" % [expected_normal, damaged_events])

	# Apply stagger with 2.0x extra weakpoint multiplier -> 20 * 2.5 * 2.0 = 100.
	enemy.apply_stagger(0.25, 2.0)
	if not enemy.is_staggered():
		fail("enemy should be staggered after apply_stagger")
	var expected_stagger_mult: float = Tune.data.weakpoint_multiplier * 2.0
	if not is_equal_approx(enemy.get_weakpoint_multiplier(), expected_stagger_mult):
		fail("staggered weakpoint multiplier %.2f, expected %.2f" % [enemy.get_weakpoint_multiplier(), expected_stagger_mult])

	var dealt_stagger_wp: float = wp.hit(20.0, _world)
	if not is_equal_approx(dealt_stagger_wp, 20.0 * expected_stagger_mult):
		fail("staggered weakpoint hit dealt %.2f, expected %.2f" % [dealt_stagger_wp, 20.0 * expected_stagger_mult])

	# Body hit during stagger does NOT receive the weakpoint multiplier.
	var dealt_stagger_body: float = enemy.damageable.apply_damage(20.0, _world, false)
	if not is_equal_approx(dealt_stagger_body, 20.0):
		fail("body hit during stagger dealt %.2f, expected 20.0" % dealt_stagger_body)

	# Wait out weakpoint hit-stop before ticking stagger expiry at normal time_scale.
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)

	# Wait for stagger to expire (~0.25 s = 15 physics frames; wait 22).
	await _ticks(22)
	if enemy.is_staggered():
		fail("stagger should have expired after 0.25 s")
	var dealt_after: float = wp.hit(20.0, _world)
	if not is_equal_approx(dealt_after, expected_normal):
		fail("post-stagger weakpoint hit dealt %.2f, expected %.2f" % [dealt_after, expected_normal])

	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	_cleanup_world()


func test_explosion_knockback_radial_and_falloff() -> void:
	_setup_world()
	_add_floor()

	var near_enemy: EnemyBase = _spawn_enemy("Near", Vector3(2.0, 0.0, 0.0), 100.0)
	var heavy_enemy: EnemyBase = _spawn_enemy("Heavy", Vector3(-2.0, 0.0, 0.0), 500.0)
	heavy_enemy.knockback_resistance = 0.5
	var far_enemy: EnemyBase = _spawn_enemy("Far", Vector3(20.0, 0.0, 0.0), 100.0)
	await _ticks(3)

	var start_x: float = near_enemy.global_position.x
	Events.explosion.emit(Vector3.ZERO, 6.0, 14.0, _world)

	if near_enemy.knockback_velocity.x <= 1.0:
		fail("near enemy should be pushed along +X, got %s" % near_enemy.knockback_velocity)
	if near_enemy.knockback_velocity.y <= 0.5:
		fail("near enemy should receive upward knockback bias, got %s" % near_enemy.knockback_velocity)
	if heavy_enemy.knockback_velocity.x >= -0.5:
		fail("heavy enemy at -X should be pushed along -X, got %s" % heavy_enemy.knockback_velocity)
	if not is_equal_approx(absf(heavy_enemy.knockback_velocity.x), absf(near_enemy.knockback_velocity.x) * 0.5):
		fail("50%% knockback resistance should halve impulse: near=%s heavy=%s" % [
			near_enemy.knockback_velocity, heavy_enemy.knockback_velocity])
	if far_enemy.knockback_velocity != Vector3.ZERO:
		fail("enemy outside blast radius should take zero knockback, got %s" % far_enemy.knockback_velocity)

	await _ticks(15)
	if near_enemy.global_position.x <= start_x + 0.3:
		fail("near enemy did not displace under knockback: start=%.2f now=%.2f" % [start_x, near_enemy.global_position.x])

	_cleanup_world()


func test_enemy_killed_emitted_once_and_clean_death_cleanup() -> void:
	_setup_world()
	var prev_delay: float = Tune.data.enemy_death_cleanup_delay_s
	Tune.data.enemy_death_cleanup_delay_s = 0.12

	var wp_victim: EnemyBase = _spawn_enemy("WPVictim", Vector3(-2.0, 0.0, -5.0), 60.0)
	var body_victim: EnemyBase = _spawn_enemy("BodyVictim", Vector3(2.0, 0.0, -5.0), 50.0)
	var wp: EnemyWeakpoint = wp_victim.get_weakpoints()[0]
	await _ticks(2)

	# Lethal weakpoint hit (30 * 2.5 = 75 -> clamped to 60).
	var dealt_wp: float = wp.hit(30.0, _world)
	if not is_equal_approx(dealt_wp, 60.0):
		fail("lethal weakpoint hit should clamp dealt to 60.0, got %.2f" % dealt_wp)
	# Extra damage after death must do nothing and must not double-emit enemy_killed.
	var overkill: float = wp_victim.damageable.apply_damage(50.0, _world, true)
	if overkill != 0.0:
		fail("dead enemy should return 0.0 dealt on subsequent hits")
	if wp_victim.collision_layer != 0 or wp_victim.is_in_group(EnemyBase.ENEMY_GROUP):
		fail("dead enemy should immediately disable collision and leave enemy group")

	# Lethal body hit.
	body_victim.damageable.apply_damage(80.0, _world, false)

	if _kills.size() != 2:
		fail("expected exactly 2 enemy_killed signals, got %d: %s" % [_kills.size(), _kills])
	else:
		if _kills[0][0] != wp_victim or not _kills[0][1]:
			fail("expected first kill to be wp_victim with by_weakpoint=true, got %s" % [_kills[0]])
		if _kills[1][0] != body_victim or _kills[1][1]:
			fail("expected second kill to be body_victim with by_weakpoint=false, got %s" % [_kills[1]])

	# Wait out weakpoint hit-stop before ticking death cleanup delay.
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)

	# Wait for cleanup delay (0.12 s ~ 8 ticks; wait 16 ticks + process frame).
	await _ticks(16)
	var tree := Engine.get_main_loop() as SceneTree
	await tree.process_frame
	if is_instance_valid(wp_victim) or is_instance_valid(body_victim):
		fail("dead enemies should be freed after enemy_death_cleanup_delay_s")

	Tune.data.enemy_death_cleanup_delay_s = prev_delay
	_cleanup_world()


func test_parry_tell_lifecycle_and_stagger_cancel() -> void:
	_setup_world()
	var enemy: EnemyBase = _spawn_enemy("ParryTest", Vector3(0.0, 0.0, -5.0), 100.0)
	var claw_mesh := MeshInstance3D.new()
	claw_mesh.mesh = BoxMesh.new()
	enemy.add_child(claw_mesh)
	var tell := ParryTell.new()
	tell.target_meshes = [claw_mesh]
	enemy.add_child(tell)
	enemy.register_parry_tell(tell)
	await _ticks(2)

	enemy.start_parry_tell(0.5)
	if not enemy.is_parry_tell_active():
		fail("parry tell should be active after start_parry_tell")
	if claw_mesh.material_overlay == null:
		fail("parry tell should apply cyan material_overlay to target mesh")

	# Stagger immediately cancels parry tell and restores overlay.
	enemy.apply_stagger(1.0, 2.0)
	if enemy.is_parry_tell_active():
		fail("stagger must immediately cancel active parry tell")
	if claw_mesh.material_overlay != null:
		fail("stopping parry tell must restore previous material_overlay")
	enemy.start_parry_tell(0.5)
	if enemy.is_parry_tell_active():
		fail("staggered enemy must not start a parry tell")

	enemy.end_stagger()
	enemy.start_parry_tell(0.08)
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in 15:
		await tree.process_frame
	if enemy.is_parry_tell_active():
		fail("short parry tell should finish automatically")

	_cleanup_world()


func test_proof_scene_loads_and_shows_all_four_states() -> void:
	if not ResourceLoader.exists(PROOF_SCENE):
		fail("%s does not exist" % PROOF_SCENE)
		return
	var tree := Engine.get_main_loop() as SceneTree
	var inst: Node = (load(PROOF_SCENE) as PackedScene).instantiate()
	tree.root.add_child(inst)
	await _ticks(3)

	var idle_e: EnemyBase = inst.get("idle_enemy") as EnemyBase
	var wp_e: EnemyBase = inst.get("weakpoint_enemy") as EnemyBase
	var parry_e: EnemyBase = inst.get("parry_tell_enemy") as EnemyBase
	var stag_e: EnemyBase = inst.get("stagger_enemy") as EnemyBase

	if idle_e == null or wp_e == null or parry_e == null or stag_e == null:
		fail("proof scene did not populate all four EnemyBase mannequins")
	else:
		if not idle_e.is_alive() or idle_e.is_staggered() or idle_e.is_parry_tell_active():
			fail("idle mannequin in unexpected state")
		if wp_e.get_weakpoints().is_empty():
			fail("weakpoint mannequin missing EnemyWeakpoint")
		if not parry_e.is_parry_tell_active():
			fail("parry tell mannequin should have active cyan parry tell")
		if not stag_e.is_staggered() or stag_e.get_weakpoint_multiplier() < 4.9:
			fail("stagger mannequin should be staggered with >=5x weakpoint multiplier")

	inst.get_parent().remove_child(inst)
	inst.free()


func _setup_world() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_world.name = "EnemyBaseTestWorld"
	tree.root.add_child(_world)
	_hits.clear()
	_kills.clear()
	Events.hit_landed.connect(_on_hit_landed)
	Events.enemy_killed.connect(_on_enemy_killed)


func _cleanup_world() -> void:
	if Events.hit_landed.is_connected(_on_hit_landed):
		Events.hit_landed.disconnect(_on_hit_landed)
	if Events.enemy_killed.is_connected(_on_enemy_killed):
		Events.enemy_killed.disconnect(_on_enemy_killed)
	if _world != null and is_instance_valid(_world):
		if _world.get_parent() != null:
			_world.get_parent().remove_child(_world)
		_world.free()
	_world = null


func _add_floor() -> void:
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100.0, 1.0, 100.0)
	col.shape = box
	floor_body.add_child(col)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_world.add_child(floor_body)


func _spawn_enemy(enemy_name: String, pos: Vector3, hp: float) -> EnemyBase:
	var e := EnemyBase.new()
	e.name = enemy_name
	e.position = pos
	e.max_health = hp

	var body_col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	body_col.shape = cap
	body_col.position = Vector3(0.0, 0.9, 0.0)
	e.add_child(body_col)

	var wp: EnemyWeakpoint = EnemyWeakpoint.create_area()
	wp.name = "Weakpoint"
	wp.weakpoint_id = &"mask"
	wp.position = Vector3(0.0, 1.6, 0.0)
	var wp_mesh := MeshInstance3D.new()
	wp_mesh.mesh = BoxMesh.new()
	wp.add_child(wp_mesh)
	e.add_child(wp)

	_world.add_child(e)
	return e


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _on_hit_landed(
	target: Node,
	point: Vector3,
	normal: Vector3,
	damage: float,
	is_weakpoint: bool,
	is_rage_shot: bool,
) -> void:
	_hits.append([target, point, normal, damage, is_weakpoint, is_rage_shot])


func _on_enemy_killed(enemy: Node, by_weakpoint: bool) -> void:
	_kills.append([enemy, by_weakpoint])
