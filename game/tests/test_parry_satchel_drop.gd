extends RefCounted
## #715: a parry kill (enemy dies parry-staggered, or to its own reflected shot) drops a satchel,
## at most once per `skill_return_charge_limit_s` (the limit shared with Return Charge). Real Player, real Claw and Kite.

const PLAYER := "res://player/player.tscn"
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const KiteScene := preload("res://enemies/scrap_kite/scrap_kite.tscn")
const PoolScript := preload("res://enemies/base/attack_token_pool.gd")

var _failed: Array[String] = []
var _world: Node3D
var _player: CharacterBody3D
var _parry: Node
var _drops: Node
var _pool: Node


func fail(msg: String) -> void:
	_failed.append(msg)


func test_claw_killed_while_parry_staggered_drops_one_satchel() -> void:
	await _setup()
	var claw: Node3D = await _parried_claw(Vector3(0, 0, -2.4))
	if claw == null:
		_done()
		return
	_kill(claw)
	await _ticks(2)
	_expect_satchels(1, "after a Claw died in its parry stagger")
	_done()


func test_claw_killed_without_parry_drops_none() -> void:
	await _setup()
	var claw := _spawn_claw(Vector3(0, 0, -2.4))
	await _ticks(2)
	_kill(claw)
	await _ticks(2)
	_expect_satchels(0, "after a plain Claw kill")
	_done()


func test_second_parry_kill_waits_for_the_cooldown() -> void:
	await _setup()
	var first: Node3D = await _parried_claw(Vector3(0, 0, -2.4))
	if first == null:
		_done()
		return
	_kill(first)
	await _ticks(2)
	_drops.call(&"step", 5.0)
	var second: Node3D = await _parried_claw(Vector3(1.0, 0, -2.4))
	if second == null:
		_done()
		return
	_kill(second)
	await _ticks(2)
	_expect_satchels(1, "for a second parry kill 5 s later")
	_drops.call(&"step", 11.0)
	var third: Node3D = await _parried_claw(Vector3(-1.0, 0, -2.4))
	if third == null:
		_done()
		return
	_kill(third)
	await _ticks(2)
	_expect_satchels(2, "for a parry kill 16 s after the first")
	_done()


func test_no_drop_at_max_satchels() -> void:
	await _setup()
	_player.get_node(^"Abilities/Satchel").call(&"set_satchel_count", Tune.data.satchel_max)
	var claw: Node3D = await _parried_claw(Vector3(0, 0, -2.4))
	if claw == null:
		_done()
		return
	_kill(claw)
	await _ticks(2)
	_expect_satchels(0, "while carrying the maximum")
	_done()


func test_kite_killed_by_its_own_reflected_harpoon_drops_one() -> void:
	await _setup()
	var kite: Node3D = KiteScene.instantiate()
	kite.set(&"ai_enabled", true)
	kite.position = Vector3(0.0, 8.0, -12.0)
	_world.add_child(kite)
	kite.call(&"set_target", _player)
	kite.set(&"_cooldown_left", 1000.0)
	await _ticks(2)
	var dead := [false]
	kite.connect(&"died", func(_s: Node, _wp: bool) -> void: dead[0] = true)
	kite.call(&"start_harpoon")
	var pressed := false
	for _i: int in 700:
		await _ticks(1)
		if not pressed and not (_parry.get(&"_held") as Array).is_empty():
			_parry.call(&"press")
			pressed = true
		if dead[0]:
			break
	if not pressed or not dead[0]:
		fail("the harpoon should be parried and kill the Kite (pressed=%s dead=%s)" % [pressed, dead[0]])
	await _ticks(2)
	_expect_satchels(1, "after a Kite died to its reflected harpoon")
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
