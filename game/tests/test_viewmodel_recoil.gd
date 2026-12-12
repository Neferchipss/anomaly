extends RefCounted
## #742: the gun in your hands kicks per shot, kicks twice as hard on a Rage shot, and rolls on a reload.

const PLAYER := "res://player/player.tscn"

var _failed: Array[String] = []
var _world: Node3D
var _gun: Node
var _vm: Node3D
var _rest: Vector3


func fail(msg: String) -> void:
	_failed.append(msg)


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_world.add_child((load(PLAYER) as PackedScene).instantiate())
	tree.root.add_child(_world)
	_gun = _world.get_child(1).get_node("Camera/MultiF")
	_vm = _gun.get_node("%Viewmodel")
	await _ticks(6)
	_rest = _vm.position


func _teardown() -> void:
	_world.get_parent().remove_child(_world)
	_world.free()


func _back() -> float:
	return _vm.position.z - _rest.z


## Fires one shot of `mode`; returns the peak back-displacement and what is left `after_s` later.
func _shot(mode: StringName, after_s: float, rage: bool = false) -> Array:
	_gun.call("set_mode", mode)
	await _ticks(20)
	if rage:
		_gun.set("_rage_shot_ready", true)
	_gun.call("_shoot", true)
	var peak: float = _back()
	await _ticks(int(ceil(after_s * 60.0)))
	return [peak, _back()]


func test_shots_kick_the_viewmodel_and_settle() -> void:
	await _setup()
	var cases: Array = [[&"pistol", 0.035, 0.15], [&"rifle", 0.012, 0.1], [&"volley", 0.06, 0.3]]
	for c: Array in cases:
		var r: Array = await _shot(c[0], c[2])
		if absf(r[0] - c[1]) > c[1] * 0.1:
			fail("%s peak %.4f m, expected about %.3f" % [c[0], r[0], c[1]])
		if absf(r[1]) > 0.01:
			fail("%s still %.4f m off rest after %.2f s" % [c[0], r[1], c[2]])
	_teardown()


func test_rage_shot_kicks_twice_as_hard() -> void:
	await _setup()
	var normal: Array = await _shot(&"pistol", 0.2)
	var rage: Array = await _shot(&"pistol", 0.2, true)
	if absf(rage[0] - 2.0 * normal[0]) > 0.002:
		fail("rage peak %.4f, expected 2x %.4f" % [rage[0], normal[0]])
	_teardown()


func test_reload_rolls_20_degrees_and_returns() -> void:
	await _setup()
	_gun.call("set_mode", &"rifle")
	await _ticks(10)
	Events.reload_started.emit(&"rifle", 1.6)
	var peak: float = 0.0
	for i: int in 96:
		await _ticks(1)
		peak = maxf(peak, absf(rad_to_deg(_vm.rotation.z)))
	await _ticks(4)
	Events.reload_finished.emit(&"rifle")
	await _ticks(10)
	if absf(peak - 20.0) > 1.0:
		fail("reload roll peaked at %.2f deg, expected 20" % peak)
	if absf(rad_to_deg(_vm.rotation.z)) > 0.5:
		fail("roll is %.2f deg after the reload, expected 0" % rad_to_deg(_vm.rotation.z))
	_teardown()


func test_zero_intensity_gives_no_movement() -> void:
	await _setup()
	var saved: float = Tune.data.impact_feel_intensity
	Tune.data.impact_feel_intensity = 0.0
	var r: Array = await _shot(&"volley", 0.05)
	Events.reload_started.emit(&"volley", 1.0)
	await _ticks(30)
	var roll: float = absf(_vm.rotation.z)
	Events.reload_finished.emit(&"volley")
	Tune.data.impact_feel_intensity = saved
	if absf(r[0]) > 0.0001 or roll > 0.0001:
		fail("movement with intensity 0: back %.5f roll %.5f" % [r[0], roll])
	_teardown()
