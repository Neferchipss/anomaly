extends Node3D
## Nine's left forearm (#2046), a child of `Player/Camera`: swings up across the view on the press,
## stops hard, recoils when the parry connects and follows through and drops on a miss. Also punches
## the camera in on a perfect parry. Keyed in code, in real time so the hit-stop doesn't freeze it.

const MODEL_PATH := "res://art/weapons/parry_arm/parry_arm.glb"
const LoaderScript := preload("res://art/weapons/glb_loader.gd")
const ComicShader := preload("res://shaders/comic/spatial_comic_surface.gdshader")
const MODEL_SCALE := 0.78
## Two frames of pull-back, then the arc, then the hard stop.
const ANTICIPATE_S := 0.033
const SWING_END_S := 0.085
const RECOIL_S := 0.07
const HIT_END_S := 0.42
const MISS_FOLLOW_S := 0.27
const MISS_END_S := 0.5
const PUNCH_S := 0.25
const GHOSTS := 2
const GHOST_LAG_S := 0.014

# [elbow position in camera space, roll in degrees (0 = straight up, negative leans right), tilt]
const POSE_COCKED: Array = [Vector3(-0.60, -0.50, -0.50), 28.0, -20.0]
const POSE_STOP: Array = [Vector3(-0.39, -0.32, -0.56), -52.0, -12.0]
const POSE_RECOIL: Array = [Vector3(-0.45, -0.37, -0.50), -36.0, 4.0]
const POSE_HIT_OUT: Array = [Vector3(-0.66, -0.72, -0.52), -20.0, -10.0]
const POSE_FOLLOW: Array = [Vector3(-0.22, -0.50, -0.56), -84.0, -30.0]
const POSE_DROPPED: Array = [Vector3(-0.24, -0.95, -0.52), -100.0, -40.0]

## Seconds since the press; negative while the arm is away.
var swing_t: float = -1.0
## When the parry connected on this swing; negative on a miss so far.
var hit_t: float = -1.0

var _model: Node3D
var _ghosts: Array[Node3D] = []
var _punch_left: float = 0.0
var _punch_applied: float = 0.0


func _ready() -> void:
	_model = _make_arm(_comic_material)
	for i: int in GHOSTS:
		_ghosts.append(_make_arm(_ghost_material.bind(0.45 - 0.2 * i)))
	visible = false
	_connect_parry.call_deferred()
	Events.player_died.connect(reset)


func _exit_tree() -> void:
	_set_punch(0.0)


func _connect_parry() -> void:
	var parry: Node = owner.get_node_or_null(^"Abilities/Parry") if owner != null else null
	if parry == null:
		return
	parry.connect(&"swing_started", start)
	parry.connect(&"parry_succeeded", _on_parry_succeeded)
	parry.connect(&"parry_perfect", _on_parry_perfect)


func start() -> void:
	swing_t = 0.0
	hit_t = -1.0
	_apply()


func reset() -> void:
	swing_t = -1.0
	hit_t = -1.0
	_punch_left = 0.0
	_set_punch(0.0)
	_apply()


## Freezes the arm at `t` seconds after a press; `hit_at` < 0 is a miss. Used by the proof scene.
func show_at(t: float, hit_at: float = -1.0) -> void:
	set_process(false)
	swing_t = t
	hit_t = hit_at
	_apply()


func _process(delta: float) -> void:
	step(delta / maxf(Engine.time_scale, 0.001))


## Advances by `delta` real seconds.
func step(delta: float) -> void:
	if _punch_left > 0.0:
		_punch_left = maxf(_punch_left - delta, 0.0)
		var k: float = _punch_left / PUNCH_S
		var intensity: float = clampf(Tune.data.impact_feel_intensity, 0.0, 1.5)
		_set_punch(Tune.data.parry_perfect_punch_deg * intensity * k * k)
	if swing_t < 0.0:
		return
	swing_t += delta
	var end_s: float = MISS_END_S if hit_t < 0.0 else maxf(hit_t + HIT_END_S - SWING_END_S, HIT_END_S)
	if swing_t > end_s:
		swing_t = -1.0
		hit_t = -1.0
	_apply()


func _on_parry_succeeded(_attacker: Node) -> void:
	if swing_t < 0.0:
		return
	# a save from before the press still swings up first, then recoils
	hit_t = maxf(swing_t, SWING_END_S)


func _on_parry_perfect(_attacker: Node) -> void:
	_punch_left = PUNCH_S


func _set_punch(deg: float) -> void:
	var camera := get_parent() as Camera3D
	if camera == null or deg == _punch_applied:
		return
	var delta: float = _punch_applied - deg
	camera.fov += delta
	_punch_applied = deg
	# The grapple FX keeps its own kick on the same camera; tell it this change is ours, so it
	# doesn't take it for an Options overwrite and stack its kick again every frame (#2390).
	if is_inside_tree():
		get_tree().call_group(&"grapple_fx", &"shift_written_fov", delta, camera)


func _apply() -> void:
	visible = swing_t >= 0.0
	if not visible:
		return
	transform = Transform3D.IDENTITY
	_place(_model, swing_t)
	var smearing: bool = swing_t > ANTICIPATE_S and swing_t < SWING_END_S + GHOST_LAG_S
	for i: int in _ghosts.size():
		_ghosts[i].visible = smearing
		if smearing:
			_place(_ghosts[i], maxf(swing_t - GHOST_LAG_S * (i + 1), 0.0))


func _place(arm: Node3D, t: float) -> void:
	var pose: Array = _pose_at(t)
	var stretch := Vector3.ONE
	if t > ANTICIPATE_S and t < SWING_END_S:
		stretch = Vector3(0.82, 1.3, 0.82)
	var arm_basis := Basis.from_euler(Vector3(deg_to_rad(pose[2]), 0.0, deg_to_rad(pose[1])), EULER_ORDER_ZXY)
	arm.transform = Transform3D(arm_basis.scaled_local(stretch * MODEL_SCALE), pose[0])


func _pose_at(t: float) -> Array:
	if t <= ANTICIPATE_S:
		return POSE_COCKED
	if hit_t >= 0.0 and t > hit_t:
		var after: float = t - hit_t
		if after <= RECOIL_S:
			return _mix(POSE_STOP, POSE_RECOIL, ease(after / RECOIL_S, 0.3))
		return _mix(POSE_RECOIL, POSE_HIT_OUT, ease((after - RECOIL_S) / (HIT_END_S - SWING_END_S - RECOIL_S), 2.0))
	if t < SWING_END_S:
		return _mix(POSE_COCKED, POSE_STOP, ease((t - ANTICIPATE_S) / (SWING_END_S - ANTICIPATE_S), 0.45))
	var window_s: float = Tune.data.parry_window_s
	if t <= window_s:
		return POSE_STOP
	if t <= MISS_FOLLOW_S:
		return _mix(POSE_STOP, POSE_FOLLOW, ease((t - window_s) / (MISS_FOLLOW_S - window_s), 0.5))
	return _mix(POSE_FOLLOW, POSE_DROPPED, ease((t - MISS_FOLLOW_S) / (MISS_END_S - MISS_FOLLOW_S), 2.0))


func _mix(a: Array, b: Array, k: float) -> Array:
	k = clampf(k, 0.0, 1.0)
	return [(a[0] as Vector3).lerp(b[0], k), lerpf(a[1], b[1], k), lerpf(a[2], b[2], k)]


func _make_arm(material_for: Callable) -> Node3D:
	var arm: Node3D = LoaderScript.new()
	arm.set(&"glb_path", MODEL_PATH)
	add_child(arm)
	for node: Node in arm.find_children("*", "MeshInstance3D", true, false):
		var mesh := node as MeshInstance3D
		for i: int in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			var colour: Color = source.albedo_color if source != null else Color(0.1, 0.09, 0.1)
			mesh.set_surface_override_material(i, material_for.call(colour))
	return arm


func _comic_material(colour: Color) -> Material:
	var material := ShaderMaterial.new()
	material.shader = ComicShader
	material.set_shader_parameter(&"albedo_color", colour)
	return material


func _ghost_material(_colour: Color, alpha: float) -> Material:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = Color(0.078, 0.063, 0.071, alpha)
	return material
