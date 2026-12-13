extends RefCounted
## #1783: a satchel stuck to an enemy that reports death through `is_dead()` follows it while it
## lives, and falls off when it dies, without a script error.

const CHARGE_SCENE := preload("res://player/abilities/satchel_charge.tscn")
const ENEMY_SCENE := preload("res://levels/arena/arena_standin_enemy.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_charge_follows_a_living_enemy_and_falls_off_a_dead_one() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	# No floor: the living enemy falls, so a charge that follows it has to move.
	tree.root.add_child(world)
	var enemy := ENEMY_SCENE.instantiate() as CharacterBody3D
	world.add_child(enemy)
	var charge := CHARGE_SCENE.instantiate() as SatchelCharge
	world.add_child(charge)
	await _ticks(2)

	charge.stick_at(enemy.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP, enemy)
	var offset: Vector3 = charge.global_position - enemy.global_position
	var start_y: float = enemy.global_position.y
	await _ticks(20)

	if not charge.is_stuck or charge.stuck_body != enemy:
		fail("the charge did not stay stuck to the living enemy")
	if enemy.global_position.y > start_y - 0.1:
		fail("setup: the enemy did not move")
	# One tick of slack: the charge may process before the enemy moves.
	var drift: float = (charge.global_position - enemy.global_position - offset).length()
	if drift > 0.3:
		fail("the charge did not follow the living enemy: %.2f m behind" % drift)

	enemy.call(&"kill")
	# The stand-in frees itself at the end of the frame; step the charge while the dead body is
	# still there, so it is `is_dead()` that lets go, not the body disappearing.
	charge._physics_process(1.0 / 60.0)
	if charge.is_stuck or charge.stuck_body != null:
		fail("the charge is still stuck to the dead enemy")

	tree.root.remove_child(world)
	world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
