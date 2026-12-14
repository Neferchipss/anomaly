extends MultiMeshInstance3D
## A perched flock that lifts off when shooting starts (#2079). Purely decoration: no body, no group.

var _time_s: float = 0.0
var _airborne: bool = false


func _ready() -> void:
	Events.weapon_fired.connect(_on_weapon_fired)


func set_time(t: float) -> void:
	_time_s = t
	(material_override as ShaderMaterial).set_shader_parameter(&"time_s", t)


func is_airborne() -> bool:
	return _airborne


func _on_weapon_fired(_mode: StringName, origin: Vector3, _direction: Vector3) -> void:
	# only shots near enough to be heard here
	if _airborne or (global_position.distance_to(origin) > 70.0 and origin != Vector3.ZERO):
		return
	_airborne = true
	(material_override as ShaderMaterial).set_shader_parameter(&"takeoff_at", _time_s)
