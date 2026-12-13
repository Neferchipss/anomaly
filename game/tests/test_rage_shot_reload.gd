extends RefCounted
## #1580: the Rage shot is never held back by a reload. Rage ready plus a fresh trigger press during a
## reload cancels the reload and fires the Rage shot that tick, in every mode, spending no ammo.
## Without Rage, a press during a reload still fires nothing.

const PLAYER := "res://player/player.tscn"
const ACTIONS: Array[StringName] = [&"rage", &"fire", &"reload", &"mode_pistol", &"mode_rifle", &"mode_volley"]

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _gun: Node
var _shots: int = 0
var _rage_fired: int = 0


func fail(msg: String) -> void:
	_failed.append(msg)


func test_rage_shot_cancels_a_reload_and_fires_in_every_mode() -> void:
	for mode: StringName in [&"pistol", &"rifle", &"volley"]:
		if not await _setup():
			return
		_gun.call(&"set_mode", mode)
		await _ticks(2)
		if StringName(_gun.call(&"current_mode")) != mode:
			fail("setup: could not switch to %s" % mode)
			_done()
			continue
		await _start_empty_reload(mode)
		if not bool(_gun.call(&"is_reloading")):
			fail("setup: %s did not start a reload" % mode)
			_done()
			continue
		await _activate_rage()
		if not bool(_gun.call(&"is_reloading")) or not bool(_gun.call(&"is_rage_shot_ready")):
			fail("setup: %s should still be reloading with the Rage shot ready" % mode)
			_done()
			continue
		var mag_before: int = int(_gun.call(&"in_mag", mode))
		var reserve_before: int = int(_gun.call(&"reserve", mode))
		_reset_counts()
		await _tap_fire()
		if _rage_fired != 1:
			fail("%s: the Rage shot did not fire on the press during a reload (fired %d)" % [mode, _rage_fired])
		if bool(_gun.call(&"is_reloading")):
			fail("%s: the reload kept running after the Rage shot" % mode)
		if int(_gun.call(&"in_mag", mode)) != mag_before or int(_gun.call(&"reserve", mode)) != reserve_before:
			fail("%s: the Rage shot spent ammo" % mode)
		_done()


func test_without_rage_a_press_during_a_reload_fires_nothing() -> void:
	if not await _setup():
		return
	_gun.call(&"set_mode", &"pistol")
	await _ticks(2)
	await _start_empty_reload(&"pistol")
	_reset_counts()
	await _tap_fire()
	await _ticks(1)
	if _shots != 0 or _rage_fired != 0:
		fail("a press during a pistol reload fired (%d shots)" % _shots)
	if not bool(_gun.call(&"is_reloading")):
		fail("a press without Rage must not cancel the pistol reload")
	_done()


## Empties the magazine and starts a reload from the reserve.
func _start_empty_reload(mode: StringName) -> void:
	var snapshot: Dictionary = _gun.call(&"ammo_snapshot")
	var reserve: int = int(_gun.call(&"reserve", mode))
	snapshot[mode] = Vector2i(0, reserve if reserve != 0 else 30)
	_gun.call(&"restore_ammo", snapshot)
	_gun.call(&"reload")
	await _ticks(1)


func _setup() -> bool:
	var tree := Engine.get_main_loop() as SceneTree
	_world = Node3D.new()
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200.0, 1.0, 200.0)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0.0, -0.5, 0.0)
	_world.add_child(floor_body)
	_player = (load(PLAYER) as PackedScene).instantiate()
	_world.add_child(_player)
	tree.root.add_child(_world)
	_gun = _player.get_node_or_null(^"Camera/MultiF")
	if _gun == null:
		fail("Player scene missing MultiF")
		_done()
		return false
	await _ticks(4)
	_reset_counts()
	Events.weapon_fired.connect(_on_weapon_fired)
	Events.rage_shot_fired.connect(_on_rage_fired)
	return true


func _done() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)
	if Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.disconnect(_on_weapon_fired)
	if Events.rage_shot_fired.is_connected(_on_rage_fired):
		Events.rage_shot_fired.disconnect(_on_rage_fired)
	if _world != null:
		_world.free()
		_world = null


func _reset_counts() -> void:
	_shots = 0
	_rage_fired = 0


func _activate_rage() -> void:
	Events.hit_landed.emit(_player, Vector3.ZERO, Vector3.UP, 1000.0, true, false)
	Input.action_press(&"rage")
	await _ticks(1)
	Input.action_release(&"rage")
	await _ticks(1)


## One trigger tap, as the other Rage shot tests press it (the press lands within these two ticks).
func _tap_fire() -> void:
	Input.action_press(&"fire")
	await _ticks(1)
	Input.action_release(&"fire")
	await _ticks(1)


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _on_weapon_fired(_mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	_shots += 1


func _on_rage_fired(_mode: int) -> void:
	_rage_fired += 1
