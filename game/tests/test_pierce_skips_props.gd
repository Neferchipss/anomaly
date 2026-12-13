extends RefCounted
## Task #1828: crates and secret padlocks take the pierce shots' damage but use up no pierce.

const PLAYER := "res://player/player.tscn"
const DUMMY := "res://weapons/dev/target_dummy.tscn"
const CRATE := "res://systems/breakable/breakable.tscn"
const PADLOCK := "res://systems/secret/secret_padlock.tscn"
const ACTIONS: Array[StringName] = [&"rage", &"fire"]

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _gun: Node
var _crate: Node
var _padlock: Node
var _dummies: Array[Node3D] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_rage_pistol_shot_passes_crate_and_padlock_and_still_pierces_three_dummies() -> void:
	await _setup()
	Events.hit_landed.emit(_player, Vector3.ZERO, Vector3.UP, 1000.0, true, false)
	await _tap(&"rage")
	await _tap(&"fire")
	_check("Rage shot")
	for dummy: Node3D in _dummies:
		var taken: float = float(dummy.get(&"damage_taken"))
		if not is_equal_approx(taken, Tune.data.rage_shot_damage):
			fail("Rage shot: a dummy took %.1f, expected %.1f" % [taken, Tune.data.rage_shot_damage])
	_cleanup()


func test_deadeye_shot_passes_crate_and_padlock_and_still_pierces_three_dummies() -> void:
	Skills.set(&"_owned", {&"deadeye": true})
	await _setup()
	_gun.set(&"_deadeye_streak", Tune.data.skill_deadeye_streak_needed)
	await _tap(&"fire")
	_check("Deadeye shot")
	_cleanup()


func _check(shot: String) -> void:
	if not bool(_crate.get(&"is_broken")):
		fail("%s did not damage the crate" % shot)
	var lock_health: Node = _padlock.get_node(^"Damageable")
	if float(lock_health.get(&"health")) >= float(lock_health.get(&"max_health")):
		fail("%s did not damage the padlock" % shot)
	for i: int in _dummies.size():
		var count: int = int(_dummies[i].get(&"hit_count"))
		if count != 1:
			fail("%s: dummy %d was hit %d times, expected 1" % [shot, i, count])


func _setup() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var floor_shape := CollisionShape3D.new()
	var floor_box := BoxShape3D.new()
	floor_box.size = Vector3(100.0, 1.0, 100.0)
	floor_shape.shape = floor_box
	floor_body.add_child(floor_shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	# both props sit on the eye line (1.7 m); the padlock a little high, so its body (not the weakpoint) is hit
	_crate = (load(CRATE) as PackedScene).instantiate()
	(_crate as Node3D).position = Vector3(0.0, 1.25, -2.5)
	_world.add_child(_crate)
	_padlock = (load(PADLOCK) as PackedScene).instantiate()
	(_padlock as Node3D).position = Vector3(0.0, 1.8, -3.5)
	_world.add_child(_padlock)
	_dummies.clear()
	for z: float in [-5.0, -7.0, -9.0]:
		var dummy: Node3D = (load(DUMMY) as PackedScene).instantiate()
		dummy.position = Vector3(0.0, 0.0, z)
		_world.add_child(dummy)
		_dummies.append(dummy)
	tree.root.add_child(_world)
	_gun = _player.get_node(^"Camera/MultiF")
	await _ticks(4)
	_gun.call(&"set_mode", &"pistol")


func _cleanup() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)
	Skills.set(&"_owned", {})
	_world.free()
	_world = null


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(1)
	Input.action_release(action)
	await _ticks(1)


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame
