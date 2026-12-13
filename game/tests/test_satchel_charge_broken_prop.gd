extends RefCounted
## #1656: a satchel stuck to a crate falls when the crate breaks instead of floating.

const CHARGE_SCENE := preload("res://player/abilities/satchel_charge.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_charge_on_a_broken_crate_falls() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	# No floor: a charge that lets go keeps falling instead of sticking again below.
	var crate := Breakable.new()
	world.add_child(crate)
	tree.root.add_child(world)
	var charge := CHARGE_SCENE.instantiate() as SatchelCharge
	world.add_child(charge)
	await _ticks(2)

	charge.stick_at(Vector3(0.0, 0.9, 0.0), Vector3.UP, crate)
	await _ticks(2)
	var stuck_y: float = charge.global_position.y
	if not charge.is_stuck:
		fail("setup: the charge did not stick to the crate")

	crate.apply_damage(100.0, null)
	if not crate.is_broken:
		fail("setup: the crate did not break")
	await _ticks(30)

	if charge.is_stuck:
		fail("the charge is still stuck to the broken crate")
	if charge.global_position.y > stuck_y - 0.3:
		fail("the charge did not fall: y %.2f, stuck at %.2f" % [charge.global_position.y, stuck_y])

	tree.root.remove_child(world)
	world.free()


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
