extends RefCounted
## #1633: a crashing Scrap Kite only hurts enemies it can reach. An enemy inside the crash radius
## but behind a wall takes no damage and no knockback; an enemy in the open takes the full
## `kite_crash_damage`. The floor the Kite lands on never blocks the blast.

const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const KiteScript := preload("res://enemies/scrap_kite/scrap_kite.gd")
const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const PoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []


class DummyEnemy:
	extends Node3D
	var damage_taken: float = 0.0

	func _ready() -> void:
		add_to_group(&"enemy")

	func apply_damage(amount: float, _source: Node = null) -> void:
		damage_taken += amount


class DummyTarget:
	extends Node3D
	var damage_taken: float = 0.0

	func apply_damage(amount: float, _source: Node = null) -> void:
		damage_taken += amount


func fail(msg: String) -> void:
	_failed.append(msg)


func test_wall_shields_an_enemy_from_the_crash() -> void:
	var root := _make_arena()
	# a wall between the crash point and the enemies on +x
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 4.0, 6.0)
	shape.shape = box
	wall.add_child(shape)
	wall.position = Vector3(1.2, 2.0, 0.0)
	root.add_child(wall)
	var player := DummyTarget.new()
	player.position = Vector3(0.0, 0.0, 12.0)
	root.add_child(player)
	var open := DummyEnemy.new()
	open.position = Vector3(-1.6, 0.0, 0.0)
	root.add_child(open)
	var hidden := DummyEnemy.new()
	hidden.position = Vector3(2.0, 0.0, 0.0)
	root.add_child(hidden)
	var pouncer: EnemyBase = PouncerScene.instantiate()
	pouncer.set(&"ai_enabled", false)
	pouncer.position = Vector3(2.0, 0.0, 1.0)
	root.add_child(pouncer)
	var kite: KiteScript = KiteScene.instantiate()
	kite.ai_enabled = false
	kite.position = Vector3(0.0, 8.0, 0.0)
	root.add_child(kite)
	kite.set_target(player)
	await _physics_frames(3)
	var pouncer_hp: float = _health(pouncer)
	var crash := {}
	kite.crashed.connect(func(at: Vector3, hurts: bool) -> void:
		crash["at"] = at
		crash["hurts"] = hurts
		crash["kb"] = pouncer.knockback_velocity
		crash["hp"] = _health(pouncer)
	)
	(kite.find_child("LiftCore", true, false)).call(&"hit", 75.0, null)
	for _i: int in 400:
		await _physics_frames(1)
		if not crash.is_empty():
			break
	if crash.is_empty() or not crash["hurts"]:
		fail("setup: a core kill must crash and hurt enemies: %s" % crash)
		_cleanup(root)
		return
	var at: Vector3 = crash["at"]
	var origin: Vector3 = at + Vector3.DOWN * 0.6
	var radius: float = Tune.data.kite_crash_radius_m
	if (hidden.global_position + Vector3.UP).distance_to(origin) > radius \
			or pouncer.get_hit_center().distance_to(origin) > radius:
		fail("setup: the enemies behind the wall must be inside the crash radius (crash at %s)" % at)
	if not is_equal_approx(open.damage_taken, Tune.data.kite_crash_damage):
		fail("the enemy in the open should take %s, took %s" % [Tune.data.kite_crash_damage, open.damage_taken])
	if hidden.damage_taken > 0.0:
		fail("the enemy behind the wall took %s crash damage" % hidden.damage_taken)
	if (crash["kb"] as Vector3).length() > 0.0:
		fail("the Pouncer behind the wall was knocked back by %s" % crash["kb"])
	if float(crash["hp"]) < pouncer_hp:
		fail("the Pouncer behind the wall lost health: %s -> %s" % [pouncer_hp, crash["hp"]])
	if player.damage_taken > 0.0:
		fail("the crash must never hurt the player")
	await _real_seconds(Tune.data.weakpoint_hitstop_s + 0.06)
	_cleanup(root)


## An enemy's armour plate (Claw mask, Brute drum and tank, Herald crown) is a StaticBody3D, but never a wall.
func test_an_enemy_weakpoint_in_between_does_not_block_the_crash() -> void:
	var root := _make_arena()
	var enemy := DummyEnemy.new()
	enemy.position = Vector3(2.0, 0.0, 0.0)
	root.add_child(enemy)
	var plate := EnemyWeakpoint.create_static_body() as Node3D
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 4.0, 6.0)
	shape.shape = box
	plate.add_child(shape)
	plate.position = Vector3(1.2, 2.0, 0.0)
	root.add_child(plate)
	var kite: KiteScript = KiteScene.instantiate()
	kite.ai_enabled = false
	kite.position = Vector3(0.0, 8.0, 0.0)
	root.add_child(kite)
	await _physics_frames(3)
	kite.call(&"_crash_damage", Vector3(0.0, 0.3, 0.0), Vector3(0.0, 1.0, 0.0))
	if not is_equal_approx(enemy.damage_taken, Tune.data.kite_crash_damage):
		fail("an enemy behind an enemy weakpoint took %s, want %s" % [enemy.damage_taken, Tune.data.kite_crash_damage])
	_cleanup(root)


func _health(enemy: EnemyBase) -> float:
	var dmg: Node = enemy.damageable
	if dmg != null and &"health" in dmg:
		return float(dmg.get(&"health"))
	return float(enemy.get(&"health"))


func _make_arena() -> Node3D:
	_reset_tokens()
	var tree := Engine.get_main_loop() as SceneTree
	var root := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	root.add_child(floor_body)
	tree.root.add_child(root)
	return root


func _reset_tokens() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for pool: Node in tree.get_nodes_in_group(PoolScript.POOL_GROUP):
		pool.call(&"clear_all")


func _cleanup(root: Node) -> void:
	_reset_tokens()
	root.get_parent().remove_child(root)
	root.free()


func _physics_frames(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame


func _real_seconds(seconds: float) -> void:
	await (Engine.get_main_loop() as SceneTree).create_timer(seconds, true, false, true).timeout
