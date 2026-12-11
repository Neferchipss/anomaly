extends RefCounted
## Headless tests for Task #740: the Rage shot needs a fresh trigger press, a mode switch never
## cancels a started Rage burst, the new events fire, and the boom cue plays on a Rage shot only.

const PLAYER := "res://player/player.tscn"
const WEAPON_AUDIO_SCENE := preload("res://audio/weapons/weapon_audio.tscn")
const ACTIONS: Array[StringName] = [&"rage", &"fire", &"mode_pistol", &"mode_rifle", &"mode_volley"]

var _failed: Array[String] = []
var _world: Node3D
var _player: Node3D
var _gun: Node
var _log: Array[String] = []
var _shots: int = 0
var _rage_fired: int = 0
var _rage_spent: int = 0
var _burst_spent: int = 0


func fail(msg: String) -> void:
	_failed.append(msg)


func test_held_trigger_does_not_spend_rage_shot_but_a_fresh_press_does() -> void:
	if not await _setup():
		return
	_gun.call(&"set_mode", &"rifle")
	await _ticks(2)
	Input.action_press(&"fire")
	await _ticks(3)
	await _activate_rage()
	_reset_counts()
	await _ticks(10)
	if _rage_fired != 0 or _rage_spent != 0:
		fail("held trigger spent the Rage shot (fired %d, spent %d)" % [_rage_fired, _rage_spent])
	if not bool(_gun.call(&"is_rage_shot_ready")):
		fail("Rage shot no longer ready after a held trigger")
	Input.action_release(&"fire")
	await _ticks(20)
	_reset_counts()
	await _tap(&"fire")
	await _ticks(2)
	if _rage_fired != 1 or _rage_spent != 1:
		fail("fresh press expected 1 rage_shot_fired and 1 rage_shot_spent, got %d / %d" % [_rage_fired, _rage_spent])
	if bool(_gun.call(&"is_rage_shot_ready")):
		fail("Rage shot still ready after the fresh press")
	print("RAGE_LOG ", _log)
	_done()


func test_mode_switch_during_rage_burst_waits_and_keeps_all_ten_rounds() -> void:
	if not await _setup():
		return
	_gun.call(&"set_mode", &"rifle")
	await _ticks(2)
	await _activate_rage()
	_reset_counts()
	await _tap(&"fire")
	await _ticks(2)
	if not bool(_gun.call(&"is_rage_burst_active")):
		fail("expected the Rage burst to still be running")
	await _tap(&"mode_pistol")
	if _gun.call(&"current_mode") != &"rifle":
		fail("mode switched in the middle of the burst")
	await _ticks(40)
	if _shots != Tune.data.rage_rifle_burst_rounds:
		fail("expected %d burst rounds, got %d" % [Tune.data.rage_rifle_burst_rounds, _shots])
	if _gun.call(&"current_mode") != &"pistol":
		fail("the requested switch never completed, mode is %s" % _gun.call(&"current_mode"))
	_done()


func test_rage_burst_spent_fires_when_the_burst_is_used() -> void:
	if not await _setup():
		return
	await _activate_rage()
	_reset_counts()
	await _ticks(2)
	await _tap(&"rage")
	if _burst_spent != 1:
		fail("expected 1 rage_burst_spent, got %d" % _burst_spent)
	_done()


func test_weapon_audio_plays_boom_on_rage_shot_only() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio: Node = WEAPON_AUDIO_SCENE.instantiate()
	tree.root.add_child(audio)
	Events.weapon_fired.emit(&"pistol", Vector3.ZERO, Vector3.FORWARD)
	if int(audio.get(&"_boom_play_count")) != 0:
		fail("boom played on a normal shot")
	Events.rage_shot_fired.emit(0)
	if int(audio.get(&"_boom_play_count")) != 1:
		fail("boom did not play on rage_shot_fired")
	var boom: AudioStreamPlayer = audio.call(&"get_boom_player")
	if boom == null or not is_equal_approx(boom.volume_db, 6.0):
		fail("boom is not +6 dB")
	tree.root.remove_child(audio)
	audio.free()


func test_recoil_multiplier_is_tuned_to_two() -> void:
	if not is_equal_approx(float(Tune.data.get(&"rage_shot_recoil_mult")), 2.0):
		fail("rage_shot_recoil_mult should be 2.0")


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
	Events.rage_shot_spent.connect(_on_rage_spent)
	Events.rage_burst_spent.connect(_on_burst_spent)
	return true


func _done() -> void:
	for action: StringName in ACTIONS:
		Input.action_release(action)
	if Events.weapon_fired.is_connected(_on_weapon_fired):
		Events.weapon_fired.disconnect(_on_weapon_fired)
		Events.rage_shot_fired.disconnect(_on_rage_fired)
		Events.rage_shot_spent.disconnect(_on_rage_spent)
		Events.rage_burst_spent.disconnect(_on_burst_spent)
	if _world != null:
		_world.free()
		_world = null


func _reset_counts() -> void:
	_shots = 0
	_rage_fired = 0
	_rage_spent = 0
	_burst_spent = 0
	_log.clear()


func _activate_rage() -> void:
	Events.hit_landed.emit(_player, Vector3.ZERO, Vector3.UP, 1000.0, true, false)
	await _tap(&"rage")


func _ticks(count: int) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for i: int in count:
		await tree.physics_frame


func _tap(action: StringName) -> void:
	Input.action_press(action)
	await _ticks(1)
	Input.action_release(action)
	await _ticks(1)


func _on_weapon_fired(_mode: StringName, _origin: Vector3, _direction: Vector3) -> void:
	_shots += 1


func _on_rage_fired(mode: int) -> void:
	_rage_fired += 1
	_log.append("rage_shot_fired(%d)@%d" % [mode, Engine.get_physics_frames()])


func _on_rage_spent() -> void:
	_rage_spent += 1
	_log.append("rage_shot_spent@%d" % Engine.get_physics_frames())


func _on_burst_spent() -> void:
	_burst_spent += 1
