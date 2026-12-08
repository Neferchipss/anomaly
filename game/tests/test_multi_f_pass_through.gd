extends RefCounted
## Multi-F `_passes_through()` rules:
## - A body in group `enemy` with both `apply_damage` and Hurtboxes passes shots through to the Hurtbox inside it.
## - A body with `apply_damage` and Hurtboxes that is NOT in group `enemy` still takes hits on its own body.
## - A body without `apply_damage` that has Hurtboxes still passes shots through to its Hurtbox.
## - An Area3D that defines `apply_damage` (and has no Hurtboxes) takes hits directly instead of being skipped.

const DamageableScript := preload("res://combat/damageable.gd")
const HurtboxScript := preload("res://combat/hurtbox.gd")
const PlayerScene := preload("res://player/player.tscn")


class BodyWithApplyDamage extends CharacterBody3D:
	var body_hits: int = 0
	var body_damage: float = 0.0
	var last_source: Node = null

	func apply_damage(amount: float, source: Node) -> void:
		body_hits += 1
		body_damage += amount
		last_source = source


class AreaWithApplyDamage extends Area3D:
	var area_hits: int = 0
	var area_damage: float = 0.0

	func apply_damage(amount: float, _source: Node) -> void:
		area_hits += 1
		area_damage += amount


var _failed: Array[String] = []
var _hits: Array = [] # [target, damage, is_weakpoint]
var _world: Node3D = null


func fail(msg: String) -> void:
	_failed.append(msg)


func test_enemy_body_with_apply_damage_passes_through_to_weakpoint_hurtbox() -> void:
	_setup()
	_spawn_player()

	var target := BodyWithApplyDamage.new()
	target.position = Vector3(0.0, Tune.data.player_eye_height_m, -6.0)
	target.add_to_group(&"enemy")
	_add_sphere(target, 1.0)
	_world.add_child(target)

	var health: DamageableScript = _add_damageable(target, 100.0)
	_add_hurtbox(target, true, Vector3.ZERO, 0.25)

	if not target.is_in_group(&"enemy") or not target.has_method(&"apply_damage") or not health.has_hurtboxes:
		fail("precondition failed: enemy=%s apply_damage=%s has_hurtboxes=%s" % [
			target.is_in_group(&"enemy"), target.has_method(&"apply_damage"), health.has_hurtboxes
		])

	await _shoot_once()

	var expected_damage: float = Tune.data.pistol_damage * Tune.data.weakpoint_multiplier
	if target.body_hits != 0 or not is_zero_approx(target.body_damage):
		fail("enemy body apply_damage should not fire; got %d hits / %s dmg" % [target.body_hits, target.body_damage])
	if not is_equal_approx(health.health, 100.0 - expected_damage):
		fail("expected Damageable health %s, got %s" % [100.0 - expected_damage, health.health])
	if _hits.size() != 1 or _hits[0][0] != target or not is_equal_approx(float(_hits[0][1]), expected_damage) or _hits[0][2] != true:
		fail("expected weakpoint hit_landed [%s, %s, true], got %s" % [target, expected_damage, _hits])

	await _done()


func test_non_enemy_body_with_apply_damage_and_hurtboxes_hits_body() -> void:
	_setup()
	_spawn_player()

	var target := BodyWithApplyDamage.new()
	target.position = Vector3(0.0, Tune.data.player_eye_height_m, -6.0)
	_add_sphere(target, 1.0)
	_world.add_child(target)

	var health: DamageableScript = _add_damageable(target, 100.0)
	_add_hurtbox(target, true, Vector3.ZERO, 0.25)

	if target.is_in_group(&"enemy") or not target.has_method(&"apply_damage") or not health.has_hurtboxes:
		fail("precondition failed: enemy=%s apply_damage=%s has_hurtboxes=%s" % [
			target.is_in_group(&"enemy"), target.has_method(&"apply_damage"), health.has_hurtboxes
		])

	await _shoot_once()

	var expected_damage: float = Tune.data.pistol_damage
	if target.body_hits != 1 or not is_equal_approx(target.body_damage, expected_damage):
		fail("expected non-enemy body hit (1 hit, %s dmg), got %d hits / %s dmg" % [
			expected_damage, target.body_hits, target.body_damage
		])
	if not is_equal_approx(health.health, 100.0):
		fail("inner Hurtbox should not have been hit; Damageable health is %s" % health.health)
	if _hits.size() != 1 or _hits[0][0] != target or not is_equal_approx(float(_hits[0][1]), expected_damage) or _hits[0][2] != false:
		fail("expected body hit_landed [%s, %s, false], got %s" % [target, expected_damage, _hits])

	await _done()


func test_plain_body_without_apply_damage_still_passes_through_to_hurtbox() -> void:
	_setup()
	_spawn_player()

	var target := CharacterBody3D.new()
	target.position = Vector3(0.0, Tune.data.player_eye_height_m, -6.0)
	_add_sphere(target, 1.0)
	_world.add_child(target)

	var health: DamageableScript = _add_damageable(target, 100.0)
	_add_hurtbox(target, true, Vector3.ZERO, 0.25)

	await _shoot_once()

	var expected_damage: float = Tune.data.pistol_damage * Tune.data.weakpoint_multiplier
	if not is_equal_approx(health.health, 100.0 - expected_damage):
		fail("expected Damageable health %s, got %s" % [100.0 - expected_damage, health.health])
	if _hits.size() != 1 or _hits[0][0] != target or not is_equal_approx(float(_hits[0][1]), expected_damage) or _hits[0][2] != true:
		fail("expected weakpoint hit_landed [%s, %s, true], got %s" % [target, expected_damage, _hits])

	await _done()


func test_area_with_apply_damage_is_hit_directly() -> void:
	_setup()
	_spawn_player()

	var area := AreaWithApplyDamage.new()
	area.position = Vector3(0.0, Tune.data.player_eye_height_m, -6.0)
	_add_sphere(area, 0.6)
	_world.add_child(area)

	await _shoot_once()

	var expected_damage: float = Tune.data.pistol_damage
	if area.area_hits != 1 or not is_equal_approx(area.area_damage, expected_damage):
		fail("expected Area3D apply_damage hit (1 hit, %s dmg), got %d hits / %s dmg" % [
			expected_damage, area.area_hits, area.area_damage
		])
	if _hits.size() != 1 or _hits[0][0] != area or not is_equal_approx(float(_hits[0][1]), expected_damage) or _hits[0][2] != false:
		fail("expected area hit_landed [%s, %s, false], got %s" % [area, expected_damage, _hits])

	await _done()


func _setup() -> void:
	_hits.clear()
	Input.action_release(&"fire")
	_world = Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(_world)
	Events.hit_landed.connect(_on_hit)


func _done() -> void:
	Input.action_release(&"fire")
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.05)
	if Events.hit_landed.is_connected(_on_hit):
		Events.hit_landed.disconnect(_on_hit)
	if _world != null:
		if _world.get_parent() != null:
			_world.get_parent().remove_child(_world)
		_world.free()
		_world = null


func _spawn_player() -> Node3D:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(50.0, 1.0, 50.0)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	_world.add_child(floor_body)

	var player: Node3D = PlayerScene.instantiate()
	_world.add_child(player)
	return player


func _add_damageable(parent: Node, max_health: float) -> DamageableScript:
	var node: DamageableScript = DamageableScript.new()
	node.max_health = max_health
	parent.add_child(node)
	return node


func _add_hurtbox(parent: Node, weak: bool, at: Vector3, radius: float) -> Area3D:
	var area := Area3D.new()
	area.set_script(HurtboxScript)
	area.set(&"is_weakpoint", weak)
	area.position = at
	_add_sphere(area, radius)
	parent.add_child(area)
	return area


func _add_sphere(body: CollisionObject3D, radius: float) -> void:
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = radius
	shape.shape = sphere
	body.add_child(shape)


func _shoot_once() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.02)
	for i: int in 3:
		await tree.physics_frame
	Input.action_press(&"fire")
	await tree.physics_frame
	Input.action_release(&"fire")
	await tree.physics_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout


func _on_hit(target: Node, _point: Vector3, _normal: Vector3, damage: float, weak: bool, _rage: bool) -> void:
	_hits.append([target, damage, weak])
