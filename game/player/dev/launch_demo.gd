extends Node3D
## Dev only: walk onto the launch pad to test `Player.launch()` and airborne/landing momentum.
## Also drives the proof shot in `game/tools/shots/task-98.json`.

const LAUNCH_VELOCITY := Vector3(0.0, 14.0, -20.0)
const LAUNCH_COOLDOWN_S := 0.5
const TRAIL_INTERVAL_TICKS := 3

var _cooldown: float = 0.0
var _launched: bool = false
var _trail_ticks: int = 0
var _trail_markers: Array[MeshInstance3D] = []

@onready var _player: Player = $Player
@onready var _player_camera: Camera3D = $Player/Camera
@onready var _pad_trigger: Area3D = $LaunchPad/Trigger
@onready var _readout: Label = %Readout
@onready var _trail_root: Node3D = $Trail

var _proxy: Node3D
var _trail_mesh: SphereMesh


func _ready() -> void:
	_pad_trigger.body_entered.connect(_on_pad_body_entered)
	_build_player_proxy()
	_trail_mesh = SphereMesh.new()
	_trail_mesh.radius = 0.16
	_trail_mesh.height = 0.32
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.72, 0.15, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.68, 0.1, 1.0)
	mat.emission_energy_multiplier = 1.6
	_trail_mesh.material = mat


func _process(_delta: float) -> void:
	if _proxy != null:
		_proxy.visible = get_viewport().get_camera_3d() != _player_camera


func _physics_process(delta: float) -> void:
	if _cooldown > 0.0:
		_cooldown = maxf(0.0, _cooldown - delta)

	var horiz_speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var state: String = "AIRBORNE" if not _player.is_on_floor() else (
		"DECAYING" if horiz_speed > Tune.data.player_run_speed + 0.1 else "GROUNDED"
	)
	_readout.text = "LAUNCH DEMO — %s\nspeed %4.1f m/s (run %.1f m/s)\nheight %4.2f m | locked: %s" % [
		state, horiz_speed, Tune.data.player_run_speed, _player.position.y, str(_player.motion_locked)
	]

	if _launched:
		if not _player.is_on_floor():
			_trail_ticks += 1
			if _trail_ticks >= TRAIL_INTERVAL_TICKS:
				_trail_ticks = 0
				_drop_trail_marker(_player.global_position + Vector3(0.0, 0.9, 0.0))
		elif _cooldown <= 0.0:
			_launched = false


func _on_pad_body_entered(body: Node3D) -> void:
	if body != _player or _cooldown > 0.0:
		return
	_clear_trail()
	_drop_trail_marker(_player.global_position + Vector3(0.0, 0.9, 0.0))
	_player.launch(LAUNCH_VELOCITY)
	_cooldown = LAUNCH_COOLDOWN_S
	_launched = true
	_trail_ticks = 0


func _build_player_proxy() -> void:
	_proxy = Node3D.new()
	_proxy.name = "DevProxy"

	var body := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.14, 0.16, 0.2, 1.0)
	body_mat.roughness = 0.6
	capsule.material = body_mat
	body.mesh = capsule
	body.position = Vector3(0.0, 0.9, 0.0)
	_proxy.add_child(body)

	var visor := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.56, 0.2, 0.25)
	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.22, 0.94, 1.0, 1.0)
	visor_mat.emission_enabled = true
	visor_mat.emission = Color(0.22, 0.94, 1.0, 1.0)
	visor_mat.emission_energy_multiplier = 2.0
	box.material = visor_mat
	visor.mesh = box
	visor.position = Vector3(0.0, 1.48, -0.32)
	_proxy.add_child(visor)

	_player.add_child(_proxy)


func _drop_trail_marker(world_pos: Vector3) -> void:
	var dot := MeshInstance3D.new()
	dot.mesh = _trail_mesh
	dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail_root.add_child(dot)
	dot.global_position = world_pos
	_trail_markers.append(dot)


func _clear_trail() -> void:
	for dot: MeshInstance3D in _trail_markers:
		if is_instance_valid(dot):
			dot.queue_free()
	_trail_markers.clear()
