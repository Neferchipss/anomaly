extends RefCounted
## #1683: a satchel going off above a standing player pushes down, so they never leave the ground and
## `player_landed` (Comet's shockwave) must not fire. A charge at the feet still launches.

const PLAYER_SCENE := preload("res://player/player.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_blast_above_keeps_a_standing_player_grounded() -> void:
	var landings: Array[StringName] = []
	var listener := func(cause: StringName, _at: Vector3, _air_time: float) -> void: landings.append(cause)
	Events.player_landed.connect(listener)

	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player
	_check(player.is_on_floor(), "setup: player stands on the floor")
	landings.clear()

	_detonate_at(player, player.global_position + Vector3(3.0, 2.5, 0.0))
	_check(player.velocity.x < -1.0, "the push itself is kept (vx %.2f)" % player.velocity.x)
	_check(player.airborne_cause() == &"ground", "cause right after the blast: %s" % player.airborne_cause())
	for i: int in 10:
		await _ticks(1)
		_check(player.airborne_cause() == &"ground", "cause on tick %d: %s" % [i, player.airborne_cause()])
	_check(landings.is_empty(), "player_landed emitted while standing still: %s" % str(landings))

	Events.player_landed.disconnect(listener)
	_teardown(world)


func test_blast_at_the_feet_still_launches() -> void:
	var world: Node3D = await _make_world()
	var player: Player = world.get_node(^"Player") as Player

	_detonate_at(player, player.global_position)
	_check(player.airborne_cause() == &"blast", "cause after a feet blast: %s" % player.airborne_cause())
	_check(player.velocity.y > 0.0, "feet blast pushes up (vy %.2f)" % player.velocity.y)
	await _ticks(3)
	_check(not player.is_on_floor(), "player left the floor")
	_teardown(world)


func _detonate_at(player: Player, at: Vector3) -> void:
	var satchel: Node = player.get_node(^"Abilities/Satchel")
	_check(satchel.throw_charge(), "failed to throw satchel")
	var charge: Node3D = satchel.get_live_charge()
	charge.stick_at(at, Vector3.UP, null)
	charge.global_position = at
	_check(satchel.detonate(), "detonate() failed")


func _make_world() -> Node3D:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var floor_body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	col.shape = box
	floor_body.add_child(col)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	world.add_child(floor_body)
	var player: Node3D = PLAYER_SCENE.instantiate()
	player.position = Vector3(0.0, 0.05, 0.0)
	world.add_child(player)
	tree.root.add_child(world)
	await _ticks(8)
	# In some test orders 8 ticks are not enough to land; every test here starts from a standing player.
	for i: int in 60:
		if (player as Player).is_on_floor():
			break
		await _ticks(1)
	return world


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _teardown(world: Node3D) -> void:
	world.get_parent().remove_child(world)
	world.free()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		fail(msg)
