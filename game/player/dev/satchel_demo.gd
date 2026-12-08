extends Node3D
## Dev only: playable satchel blast-jump showcase in `test_arena` (also used for #147 proof capture).
## Press G (or LT) once to throw a sticky satchel, press again to detonate and blast jump.

const TRAIL_INTERVAL_TICKS := 2

@export var start_aim_pitch_deg: float = -82.0

var _launched: bool = false
var _apex_m: float = 0.0
var _trail_ticks: int = 0
var _trail_markers: Array[MeshInstance3D] = []
var _last_blast_text: String = "Press G / LT to throw, again to detonate"

@onready var _player: Player = $Player
@onready var _player_camera: Camera3D = $Player/Camera
@onready var _satchel: Node = $Player/Abilities/Satchel
@onready var _readout: Label = %Readout
@onready var _trail_root: Node3D = $Trail

var _proxy: Node3D
var _trail_mesh: SphereMesh


func _ready() -> void:
	_build_player_proxy()
	_build_height_ruler()
	_trail_mesh = SphereMesh.new()
	_trail_mesh.radius = 0.14
	_trail_mesh.height = 0.28
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.62, 0.14, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.55, 0.1, 1.0)
	mat.emission_energy_multiplier = 1.8
	_trail_mesh.material = mat

	if not is_zero_approx(start_aim_pitch_deg):
		_player.look(Vector2(0.0, start_aim_pitch_deg))

	_satchel.thrown.connect(_on_satchel_thrown)
	_satchel.detonated.connect(_on_satchel_detonated)


func _process(_delta: float) -> void:
	if _proxy != null:
		_proxy.visible = get_viewport().get_camera_3d() != _player_camera


func _physics_process(_delta: float) -> void:
	var live: Node3D = _satchel.get_live_charge()
	var charge_state: String = "READY"
	if live != null:
		charge_state = "STUCK (press G to detonate)" if live.is_stuck else "IN FLIGHT"
	var height_m: float = maxf(0.0, _player.position.y)
	if _launched:
		_apex_m = maxf(_apex_m, height_m)
		if not _player.is_on_floor():
			_trail_ticks += 1
			if _trail_ticks >= TRAIL_INTERVAL_TICKS:
				_trail_ticks = 0
				_drop_trail_marker(_player.global_position + Vector3(0.0, 0.9, 0.0))
		elif height_m < 0.2 and _player.velocity.y <= 0.1:
			_launched = false

	var hp: float = float(_player.get_node(^"Health").health)
	_readout.text = "SATCHEL DEMO — %s\nSatchels: %d/%d | HP: %d (0 self-dmg)\nHeight: %.2f m (apex %.2f m) | %s" % [
		charge_state,
		_satchel.get_satchel_count(),
		Tune.data.satchel_max,
		roundi(hp),
		height_m,
		_apex_m,
		_last_blast_text,
	]


func _on_satchel_thrown(_charge: Node3D) -> void:
	_last_blast_text = "Satchel live!"


func _on_satchel_detonated(_origin: Vector3, _radius: float) -> void:
	_clear_trail()
	_apex_m = maxf(0.0, _player.position.y)
	_launched = true
	_trail_ticks = 0
	_drop_trail_marker(_player.global_position + Vector3(0.0, 0.9, 0.0))
	_last_blast_text = "DETONATED — BLAST JUMP!"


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


func _build_height_ruler() -> void:
	var ruler := Node3D.new()
	ruler.name = "HeightRuler"
	ruler.position = Vector3(2.8, 0.0, 12.6)
	add_child(ruler)

	var pole_mesh := BoxMesh.new()
	pole_mesh.size = Vector3(0.12, 9.0, 0.12)
	var pole_mat := StandardMaterial3D.new()
	pole_mat.albedo_color = Color(0.16, 0.16, 0.18, 1.0)
	pole_mesh.material = pole_mat
	var pole := MeshInstance3D.new()
	pole.mesh = pole_mesh
	pole.position = Vector3(0.0, 4.5, 0.0)
	ruler.add_child(pole)

	var tick_mat := StandardMaterial3D.new()
	tick_mat.albedo_color = Color(0.95, 0.95, 0.92, 1.0)
	tick_mat.emission_enabled = true
	tick_mat.emission = Color(0.95, 0.95, 0.92, 1.0)
	tick_mat.emission_energy_multiplier = 0.6

	for h: int in [2, 4, 6, 8]:
		var bar_mesh := BoxMesh.new()
		bar_mesh.size = Vector3(0.75, 0.08, 0.14)
		bar_mesh.material = tick_mat
		var bar := MeshInstance3D.new()
		bar.mesh = bar_mesh
		bar.position = Vector3(0.35, float(h), 0.0)
		ruler.add_child(bar)

		var lbl := Label3D.new()
		lbl.text = "%d m" % h
		lbl.font_size = 56
		lbl.outline_size = 14
		lbl.pixel_size = 0.008
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.position = Vector3(-0.7, float(h), 0.0)
		ruler.add_child(lbl)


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
