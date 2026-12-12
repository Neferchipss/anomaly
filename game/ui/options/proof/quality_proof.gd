extends Node3D
## Proof capture only: the same fight (gunfire, hits, a blast) under Options > Quality High or Low.
## The shot camera's x picks the quality: 0 = high, 1 = low (the shot's look_at keeps the framing).

const SettingsScript := preload("res://ui/options/settings.gd")
const COMPOSITOR := preload("res://shaders/comic/comic_compositor.tres")

var _state: int = -1


func _init() -> void:
	# Never write to the player's own settings while capturing.
	SettingsScript.shared().path = "user://settings_proof.cfg"


func _ready() -> void:
	var env: Node = get_node_or_null("Arena/WorldEnvironment")
	if env is WorldEnvironment:
		(env as WorldEnvironment).compositor = COMPOSITOR.duplicate(true)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or roundi(camera.global_position.x) == _state:
		return
	_state = roundi(camera.global_position.x)
	SettingsScript.shared().set_value(&"quality", "low" if _state == 1 else "high")
	_fight.call_deferred()


func _fight() -> void:
	var dummy := Node3D.new()
	add_child(dummy)
	dummy.global_position = Vector3(0, 1.2, -3)
	for i: int in range(3):
		var origin := Vector3(-1.5 + i, 1.4, 2)
		Events.weapon_fired.emit(&"rifle", origin, (Vector3(0, 1.2, -3) - origin).normalized())
		Events.hit_landed.emit(dummy, Vector3(-0.6 + 0.6 * i, 1.2, -3), Vector3(0, 0, 1), 20.0, false, false)
	Events.explosion.emit(Vector3(0, 0.2, -3), 5.0, 22.0, self)
