extends "res://levels/cinematics/film/s02_film_shot.gd"
## s10 (2 s): black, then the DEADPUMP sign on one beat, in dead silence.

const LENGTH_S := 2.0
const SIGN := preload("res://art/props/title_sign/title_sign.tscn")
## The sign strikes here.
const BEAT_AT_S := 0.45
const DISTANCE_M := 17.0

var _sign: Node3D
var _lights: Array[Light3D] = []
var _energies: Array[float] = []
var _centre: Vector3


func _build() -> void:
	build_stage(Color.BLACK, Vector2(100.0, 200.0))
	_environment.background_mode = Environment.BG_COLOR
	_environment.background_color = Color.BLACK
	_sign = SIGN.instantiate() as Node3D
	add_child(_sign)
	var bounds := AABB()
	for node: Node in _sign.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		var box: AABB = mesh.global_transform * mesh.get_aabb()
		bounds = box if not bounds.has_volume() else bounds.merge(box)
	_centre = bounds.get_center()
	# Front faces -Z: one hard key from above and one side, a low ember light from below.
	_lights.append(add_sun(Vector3(-0.6, 0.7, -0.5), Color("ffd9c0"), 1.6, 60.0))
	_lights.append(add_sun(Vector3(0.8, -0.15, -0.35), Color("a03040"), 0.9, 60.0))
	for light: Light3D in _lights:
		_energies.append(light.light_energy)


func _pose() -> void:
	var since: float = t - BEAT_AT_S
	var on: bool = since >= 0.0
	_sign.visible = on
	# Slams in slightly large and settles; a second, smaller thud; then a slow creep in.
	var thud: float = exp(-maxf(since, 0.0) * 9.0)
	var second: float = exp(-pow((since - 0.34) * 14.0, 2.0))
	var creep: float = clampf(since / (LENGTH_S - BEAT_AT_S), 0.0, 1.0)
	camera.position = _centre + Vector3(0.0, -1.2, -DISTANCE_M * (1.0 - 0.07 * thud - 0.02 * second - 0.04 * creep))
	camera.look_at(_centre)
	camera.fov = 40.0
	_sign.call(&"set_letter_glow", 7, 0.25 if since > 0.62 and since < 0.72 else 1.0)
	_sign.set(&"arc_energy", 1.5 + 2.2 * thud + 1.1 * second if on else 0.0)
	for i: int in _lights.size():
		_lights[i].light_energy = _energies[i] * (1.0 + 0.8 * thud + 0.5 * second) if on else 0.0
