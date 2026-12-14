extends MultiMeshInstance3D
## Dust shaken off the ceiling above a nearby explosion (#2079).

## Metres the ceiling hangs above the hall's floor.
var ceiling_m: float = 14.0
var reach_m: float = 45.0

var _time_s: float = 0.0
var _burst_at: float = -100.0


func _ready() -> void:
	Events.explosion.connect(_on_explosion)


func set_time(t: float) -> void:
	_time_s = t
	(material_override as ShaderMaterial).set_shader_parameter(&"time_s", t)


func is_falling() -> bool:
	return _time_s - _burst_at < 3.0


func _on_explosion(origin: Vector3, _radius: float, _force: float, _source: Node) -> void:
	var local: Vector3 = to_local(origin)
	if Vector2(local.x, local.z).length() > reach_m or local.y > ceiling_m or local.y < -8.0:
		return
	_burst_at = _time_s
	var spots := PackedVector3Array()
	for i: int in 8:
		var a: float = TAU * i / 8.0 + origin.x
		var r: float = 1.0 + 4.5 * fposmod(i * 0.618, 1.0)
		spots.append(Vector3(local.x + cos(a) * r, ceiling_m, local.z + sin(a) * r))
	var mat := material_override as ShaderMaterial
	mat.set_shader_parameter(&"emitters", spots)
	mat.set_shader_parameter(&"burst_at", _time_s)
