extends RefCounted
## #1628: a Pouncer's bursting bottle never hurts enemies through walls (DESIGN.md, Decided
## 2026-12-11: "no hits through walls"); other enemies in the way never block it.

const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")
const PouncerScript := preload("res://enemies/jackal_pouncer/jackal_pouncer.gd")
const PoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []


## An enemy with no body of its own that only counts the damage it takes.
class DummyEnemy:
	extends Node3D
	var damage_taken: float = 0.0

	func apply_damage(amount: float, _source: Node = null) -> void:
		damage_taken += amount


func fail(msg: String) -> void:
	_failed.append(msg)


func test_an_enemy_behind_a_static_wall_takes_no_damage() -> void:
	var root := _make_arena()
	var pouncer := _spawn_pouncer(root, Vector3.ZERO)
	var enemy := _spawn_dummy(root, Vector3(2.0, 0.0, 0.0))
	_add_wall(root, Vector3(1.0, 1.5, 0.0))
	await _physics_frames(3)
	pouncer.call(&"_explode")
	if enemy.damage_taken != 0.0:
		fail("an enemy 2 m away behind a static wall took %s blast damage" % enemy.damage_taken)
	_cleanup(root)


func test_an_enemy_in_the_open_takes_the_full_damage() -> void:
	var root := _make_arena()
	var pouncer := _spawn_pouncer(root, Vector3.ZERO)
	var enemy := _spawn_dummy(root, Vector3(2.0, 0.0, 0.0))
	await _physics_frames(3)
	pouncer.call(&"_explode")
	if not is_equal_approx(enemy.damage_taken, Tune.data.pouncer_explosion_damage):
		fail("an enemy 2 m away in the open took %s, want %s" % [enemy.damage_taken, Tune.data.pouncer_explosion_damage])
	_cleanup(root)


func test_another_enemy_in_between_does_not_block_the_blast() -> void:
	var root := _make_arena()
	var pouncer := _spawn_pouncer(root, Vector3.ZERO)
	var enemy := _spawn_dummy(root, Vector3(2.4, 0.0, 0.0))
	# A real Pouncer, with its body and hurtboxes, stands on the line from the blast to the enemy.
	var between := _spawn_pouncer(root, Vector3(1.2, 0.0, 0.0))
	await _physics_frames(3)
	pouncer.call(&"_explode")
	if not is_equal_approx(enemy.damage_taken, Tune.data.pouncer_explosion_damage):
		fail("an enemy behind another enemy took %s, want %s" % [enemy.damage_taken, Tune.data.pouncer_explosion_damage])
	if not between.is_dead:
		fail("the Pouncer in between, 1.2 m from the blast, must be caught too")
	_cleanup(root)


## An enemy's armour plate (Claw mask, Brute drum and tank, Herald crown) is a StaticBody3D, but never a wall.
func test_an_enemy_weakpoint_in_between_does_not_block_the_blast() -> void:
	var root := _make_arena()
	var pouncer := _spawn_pouncer(root, Vector3.ZERO)
	var enemy := _spawn_dummy(root, Vector3(2.4, 0.0, 0.0))
	var plate := EnemyWeakpoint.create_static_body() as Node3D
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 4.0, 6.0)
	shape.shape = box
	plate.add_child(shape)
	plate.position = Vector3(1.2, 1.5, 0.0)
	root.add_child(plate)
	await _physics_frames(3)
	pouncer.call(&"_explode")
	if not is_equal_approx(enemy.damage_taken, Tune.data.pouncer_explosion_damage):
		fail("an enemy behind an enemy weakpoint took %s, want %s" % [enemy.damage_taken, Tune.data.pouncer_explosion_damage])
	_cleanup(root)


func _make_arena() -> Node3D:
	_reset_tokens()
	var root := Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(80.0, 1.0, 80.0)
	shape.shape = box
	floor_body.position.y = -0.5
	floor_body.add_child(shape)
	root.add_child(floor_body)
	(Engine.get_main_loop() as SceneTree).root.add_child(root)
	return root


## A 4 m tall, 0.3 m thick wall across the X axis, centred at `at`.
func _add_wall(root: Node3D, at: Vector3) -> void:
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 4.0, 6.0)
	shape.shape = box
	wall.add_child(shape)
	wall.position = at
	root.add_child(wall)


func _spawn_pouncer(root: Node3D, at: Vector3) -> PouncerScript:
	var pouncer: PouncerScript = PouncerScene.instantiate()
	pouncer.ai_enabled = false
	pouncer.position = at
	root.add_child(pouncer)
	return pouncer


func _spawn_dummy(root: Node3D, at: Vector3) -> DummyEnemy:
	var enemy := DummyEnemy.new()
	enemy.add_to_group(&"enemy")
	enemy.position = at
	root.add_child(enemy)
	return enemy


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
