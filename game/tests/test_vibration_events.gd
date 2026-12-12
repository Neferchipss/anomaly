extends RefCounted
## DESIGN.md → Controls: vibration on hits, parries and Rage; silent on mouse and keyboard,
## silent at vibration_strength 0. Drives the real Look/Vibration node through the Events bus.

const PLAYER := "res://player/player.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_hit_parry_rage_buzz_on_gamepad() -> void:
	var rig := await _rig()
	rig.look.using_gamepad = true
	Events.hit_landed.emit(rig.world, Vector3.ZERO, Vector3.UP, 12.0, false, false)
	_expect(rig, [&"short"], "landed hit")
	rig.got.clear()
	rig.vibration._strong_until_ms = 0
	Events.parry_succeeded.emit(rig.world)
	_expect(rig, [&"strong"], "parry")
	rig.got.clear()
	rig.vibration._strong_until_ms = 0
	Events.rage_activated.emit()
	_expect(rig, [&"strong"], "Rage activation")
	_done(rig)


func test_silent_on_mouse_and_keyboard() -> void:
	var rig := await _rig()
	rig.look.using_gamepad = false
	_fire_all(rig)
	_expect(rig, [], "mouse and keyboard")
	_done(rig)


func test_silent_for_zero_damage_hit() -> void:
	var rig := await _rig()
	rig.look.using_gamepad = true
	Events.hit_landed.emit(rig.world, Vector3.ZERO, Vector3.UP, 0.0, false, false)
	_expect(rig, [], "wall or floor hit")
	_done(rig)


func test_silent_at_vibration_strength_zero() -> void:
	var rig := await _rig()
	rig.look.using_gamepad = true
	var old_strength: float = Tune.data.vibration_strength
	Tune.data.vibration_strength = 0.0
	_fire_all(rig)
	Tune.data.vibration_strength = old_strength
	_expect(rig, [], "vibration strength 0")
	_done(rig)


func test_short_does_not_cut_a_running_strong() -> void:
	var rig := await _rig()
	rig.look.using_gamepad = true
	rig.vibration._strong_until_ms = 0
	Events.rage_activated.emit()
	Events.hit_landed.emit(rig.world, Vector3.ZERO, Vector3.UP, 12.0, false, false)
	_expect(rig, [&"strong"], "hit right after a strong rumble")
	_done(rig)


func _fire_all(rig: Dictionary) -> void:
	Events.hit_landed.emit(rig.world, Vector3.ZERO, Vector3.UP, 12.0, false, false)
	Events.parry_succeeded.emit(rig.world)
	Events.rage_activated.emit()


func _expect(rig: Dictionary, want: Array[StringName], what: String) -> void:
	if rig.got != want:
		fail("%s: expected %s, got %s" % [what, want, rig.got])


func _rig() -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	var world := Node3D.new()
	var player: Player = (load(PLAYER) as PackedScene).instantiate()
	world.add_child(player)
	tree.root.add_child(world)
	player.set_physics_process(false)
	player.get_node("Look").set_process(false)
	await tree.physics_frame
	var vibration: Node = player.get_node("Look/Vibration")
	var got: Array[StringName] = []
	vibration.connect(&"rumbled", func(preset: StringName) -> void: got.append(preset))
	return {"world": world, "look": player.get_node("Look"), "vibration": vibration, "got": got}


func _done(rig: Dictionary) -> void:
	var world: Node3D = rig.world
	(Engine.get_main_loop() as SceneTree).root.remove_child(world)
	world.free()
