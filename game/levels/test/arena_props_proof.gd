extends Node3D
## Side-by-side visual showcase for BlastShutter and SpawnChute (#280).
## Attaches the shared comic compositor on GPU runs and pulses the SpawnChute's dust-puff tell
## so the warning cloud and hinged chute flap read clearly in proof captures.

const COMPOSITOR_PATH := "res://shaders/comic/comic_compositor.tres"
const PULSE_INTERVAL_S := 1.15

var _elapsed_s: float = 0.0
var _pulse_timer_s: float = 0.0
var _initial_pulsed: bool = false

@onready var _world_env: WorldEnvironment = $WorldEnvironment
@onready var _spawn_chute: Node3D = $SpawnChute


func _ready() -> void:
	if DisplayServer.get_name() != "headless" and _world_env != null:
		var comp: Resource = load(COMPOSITOR_PATH)
		if comp is Compositor:
			_world_env.compositor = comp as Compositor


func _physics_process(delta: float) -> void:
	_elapsed_s += delta
	_pulse_timer_s += delta
	if not _initial_pulsed and _elapsed_s >= 0.45:
		_initial_pulsed = true
		_pulse_timer_s = 0.0
		_trigger_chute_tell()
	elif _initial_pulsed and _pulse_timer_s >= PULSE_INTERVAL_S:
		_pulse_timer_s = 0.0
		_trigger_chute_tell()


func _trigger_chute_tell() -> void:
	if _spawn_chute != null and _spawn_chute.has_method(&"trigger_tell_preview"):
		_spawn_chute.call(&"trigger_tell_preview", false)
