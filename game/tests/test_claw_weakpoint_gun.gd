extends RefCounted
## Headless tests for Task #222:
## Real Multi-F Gun firing at a Jackal Claw's mask (weakpoint hit) and body (body hit),
## capsule pass-through onto an interior EnemyWeakpoint, single hit_landed / enemy_killed
## emission, and JackalClaw inheritance from EnemyBase.

const PLAYER_SCENE := "res://player/player.tscn"
const CLAW_SCENE := "res://enemies/jackal_claw/jackal_claw.tscn"
const POUNCER_SCENE := "res://enemies/jackal_pouncer/jackal_pouncer.tscn"
const EnemyBaseScript := preload("res://enemies/base/enemy_base.gd")
const EnemyWeakpointScript := preload("res://enemies/base/enemy_weakpoint.gd")
const EnemyWeakpointHurtboxScript := preload("res://enemies/base/enemy_weakpoint_hurtbox.gd")
const DamageableScript := preload("res://combat/damageable.gd")
const HurtboxScript := preload("res://combat/hurtbox.gd")

var _failed: Array[String] = []
var _world: Node3D
var _hits: Array = [] # [target, point, normal, damage, is_weakpoint, is_rage_shot]
var _kills: Array = [] # [enemy, by_weakpoint]


func fail(msg: String) -> void:
	_failed.append(msg)


func test_jackal_claw_extends_enemy_base_and_uses_damage_contract() -> void:
	_setup_world()
	var claw: Node3D = (load(CLAW_SCENE) as PackedScene).instantiate()
	claw.set("ai_enabled", false)
	_world.add_child(claw)
	await _ticks(2)

	if not (claw is EnemyBaseScript):
		fail("JackalClaw must extend EnemyBase")

	var dmg: DamageableScript = DamageableScript.find_on(claw)
	if dmg == null:
		fail("JackalClaw missing direct child Damageable")
	else:
		if not dmg.has_hurtboxes:
			fail("JackalClaw Damageable.has_hurtboxes should be true")
		if not is_equal_approx(dmg.max_health, Tune.data.jackal_claw_max_health):
			fail("Damageable.max_health %.1f != jackal_claw_max_health %.1f" % [
				dmg.max_health, Tune.data.jackal_claw_max_health])

	var body_hb: Node = claw.get_node_or_null(^"BodyHurtbox")
	if body_hb == null or not (body_hb is HurtboxScript) or bool(body_hb.get(&"is_weakpoint")):
		fail("JackalClaw missing non-weakpoint BodyHurtbox")

	var mask_wp: Node = claw.get_node_or_null(^"MaskHitbox")
	if mask_wp == null or not (mask_wp is EnemyWeakpointHurtboxScript) or not (mask_wp is HurtboxScript) or not bool(mask_wp.get(&"is_weakpoint")):
		fail("JackalClaw missing EnemyWeakpointHurtbox/Hurtbox MaskHitbox with is_weakpoint=true")

	if claw is EnemyBaseScript and (claw as EnemyBaseScript).get_parry_tells().size() < 2:
		fail("JackalClaw should register shared ParryTell nodes for its 2-swipe combo")

	await _cleanup_world()


func test_multi_f_mask_shot_hits_weakpoint_and_kills_once() -> void:
	_setup_world()
	var player: Node3D = _spawn_player()
	var claw: Node3D = _spawn_claw(Vector3(0.0, 0.0, -6.0))
	await _ticks(4)

	var mask: Node3D = claw.get_node(^"MaskHitbox") as Node3D
	_aim_player_at(player, mask.global_position)
	await _ticks(2)

	await _shoot_pistol()

	var mask_damage: float = Tune.data.pistol_damage * Tune.data.weakpoint_multiplier
	if _hits.size() != 1:
		fail("expected exactly 1 hit_landed for mask shot, got %d: %s" % [_hits.size(), _hits])
	else:
		var h: Array = _hits[0]
		if h[0] != claw or not bool(h[4]) or not is_equal_approx(float(h[3]), mask_damage):
			fail("expected weakpoint hit on claw for %.1f dmg, got %s" % [mask_damage, h])
	if not _kills.is_empty():
		fail("one pistol mask shot must not kill a Claw: %s" % [_kills])

	# The second mask shot finishes it.
	_aim_player_at(player, mask.global_position)
	await _ticks(2)
	await _shoot_pistol()

	if _kills.size() != 1 or _kills[0] != [claw, true]:
		fail("expected exactly 1 enemy_killed(claw, true), got %s" % [_kills])

	if not bool(claw.get(&"is_dead")) or not is_equal_approx(float(claw.get(&"health")), 0.0):
		fail("expected claw dead at 0 HP after pistol mask shot, got dead=%s hp=%s" % [claw.get(&"is_dead"), claw.get(&"health")])

	await _cleanup_world()


func test_multi_f_body_shot_hits_body_not_weakpoint() -> void:
	_setup_world()
	var player: Node3D = _spawn_player()
	var claw: Node3D = _spawn_claw(Vector3(0.0, 0.0, -6.0))
	await _ticks(4)

	# Aim at lower torso/pelvis (y = 0.55 m), cleanly below the mask sphere (bottom at y = 0.96 m).
	_aim_player_at(player, claw.global_position + Vector3(0.0, 0.55, 0.0))
	await _ticks(2)

	await _shoot_pistol()

	var expected_body: float = Tune.data.pistol_damage
	if _hits.size() != 1:
		fail("expected exactly 1 hit_landed for body shot, got %d: %s" % [_hits.size(), _hits])
	else:
		var h: Array = _hits[0]
		if h[0] != claw or bool(h[4]) or not is_equal_approx(float(h[3]), expected_body):
			fail("expected non-weakpoint body hit on claw for %.1f dmg, got %s" % [expected_body, h])

	if not _kills.is_empty():
		fail("single body shot should not kill a Jackal Claw: %s" % [_kills])
	if not is_equal_approx(float(claw.get(&"health")), Tune.data.jackal_claw_max_health - expected_body):
		fail("expected %.1f HP left after body shot, got %s" % [
			Tune.data.jackal_claw_max_health - expected_body, claw.get(&"health")])

	# The third body shot finishes the Claw with by_weakpoint=false and emits enemy_killed once.
	await _shoot_pistol()
	_hits.clear()
	await _shoot_pistol()
	if _hits.size() != 1 or bool(_hits[0][4]):
		fail("third body shot hit_landed unexpected: %s" % [_hits])
	if _kills.size() != 1 or _kills[0] != [claw, false]:
		fail("expected exactly 1 enemy_killed(claw, false), got %s" % [_kills])

	await _cleanup_world()


func test_multi_f_reaches_weakpoint_inside_enemy_base_capsule() -> void:
	_setup_world()
	_spawn_player()

	# Build an EnemyBase whose weakpoint sits completely INSIDE its movement capsule.
	var enemy := EnemyBaseScript.new()
	enemy.name = "InteriorWeakpointEnemy"
	enemy.position = Vector3(0.0, 0.0, -6.0)
	enemy.max_health = 100.0
	enemy.apply_gravity = false
	enemy.auto_cleanup_on_death = false

	var cap_col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.75
	cap.height = 2.4
	cap_col.shape = cap
	cap_col.position = Vector3(0.0, 1.2, 0.0)
	enemy.add_child(cap_col)

	var wp := EnemyWeakpointScript.create_area()
	wp.name = "InnerWeakpoint"
	wp.position = Vector3(0.0, 1.7, 0.0)
	var wp_col := CollisionShape3D.new()
	var wp_sphere := SphereShape3D.new()
	wp_sphere.radius = 0.28
	wp_col.shape = wp_sphere
	wp.add_child(wp_col)
	enemy.add_child(wp)

	_world.add_child(enemy)
	await _ticks(4)

	await _shoot_pistol()
	var expected_wp: float = Tune.data.pistol_damage * Tune.data.weakpoint_multiplier
	if _hits.size() != 1 or _hits[0][0] != enemy or not bool(_hits[0][4]) or not is_equal_approx(float(_hits[0][3]), expected_wp):
		fail("Multi-F should pass through EnemyBase capsule onto inner weakpoint: got %s" % [_hits])
	if not is_equal_approx(enemy.health, 100.0 - expected_wp):
		fail("expected %.1f HP left, got %.1f" % [100.0 - expected_wp, enemy.health])

	# Second shot kills and emits enemy_killed once.
	_hits.clear()
	await _shoot_pistol()
	if _kills.size() != 1 or _kills[0] != [enemy, true]:
		fail("expected exactly 1 enemy_killed(enemy, true), got %s" % [_kills])

	await _cleanup_world()


func test_staggered_claw_multi_f_mask_shot_uses_stagger_multiplier() -> void:
	_setup_world()
	var player: Node3D = _spawn_player()
	var claw: Node3D = _spawn_claw(Vector3(0.0, 0.0, -6.0))
	(claw as EnemyBaseScript).max_health = 200.0
	(claw as EnemyBaseScript).reset_health()
	await _ticks(4)

	(claw as EnemyBaseScript).apply_stagger(1.5, 2.0)
	var mask: Node3D = claw.get_node(^"MaskHitbox") as Node3D
	_aim_player_at(player, mask.global_position)
	await _ticks(2)

	await _shoot_pistol()
	var expected: float = Tune.data.pistol_damage * Tune.data.weakpoint_multiplier * 2.0
	if _hits.size() != 1 or not bool(_hits[0][4]) or not is_equal_approx(float(_hits[0][3]), expected):
		fail("expected staggered weakpoint shot to report %.1f dmg, got %s" % [expected, _hits])
	if not is_equal_approx(float(claw.get(&"health")), 200.0 - expected):
		fail("expected %.1f HP left after staggered mask shot, got %s" % [200.0 - expected, claw.get(&"health")])

	await _cleanup_world()


func test_multi_f_hits_pouncer_body_and_volatile_bottle() -> void:
	_setup_world()
	var player: Node3D = _spawn_player()
	var pouncer: Node3D = (load(POUNCER_SCENE) as PackedScene).instantiate()
	pouncer.set("ai_enabled", false)
	pouncer.set("auto_cleanup_on_death", false)
	pouncer.position = Vector3(0.0, 0.0, -6.0)
	pouncer.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_world.add_child(pouncer)
	await _ticks(4)

	# Body shot hits BodyHurtbox (non-weakpoint).
	_aim_player_at(player, pouncer.global_position + Vector3(0.0, 0.7, 0.0))
	await _ticks(2)
	await _shoot_pistol()
	if _hits.size() != 1 or _hits[0][0] != pouncer or bool(_hits[0][4]) \
			or not is_equal_approx(float(_hits[0][3]), Tune.data.pistol_damage):
		fail("expected Pouncer body hit for %.1f dmg, got %s" % [Tune.data.pistol_damage, _hits])
	if not is_equal_approx(float(pouncer.get(&"health")), Tune.data.pouncer_health - Tune.data.pistol_damage):
		fail("unexpected Pouncer HP after body hit: %s" % pouncer.get(&"health"))

	# Crouch + bottle shot triggers volatile bottle burst (weakpoint hit, deferred single kill).
	_hits.clear()
	_kills.clear()
	pouncer.call(&"start_crouch")
	await _ticks(2)
	var bottle: Node3D = pouncer.find_child("BottleL", true, false) as Node3D
	_aim_player_at(player, bottle.global_position + bottle.global_basis.y * 0.55)
	await _ticks(2)
	await _shoot_pistol()
	if _hits.size() != 1 or _hits[0][0] != pouncer or not bool(_hits[0][4]):
		fail("expected Pouncer bottle weakpoint hit_landed once, got %s" % [_hits])
	if not _kills.is_empty():
		fail("Pouncer corkscrew kill should wait until explosion, got %s" % [_kills])

	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	await _ticks(int(Tune.data.pouncer_corkscrew_s * 60.0) + 6)
	if _kills.size() != 1 or _kills[0] != [pouncer, true]:
		fail("expected single enemy_killed(pouncer, true) on explosion, got %s" % [_kills])

	await _cleanup_world()


func _setup_world() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	_world.name = "ClawWeakpointGunTestWorld"
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60.0, 1.0, 60.0)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_world.add_child(floor_body)
	tree.root.add_child(_world)
	_hits.clear()
	_kills.clear()
	Events.hit_landed.connect(_on_hit)
	Events.enemy_killed.connect(_on_kill)


func _cleanup_world() -> void:
	Input.action_release(&"fire")
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	if Events.hit_landed.is_connected(_on_hit):
		Events.hit_landed.disconnect(_on_hit)
	if Events.enemy_killed.is_connected(_on_kill):
		Events.enemy_killed.disconnect(_on_kill)
	if _world != null and is_instance_valid(_world):
		if _world.get_parent() != null:
			_world.get_parent().remove_child(_world)
		_world.free()
	_world = null


func _spawn_player() -> Node3D:
	var player: Node3D = (load(PLAYER_SCENE) as PackedScene).instantiate()
	_world.add_child(player)
	return player


func _spawn_claw(at: Vector3) -> Node3D:
	var claw: Node3D = (load(CLAW_SCENE) as PackedScene).instantiate()
	claw.set("ai_enabled", false)
	claw.set("auto_cleanup_on_death", false)
	claw.position = at
	# Face +Z toward the player at origin.
	claw.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	_world.add_child(claw)
	return claw


func _aim_player_at(player: Node3D, target_world_pos: Vector3) -> void:
	var cam := player.find_children("*", "Camera3D", true, false)[0] as Camera3D
	var to_target: Vector3 = target_world_pos - cam.global_position
	var flat_dist: float = Vector2(to_target.x, to_target.z).length()
	var desired_pitch: float = atan2(to_target.y, flat_dist)
	var desired_yaw: float = atan2(-to_target.x, -to_target.z)
	var cur_yaw: float = player.rotation.y
	var cur_pitch: float = cam.rotation.x
	var d_yaw_deg: float = rad_to_deg(wrapf(cur_yaw - desired_yaw, -PI, PI))
	var d_pitch_deg: float = rad_to_deg(desired_pitch - cur_pitch)
	player.call(&"look", Vector2(d_yaw_deg, d_pitch_deg))


func _shoot_pistol() -> void:
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	await _ticks(25)
	Input.action_press(&"fire")
	await _ticks(1)
	Input.action_release(&"fire")
	await _ticks(1)


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout


func _on_hit(target: Node, point: Vector3, normal: Vector3, damage: float, weak: bool, rage: bool) -> void:
	_hits.append([target, point, normal, damage, weak, rage])


func _on_kill(enemy: Node, by_weakpoint: bool) -> void:
	_kills.append([enemy, by_weakpoint])
