extends RefCounted
## #1564: a parry kill drops a satchel only once the satchel is unlocked. While it is locked the kill
## drops nothing and spends no cooldown; unlocked, the same kill drops one. Real Player and Claws.

const PLAYER := "res://player/player.tscn"
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []
var _world: Node3D
var _player: CharacterBody3D
var _parry: Node
var _drops: Node
var _pool: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func test_locked_satchel_drops_nothing_and_keeps_the_cooldown() -> void:
	await _setup()
	var unlocks: ToolUnlocks = _player.get_node(^"ToolUnlocks")
	var none: Array[StringName] = []
	unlocks.start_with(none)
	var first: Node3D = await _parried_claw(Vector3(0, 0, -2.4))
	if first == null:
		_done()
		return
	_kill(first)
	await _ticks(2)
	_expect_satchels(0, "after a parry kill with the satchel locked")
	if float(_drops.get(&"cooldown_left")) != 0.0:
		fail("a locked satchel must not spend the drop cooldown, cooldown_left=%.2f" % float(_drops.get(&"cooldown_left")))
	unlocks.unlock(ToolUnlocks.SATCHEL)
	var second: Node3D = await _parried_claw(Vector3(1.0, 0, -2.4))
	if second == null:
		_done()
		return
	_kill(second)
	await _ticks(2)
	_expect_satchels(1, "after a parry kill with the satchel unlocked")
	_done()


func _spawn_claw(at: Vector3) -> Node3D:
	var claw: Node3D = ClawScene.instantiate()
	claw.position = at
	_world.add_child(claw)
	claw.call(&"set_attack_token_pool", _pool)
	claw.call(&"set_target", _player)
	return claw


## A Claw whose cyan swipe tell the player parries, leaving it staggered.
func _parried_claw(at: Vector3) -> Node3D:
	var claw := _spawn_claw(at)
	for _i: int in 40:
		await _ticks(1)
		if bool(claw.call(&"is_parryable")):
			break
	if not bool(claw.call(&"is_parryable")):
		fail("the Claw never showed its cyan tell")
		return null
	_parry.call(&"press")
	if not _parry.call(&"intercept", 10.0, claw) or not bool(claw.call(&"is_staggered")):
		fail("the parry should stagger the Claw")
		return null
	return claw


func _kill(enemy: Node3D) -> void:
	enemy.call(&"apply_damage", 100000.0, _player)


func _expect_satchels(count: int, why: String) -> void:
	var found := 0
	for child: Node in _drops.get_children():
		if child.get(&"pickup_kind") == &"satchel":
			found += 1
	if found != count:
		fail("%d satchels on the floor %s, expected %d" % [found, why, count])


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for pool: Node in tree.get_nodes_in_group(PoolScript.POOL_GROUP):
		pool.call(&"clear_all")
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_pool = PoolScript.new()
	_pool.name = "AttackTokenPool"
	_pool.allow_when_no_camera = true
	_world.add_child(_pool)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	_parry = _player.get_node(^"Abilities/Parry")
	_drops = _player.get_node(^"SatchelDrops")
	await _ticks(10)


func _done() -> void:
	Engine.time_scale = 1.0
	_world.get_parent().remove_child(_world)
	_world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for _i: int in count:
		await tree.physics_frame
