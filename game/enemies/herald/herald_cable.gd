class_name HeraldCable
extends MeshInstance3D
## One visual siphon cable of the Herald (#477). Drawn only, no collision. It sags like a hanging
## cable, a train of pale violet-white pulses runs from the Herald's horns into the ally (#2254), and when
## the cable is removed it whips back to the Herald over SNAP_S. Colours follow
## kb/references/herald.md: pale violet-white only, never cyan, no amber.

const BASE_COLOR := Color(0.62, 0.56, 0.80, 1.0) # dim violet-white body of the cable
const PULSE_COLOR := Color(0.93, 0.90, 1.0, 1.0) # near white, still violet-tinted
const POINTS := 40
const HALF_WIDTH := 0.055
const PULSE_HALF_WIDTH := 0.1 # extra width at the pulse peak
const PULSE_LEN_M := 1.1
## Distance between two pulses on the cable.
const PULSE_SPACING_M := 3.5
const SNAP_S := 0.25

var _mesh := ImmediateMesh.new()
var _from: Vector3 = Vector3.ZERO
var _to: Vector3 = Vector3.ZERO
var _age: float = 0.0
var _snap_left: float = -1.0 # < 0: live
var _snap_to: Vector3 = Vector3.ZERO
var _phase: float = 0.0


static func make_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color.WHITE
	return mat


func setup(material: Material, phase: float) -> void:
	name = "Cable"
	top_level = true
	mesh = _mesh
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-200, -200, -200), Vector3(400, 400, 400))
	_phase = phase


func is_snapping() -> bool:
	return _snap_left >= 0.0


## Live cable: both ends follow the Herald's crown and the ally's upper body.
func set_endpoints(from: Vector3, to: Vector3) -> void:
	_from = from
	_to = to


## The cable was removed: the ally end whips back to the Herald, then the node frees itself.
func snap() -> void:
	if _snap_left >= 0.0:
		return
	_snap_left = SNAP_S
	_snap_to = _to


## True while a pulse is reaching the ally's end.
func pulse_arriving() -> bool:
	if _snap_left >= 0.0:
		return false
	var length: float = _from.distance_to(_to)
	return fposmod(length - (_age + _phase) * Tune.data.herald_cable_pulse_speed, PULSE_SPACING_M) \
			< PULSE_LEN_M * 0.5


func _process(delta: float) -> void:
	_age += delta
	var sag_frac: float = Tune.data.herald_cable_sag
	if _snap_left >= 0.0:
		_snap_left -= delta
		if _snap_left < 0.0:
			queue_free()
			return
		var parent := get_parent() as Node3D
		if parent != null and parent.has_method(&"get_cable_origin"):
			_from = parent.call(&"get_cable_origin")
		var t: float = 1.0 - _snap_left / SNAP_S
		var e: float = t * t * (3.0 - 2.0 * t)
		_to = _snap_to.lerp(_from, e)
		# The slack whips: sag swells then the cable is hauled in.
		_draw(sag_frac * (1.0 + 2.5 * sin(t * PI)), 0.35 * (1.0 - t) * sin(t * TAU * 2.0), -1.0)
	else:
		_draw(sag_frac, 0.0, _age + _phase)


func _draw(sag_frac: float, whip: float, pulse_time: float) -> void:
	_mesh.clear_surfaces()
	var span: Vector3 = _to - _from
	var length: float = span.length()
	if length < 0.05:
		return
	var dir: Vector3 = span / length
	var side: Vector3 = dir.cross(Vector3.UP)
	if side.length_squared() < 0.0001:
		side = Vector3.RIGHT
	side = side.normalized()
	var sag: float = length * sag_frac
	var travelled: float = pulse_time * Tune.data.herald_cable_pulse_speed
	var pts: Array[Vector3] = []
	var cols: Array[Color] = []
	var widths: Array[float] = []
	for i: int in POINTS:
		var u: float = float(i) / float(POINTS - 1)
		var p: Vector3 = _from + span * u
		p.y -= 4.0 * sag * u * (1.0 - u) # parabola: close enough to a catenary at 8% sag
		p += side * (whip * length * 0.12 * sin(u * PI))
		var from_pulse: float = fposmod(u * length - travelled + PULSE_SPACING_M * 0.5, PULSE_SPACING_M) \
				- PULSE_SPACING_M * 0.5
		var d: float = from_pulse / (PULSE_LEN_M * 0.5)
		var glow: float = exp(-d * d * 2.0) if pulse_time >= 0.0 else 0.0
		pts.append(p)
		cols.append(BASE_COLOR.lerp(PULSE_COLOR, glow))
		widths.append(HALF_WIDTH + PULSE_HALF_WIDTH * glow)
	# Two crossed ribbons read as a round cable from any angle.
	for r: int in 2:
		_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i: int in POINTS:
			var tangent: Vector3 = (pts[mini(i + 1, POINTS - 1)] - pts[maxi(i - 1, 0)]).normalized()
			var s1: Vector3 = tangent.cross(Vector3.UP)
			if s1.length_squared() < 0.0001:
				s1 = Vector3.RIGHT
			s1 = s1.normalized()
			var off: Vector3 = s1 if r == 0 else tangent.cross(s1).normalized()
			_mesh.surface_set_color(cols[i])
			_mesh.surface_add_vertex(to_local(pts[i] + off * widths[i]))
			_mesh.surface_set_color(cols[i])
			_mesh.surface_add_vertex(to_local(pts[i] - off * widths[i]))
		_mesh.surface_end()
