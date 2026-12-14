extends Node3D
## The parry lesson (#2290): a real Jackal Claw held behind a barred gate across the hall. It winds up
## slowly with its cyan tell and swipes through the bars; the swipe never damages. The first time, time
## nearly stops just before the hit and the prompt shows the button. `PARRIES_NEEDED` parries raise the
## gate (the Claw dies); a player who keeps missing is let through after `MISSES_LET_THROUGH` swipes or
## `ENGAGED_LET_THROUGH_S`. Faces +Z (the player comes from there). Only swings while `active` and the
## player stands within reach.

## The lesson is over: parried often enough, or let through.
signal parried()
## One good parry out of `PARRIES_NEEDED`.
signal progressed(count: int, needed: int)
## True while time is held for the first press.
signal cue(on: bool)

const AttackScript := preload("res://combat/parryable_attack.gd")
const HurtboxScript := preload("res://combat/hurtbox.gd")
const SHADER: Shader = preload("res://shaders/comic/spatial_comic_surface.gdshader")
const CLAW_SCENE: PackedScene = preload("res://enemies/jackal_claw/jackal_claw.tscn")
const IRON := Color(0.27, 0.24, 0.23)
const RUST := Color(0.42, 0.29, 0.2)
const REACH_M := 4.5
const WIND_UP_S := 1.4
const REST_S := 1.6
const STRIKE_S := 0.25
## How long before the hit the game slows the first time. Inside the parry window, so a press then lands.
const PRESS_NOW_S := 0.12
const CUE_SCALE := 0.02
const CUE_MAX_REAL_S := 4.0
const PARRIES_NEEDED := 2
const MISSES_LET_THROUGH := 5
const ENGAGED_LET_THROUGH_S := 45.0
const GATE_WIDTH_M := 12.0
const GATE_HEIGHT_M := 3.0
const FRAME_HEIGHT_M := 6.6
## The gate stands this far in front of the Claw (local +Z).
const GATE_Z := 0.6
const OPEN_LIFT_M := 3.4
const OPEN_S := 0.9

var active: bool = false

var _t: float = -1.0
var _rest_left: float = 0.0
var _strike_left: float = 0.0
var _parries: int = 0
var _misses: int = 0
var _engaged_s: float = 0.0
var _open: bool = false
var _cue_used: bool = false
var _cue_since_ms: int = -1
var _attack: AttackScript
var _claw: JackalClaw
var _gate: Node3D
var _gate_shape: CollisionShape3D


func _ready() -> void:
	_build_gate()
	_claw = CLAW_SCENE.instantiate() as JackalClaw
	_claw.name = "HeldClaw"
	_claw.ai_enabled = false
	# the player may shoot it; it stays for the lesson
	_claw.max_health = 1.0e9
	_claw.rotation.y = PI
	add_child(_claw)
	# the tell's bounce light fades with distance like the hall's other lamps (#2317)
	var tell_light := _claw.find_child("ParryLight", true, false) as OmniLight3D
	if tell_light != null:
		tell_light.distance_fade_enabled = true
		tell_light.distance_fade_begin = 25.0
		tell_light.distance_fade_length = 10.0
	_attack = AttackScript.new()
	_attack.damage = 0.0
	_attack.attacker = _claw
	add_child(_attack)
	_attack.parried.connect(_on_parried)


func _exit_tree() -> void:
	_end_cue()


func _physics_process(delta: float) -> void:
	if _open:
		return
	if _strike_left > 0.0:
		_strike_left -= delta
		if _strike_left <= 0.0:
			_pose(false, 0.0)
	var player: Node3D = EnemyBase.find_player_cached(get_tree())
	var near: bool = active and player != null and player.global_position.distance_to(global_position) <= REACH_M
	if near:
		_engaged_s += delta / maxf(Engine.time_scale, 0.001)
		if _engaged_s >= ENGAGED_LET_THROUGH_S:
			_pass()
			return
	if _rest_left > 0.0:
		_rest_left -= delta
		return
	if _t < 0.0:
		if near and not _claw.is_staggered():
			_t = 0.0
			_attack.arm()
			_claw.start_parry_tell(WIND_UP_S, 0)
			_claw.swipe_tell_started.emit(1, WIND_UP_S)
		return
	_t += delta
	if _t < WIND_UP_S:
		_pose(true, _t / WIND_UP_S)
	var parry: Node = player.get_node_or_null(^"Abilities/Parry") if player != null else null
	_tick_cue(parry, player)
	if _t < WIND_UP_S:
		return
	# Strike only into an open parry window: a miss then costs nothing, not even a damage flash.
	if parry != null and bool(parry.call(&"is_window_open")) and _faced_by(player):
		_swipe()
		_attack.strike(player)
	elif _t >= WIND_UP_S + Tune.data.parry_late_grace_s:
		_swipe()
		_stop()
		_misses += 1
		if _misses >= MISSES_LET_THROUGH:
			_pass()


## True in the moment a press is sure to parry.
func is_about_to_hit() -> bool:
	return _t >= WIND_UP_S - PRESS_NOW_S


func is_closed() -> bool:
	return not _open


func get_claw() -> Node3D:
	return _claw


## No lesson to give (prompts off, already learned): the way is clear and nothing waits behind it.
func open_now() -> void:
	if _open:
		return
	_open = true
	_end_cue()
	_attack.disarm()
	_gate_shape.set_deferred(&"disabled", true)
	_gate.position.y = OPEN_LIFT_M
	if is_instance_valid(_claw):
		_claw.queue_free()


func _pass() -> void:
	if _open:
		return
	_open = true
	_end_cue()
	_stop()
	_gate_shape.set_deferred(&"disabled", true)
	create_tween().tween_property(_gate, "position:y", OPEN_LIFT_M, OPEN_S).set_trans(Tween.TRANS_QUAD)
	_claw.apply_damage(1.0e12, self)
	parried.emit()


func _on_parried(_by: Node) -> void:
	_end_cue()
	_parries += 1
	_stop()
	progressed.emit(_parries, PARRIES_NEEDED)
	if _parries >= PARRIES_NEEDED:
		_pass()


## The first swipe only: hold time just before the hit until the player presses.
func _tick_cue(parry: Node, player: Node3D) -> void:
	if _cue_since_ms >= 0:
		var pressed: bool = parry != null and bool(parry.call(&"is_window_open"))
		if pressed or Time.get_ticks_msec() - _cue_since_ms > int(CUE_MAX_REAL_S * 1000.0):
			_end_cue()
	elif not _cue_used and is_about_to_hit() and parry != null and _faced_by(player) \
			and not bool(parry.call(&"is_window_open")):
		_cue_used = true
		_cue_since_ms = Time.get_ticks_msec()
		HurtboxScript.begin_slow(CUE_SCALE)
		cue.emit(true)


func _end_cue() -> void:
	if _cue_since_ms < 0:
		return
	_cue_since_ms = -1
	HurtboxScript.end_slow()
	cue.emit(false)


func _faced_by(player: Node3D) -> bool:
	var to: Vector3 = global_position - player.global_position
	to.y = 0.0
	var ahead: Vector3 = -player.global_basis.z
	ahead.y = 0.0
	return to.length_squared() < 0.01 or rad_to_deg(ahead.angle_to(to)) <= Tune.data.parry_arc_deg * 0.5


func _swipe() -> void:
	_claw.stop_parry_tell()
	_strike_left = STRIKE_S
	_pose(false, 0.0)
	var look: Node = _claw.get_node_or_null(^"VisualRoot")
	if look != null:
		look.call(&"set_swipe_strike", true, 1, 1.0)


func _pose(telling: bool, progress: float) -> void:
	var look: Node = _claw.get_node_or_null(^"VisualRoot")
	if look == null:
		return
	look.call(&"set_swipe_strike", false, 1, 0.0)
	look.call(&"set_swipe_tell", telling, 1 if telling else 0, progress)


func _stop() -> void:
	_t = -1.0
	_rest_left = REST_S
	_attack.disarm()
	if is_instance_valid(_claw):
		_claw.stop_parry_tell()


func _build_gate() -> void:
	var body := StaticBody3D.new()
	body.name = "Gate"
	body.position.z = GATE_Z
	add_child(body)
	_gate_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	# taller than the bars: no jump clears it
	box.size = Vector3(GATE_WIDTH_M, GATE_HEIGHT_M + 1.0, 0.2)
	_gate_shape.shape = box
	_gate_shape.position.y = box.size.y * 0.5
	body.add_child(_gate_shape)
	_gate = Node3D.new()
	_gate.name = "Bars"
	body.add_child(_gate)
	var iron: ShaderMaterial = _paint(IRON)
	var rust: ShaderMaterial = _paint(RUST)
	var half: float = GATE_WIDTH_M * 0.5
	var x: float = -half + 0.3
	while x <= half - 0.25:
		_box(_gate, Vector3(0.09, GATE_HEIGHT_M, 0.09), Vector3(x, GATE_HEIGHT_M * 0.5, 0.0), iron)
		_box(_gate, Vector3(0.14, 0.18, 0.14), Vector3(x, GATE_HEIGHT_M + 0.02, 0.0), rust)
		x += 0.52
	for y: float in [0.22, GATE_HEIGHT_M - 0.3]:
		_box(_gate, Vector3(GATE_WIDTH_M, 0.2, 0.16), Vector3(0.0, y, 0.0), rust)
		var bolt: float = -half + 0.56
		while bolt < half - 0.4:
			_box(_gate, Vector3(0.08, 0.08, 0.04), Vector3(bolt, y, 0.1), iron)
			bolt += 1.04
	# the frame the gate slides up in: two guide posts and the beam that carries it
	for side: float in [-1.0, 1.0]:
		_box(body, Vector3(0.36, FRAME_HEIGHT_M, 0.36), Vector3(side * (half - 0.18), FRAME_HEIGHT_M * 0.5, 0.22), iron)
	_box(body, Vector3(GATE_WIDTH_M, 0.4, 0.4), Vector3(0.0, FRAME_HEIGHT_M, 0.22), rust)


func _paint(color: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("albedo_color", color)
	m.set_shader_parameter("roughness_value", 0.9)
	m.set_shader_parameter("specular_strength", 0.1)
	return m


func _box(parent: Node3D, size: Vector3, at: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	parent.add_child(mi)
