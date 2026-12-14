extends Node
## The gun feels alive (#2045): fire, reload, empty, switch, draw, inspect and movement animations.
## Child of the `MultiF` gun. It is only picture: it reads the gun's state and never changes firing,
## damage or timing. It moves three things the gun's own recoil and tests don't touch: the `MultiF`
## root (the whole-gun pose), the model's pieces (bolt, magazines, barrels) and the gloved hands.

const GunHands := preload("res://weapons/multi_f/gun_hands.gd")

## Where the whole gun turns about, in the camera's space (near the grip).
const PIVOT := Vector3(0.102, -0.095, -0.17)
## After the magazine seats: the slam's shake and settle. Purely cosmetic, any action runs over it.
const SEAT_TAIL_S := 0.22
const INSPECT_HOLD_S := 0.35
const INSPECT_S := 2.6
const DRAW_S := 0.38
const PARRY_TUCK_S := 0.45
const THROW_S := 0.4
const FIRE_S := 0.16
const RAGE_FIRE_SCALE := 1.8
## Volley barrels fire one after another this far apart.
const BARREL_STEP_S := 0.03
const BARREL_AXES: Array[Vector2] = [Vector2(-0.0235, 0.1045), Vector2(0.0235, 0.1045), Vector2(-0.0235, 0.0575), Vector2(0.0235, 0.0575)]
const INTERRUPTS: Array[StringName] = [&"fire", &"parry", &"grapple", &"satchel", &"rage", &"dash", &"jump",
		&"mode_next", &"mode_prev", &"mode_pistol", &"mode_rifle", &"mode_volley"]
const MAGAZINE: Dictionary = {&"pistol": &"pistol_magazine", &"rifle": &"rifle_magazine", &"volley": &"volley_magazine"}
## Where the left hand holds each mode (model space).
const LEFT_HOLD: Dictionary = {
	&"pistol": Vector3(-0.03, -0.05, -0.02),
	&"rifle": Vector3(-0.01, -0.005, -0.47),
	&"volley": Vector3(-0.015, -0.02, -0.43),
}
const RIGHT_HOLD := Vector3(0.012, -0.022, -0.025)
## The pistol reload's beats, as shares of the reload time (#2108). The slap is two frames long.
const PISTOL_SWAP_U := 0.24
const PISTOL_SLAP_U := 0.79
const PISTOL_KICK_U := 0.034
const PISTOL_POS: Array = [[0.0, Vector3.ZERO], [0.07, Vector3(0.006, -0.012, 0.01)], [0.2, Vector3(-0.026, 0.038, 0.0)],
		[0.46, Vector3(-0.022, 0.032, 0.0)], [0.66, Vector3(-0.028, 0.04, 0.0)], [0.76, Vector3(-0.022, 0.046, 0.0)],
		[0.86, Vector3(-0.018, 0.022, 0.006)], [0.93, Vector3(-0.008, -0.006, 0.0)], [1.0, Vector3(-0.012, 0.004, 0.0)]]
const PISTOL_ROT: Array = [[0.0, Vector3.ZERO], [0.07, Vector3(-0.2, 0.0, 0.2)], [0.2, Vector3(0.42, 0.34, -0.8)],
		[0.46, Vector3(0.34, 0.3, -0.7)], [0.66, Vector3(0.44, 0.34, -0.82)], [0.76, Vector3(0.3, 0.3, -0.72)],
		[0.86, Vector3(0.14, 0.2, -0.25)], [0.93, Vector3(-0.08, 0.05, 0.3)], [1.0, Vector3(0.0, 0.08, 0.2)]]
const BREAK_HINGE := Vector3(0.0, 0.02, -0.39)
const RIFLE_HINGE := Vector3(0.0, 0.14, -0.38)

var _gun: Node3D
var _player: Node
var _camera: Node3D
var _space: Node3D
## In the model's coordinates but outside `Model`: hands, shells and barrels are not gun pieces.
var _rig: Node3D
var _barrel_rig: Node3D
var _pieces: Dictionary = {}
## Per piece: what this script last wrote, so a clamp tween or `show_mode` stays in charge of the rest.
var _written: Dictionary = {}
var _added: Dictionary = {}
var _barrels: Array[Node3D] = []
var _right: GunHands
var _left: GunHands
var _held_shells: Node3D
var _shells: Array[Dictionary] = []

var _time: float = 0.0
var _fire_age: float = 99.0
var _fire_scale: float = 1.0
var _reload_total: float = 0.0
var _reload_u: float = -1.0
var _reload_mode: StringName = &""
var _tail_age: float = 99.0
var _dumped: bool = false
var _switch_total: float = 0.0
var _draw_age: float = 0.0
var _inspect_age: float = -1.0
var _reload_held: float = 0.0
var _reload_hold_ok: bool = false
var _parry_age: float = 99.0
var _throw_age: float = 99.0
var _dry_age: float = 99.0
var _dash: float = 0.0
var _grapple: float = 0.0
var _grappling: bool = false
var _land: float = 0.0
var _land_vel: float = 0.0
var _bob_phase: float = 0.0
var _bob: float = 0.0
var _sway: Vector2 = Vector2.ZERO
var _last_look: Vector2 = Vector2.INF
var _had_input: bool = true
var _tumbling: float = 0.0


func _ready() -> void:
	_gun = get_parent() as Node3D
	_camera = _gun.get_parent() as Node3D
	# the gun's own _ready runs after its children's: wait for its parts
	_setup.call_deferred()


func _setup() -> void:
	var parts: RefCounted = _gun.get("_parts")
	if parts == null:
		return
	_space = parts.call("space") as Node3D
	if _space == null:
		return
	_pieces = parts.get("_pieces")
	var viewmodel := _gun.get_node(^"Viewmodel") as Node3D
	_rig = Node3D.new()
	_rig.name = "Rig"
	viewmodel.add_child(_rig)
	_rig.transform = viewmodel.global_transform.affine_inverse() * _space.global_transform
	_barrel_rig = Node3D.new()
	_rig.add_child(_barrel_rig)
	_split_barrels()
	_right = GunHands.new(_rig, Vector3(-0.3, 0.45, -0.85), Vector3(1.0, -0.1, 0.0), false)
	_left = GunHands.new(_rig, Vector3(0.45, 0.5, -0.75), Vector3(-0.6, -0.8, 0.0), true)
	_right.root.position = RIGHT_HOLD
	_left.root.position = LEFT_HOLD[_gun.call("current_mode")]
	_held_shells = Node3D.new()
	_left.root.add_child(_held_shells)
	for i: int in 4:
		var shell := _make_shell(true)
		shell.position = Vector3((i % 2) * 0.047 - 0.023, 0.04 + (i / 2) * 0.047, -0.03)
		_held_shells.add_child(shell)
	_held_shells.visible = false

	_gun.connect(&"reload_started", _on_reload_started)
	_gun.connect(&"dry_fired", func(_m: StringName) -> void: _dry_age = 0.0)
	Events.reload_finished.connect(_on_reload_finished)
	Events.reload_cancelled.connect(_on_reload_cancelled)
	Events.grapple_started.connect(func(_p: Node3D) -> void: _grappling = true)
	Events.grapple_ended.connect(_on_grapple_ended)
	Events.player_landed.connect(_on_landed)
	Events.player_respawned.connect(draw)
	_player = _camera.get_parent() if _camera != null else null
	_connect_ability(^"Abilities/Parry", &"swing_started", func() -> void: _parry_age = 0.0; stop_inspect())
	_connect_ability(^"Abilities/Satchel", &"thrown", func(_c: Node3D) -> void: _throw_age = 0.0; stop_inspect())
	_connect_ability(^"Abilities/RageDash", &"started", _on_dash)


func _connect_ability(path: NodePath, signal_name: StringName, handler: Callable) -> void:
	var node: Node = _player.get_node_or_null(path) if _player != null else null
	if node != null and node.has_signal(signal_name):
		node.connect(signal_name, handler)


## Plays the draw: at level start, after a grapple and after a cinematic.
func draw() -> void:
	_draw_age = 0.0


## A shot left the gun (`multi_f.gd` calls this; it changes no timing).
func fire(rage: bool) -> void:
	_fire_age = 0.0
	_fire_scale = RAGE_FIRE_SCALE if rage else 1.0
	_draw_age = DRAW_S
	_tail_age = SEAT_TAIL_S
	stop_inspect()
	var mode: StringName = _gun.call("current_mode")
	if mode != &"volley" and _space != null:
		_eject(Vector3(0.03, 0.075, -0.13), Vector3(0.9 + randf() * 0.4, 0.8 + randf() * 0.3, 0.2), false)


func is_inspecting() -> bool:
	return _inspect_age >= 0.0


func stop_inspect() -> void:
	_inspect_age = -1.0


## 0..1 through the running reload, or -1 with none.
func reload_progress() -> float:
	return _reload_u


func _on_reload_started(mode: StringName) -> void:
	_reload_mode = mode
	_reload_total = maxf(float(_gun.get("_reload_left")), 0.01)
	_reload_u = 0.0
	_dumped = false
	_tail_age = 99.0
	_draw_age = DRAW_S
	stop_inspect()


## The magazine seats on the tick the ammo fills.
func _on_reload_finished(_mode: StringName) -> void:
	if _reload_u < 0.0:
		return
	_reload_u = -1.0
	_tail_age = 0.0


func _on_reload_cancelled(_mode: StringName) -> void:
	_reload_u = -1.0
	_tail_age = 99.0


func _on_grapple_ended() -> void:
	if _grappling:
		_grappling = false
		draw()


func _on_landed(_cause: StringName, _position: Vector3, air_time_s: float) -> void:
	_land_vel -= clampf(air_time_s, 0.2, 1.2) * 0.45


func _on_dash(direction: Vector3) -> void:
	var side: float = direction.dot(_camera.global_basis.x) if _camera != null else 0.0
	_dash = 1.0 if side >= 0.0 else -1.0
	stop_inspect()


func _physics_process(delta: float) -> void:
	if _right == null:
		return
	_time += delta
	_fire_age += delta
	_parry_age += delta
	_throw_age += delta
	_dry_age += delta
	_tail_age += delta
	_draw_age += delta
	_tumbling += delta
	var mode: StringName = _gun.call("current_mode")
	var switch_left: float = float(_gun.get("_switch_left"))
	if switch_left > 0.0:
		_switch_total = maxf(_switch_total, switch_left + delta)
		stop_inspect()
		_tail_age = 99.0
	else:
		_switch_total = 0.0
	if _reload_u >= 0.0:
		_reload_u = clampf(1.0 - float(_gun.get("_reload_left")) / _reload_total, 0.0, 1.0)
	# A stand-in player (proof scenes) has no `input_enabled`: get() gives null, which counts as on.
	var input: bool = _player == null or _player.get("input_enabled") != false
	if input and not _had_input:
		draw()
	_had_input = input
	_step_inspect(delta, mode, input)

	var pose: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	_pose_actions(pose, mode, switch_left)
	_pose_movement(pose, delta)
	var basis := Basis.from_euler(pose[1])
	_gun.transform = Transform3D(basis, PIVOT + pose[0] - basis * PIVOT)
	_move_pieces(mode)
	_move_hands(mode, switch_left, delta)
	var block := _pieces.get(&"volley_block") as MeshInstance3D
	if block != null:
		_barrel_rig.transform = block.transform
		_barrel_rig.visible = block.visible
	_step_shells(delta)


func _step_inspect(delta: float, mode: StringName, input: bool) -> void:
	if not Input.is_action_pressed(&"reload"):
		_reload_held = 0.0
		_reload_hold_ok = true
	var full: bool = int(_gun.call("in_mag", mode)) >= _mag_size(mode)
	var free: bool = input and full and not _gun.call("is_reloading") and not _gun.call("is_switching")
	if _inspect_age >= 0.0:
		_inspect_age += delta
		if _inspect_age >= INSPECT_S or not free or _any_action():
			stop_inspect()
		return
	if not Input.is_action_pressed(&"reload"):
		return
	# only a hold that started with a full magazine: a reload that just ended never turns into it
	if not free or _any_action():
		_reload_hold_ok = false
		_reload_held = 0.0
		return
	if not _reload_hold_ok:
		return
	_reload_held += delta
	if _reload_held >= INSPECT_HOLD_S:
		_inspect_age = 0.0
		_reload_hold_ok = false


func _any_action() -> bool:
	for action: StringName in INTERRUPTS:
		if InputMap.has_action(action) and Input.is_action_pressed(action):
			return true
	return false


func _mag_size(mode: StringName) -> int:
	return int(Tune.data.get("%s_mag_size" % mode))


## Keyframes `[[t, value], ...]`, eased between them.
static func _keys(t: float, keys: Array) -> Variant:
	if t <= keys[0][0]:
		return keys[0][1]
	for i: int in range(1, keys.size()):
		if t <= keys[i][0]:
			var w: float = smoothstep(0.0, 1.0, (t - keys[i - 1][0]) / (keys[i][0] - keys[i - 1][0]))
			return lerp(keys[i - 1][1], keys[i][1], w)
	return keys[-1][1]


## Whole-gun pose for the running action: `[offset, euler]`.
func _pose_actions(pose: Array[Vector3], mode: StringName, switch_left: float) -> void:
	if _reload_u >= 0.0:
		var u: float = _reload_u
		match _reload_mode:
			&"pistol":
				# flick, bring the magazine well up to the eye, kick as it is slapped home, settle
				# (it ends where the shared seat tail starts, so nothing jumps)
				pose[0] += _keys(u, PISTOL_POS)
				pose[1] += _keys(u, PISTOL_ROT)
				var kick: float = 1.0 if u >= PISTOL_SLAP_U and u < PISTOL_SLAP_U + PISTOL_KICK_U else 0.0
				pose[0] += Vector3(-0.004, 0.016, 0.006) * kick
				pose[1] += Vector3(0.22, 0.0, 0.08) * kick
			&"rifle":
				# held low and leaned away: the magazine seats on top, right under the crosshair
				pose[0] += _keys(u, [[0.0, Vector3.ZERO], [0.07, Vector3(0.0, 0.01, 0.01)], [0.2, Vector3(0.022, -0.05, 0.005)],
						[0.85, Vector3(0.022, -0.05, 0.005)], [1.0, Vector3(0.012, -0.026, 0.0)]])
				pose[1] += _keys(u, [[0.0, Vector3.ZERO], [0.07, Vector3(0.1, 0.0, 0.1)], [0.2, Vector3(-0.1, 0.02, -0.45)],
						[0.6, Vector3(-0.08, 0.02, -0.4)], [0.85, Vector3(0.02, 0.02, -0.3)], [1.0, Vector3(-0.08, 0.04, -0.2)]])
			&"volley":
				# held low: the broken-open breech and the shells stay under the crosshair
				pose[0] += _keys(u, [[0.0, Vector3.ZERO], [0.08, Vector3(0.0, -0.02, 0.01)], [0.25, Vector3(0.01, -0.042, 0.0)],
						[0.84, Vector3(0.01, -0.042, 0.0)], [1.0, Vector3(0.0, -0.01, 0.0)]])
				pose[1] += _keys(u, [[0.0, Vector3.ZERO], [0.08, Vector3(-0.12, 0.0, 0.0)], [0.25, Vector3(0.1, 0.1, 0.18)],
						[0.84, Vector3(0.09, 0.09, 0.16)], [0.93, Vector3(-0.08, 0.06, 0.1)], [1.0, Vector3(0.04, 0.03, 0.05)]])
	elif _tail_age < SEAT_TAIL_S:
		# the slam: a jolt that overshoots and settles from the seated pose back to rest
		var p: float = _tail_age / SEAT_TAIL_S
		var left: float = (1.0 - p) * (1.0 - p)
		pose[0] += Vector3(-0.012, 0.004 + 0.016 * sin(p * TAU), 0.0) * left
		pose[1] += Vector3(0.18 * sin(p * TAU * 1.25), 0.08, 0.2) * left
	if switch_left > 0.0 and _switch_total > 0.0:
		var s: float = sin(PI * clampf(1.0 - switch_left / _switch_total, 0.0, 1.0))
		pose[0] += Vector3(-0.008, 0.004, 0.006) * s
		pose[1] += Vector3(0.1, 0.12, 0.5) * s
	if _draw_age < DRAW_S:
		var d: float = _draw_age / DRAW_S
		var back: float = 1.0 + 2.4 * pow(d - 1.0, 3.0) + 1.4 * pow(d - 1.0, 2.0)  # ease out, overshooting
		pose[0] += Vector3(0.0, -0.09, 0.0) * (1.0 - back)
		pose[1] += Vector3(-0.35, -0.1, 0.45) * (1.0 - back)
	if _inspect_age >= 0.0:
		var t: float = _inspect_age / INSPECT_S
		# held low, so the turning gun never crosses the crosshair
		pose[0] += _keys(t, [[0.0, Vector3.ZERO], [0.12, Vector3(0.018, -0.034, -0.01)], [0.85, Vector3(0.018, -0.034, -0.01)], [1.0, Vector3.ZERO]])
		pose[1] += _keys(t, [[0.0, Vector3.ZERO], [0.06, Vector3(-0.08, -0.1, 0.0)], [0.2, Vector3(0.04, 0.55, -0.25)],
				[0.45, Vector3(0.06, 0.48, -0.3)], [0.62, Vector3(0.04, -0.15, 0.95)], [0.82, Vector3(0.06, -0.1, 0.85)], [1.0, Vector3.ZERO]])
	if _fire_age < FIRE_S and _fire_scale > 1.0:
		var r: float = 1.0 - _fire_age / FIRE_S
		pose[1] += Vector3(0.14, 0.0, 0.12) * r * r
	if _dry_age < 0.14:
		var n: float = sin(PI * _dry_age / 0.14)
		pose[0] += Vector3(0.0, -0.004, 0.008) * n
		pose[1] += Vector3(-0.06, 0.0, 0.05) * n


## The movement layer, on top of everything, scaled by the camera-shake option.
func _pose_movement(pose: Array[Vector3], delta: float) -> void:
	var k: float = clampf(Tune.data.impact_feel_intensity, 0.0, 2.0)
	var body := _player as CharacterBody3D
	var flat: float = Vector2(body.velocity.x, body.velocity.z).length() if body != null else 0.0
	var run: float = clampf(flat / maxf(Tune.data.player_run_speed, 0.1), 0.0, 1.2)
	var floored: bool = body != null and body.is_on_floor()
	_bob = move_toward(_bob, run if floored else 0.0, delta * 6.0)
	_bob_phase += delta * 11.0 * _bob
	var look := Vector2.ZERO
	if _camera != null:
		look = Vector2(_camera.global_rotation.y, _camera.global_rotation.x)
	var turn := Vector2.ZERO
	if _last_look != Vector2.INF and delta > 0.0:
		turn = Vector2(wrapf(look.x - _last_look.x, -PI, PI), look.y - _last_look.y) / delta
	_last_look = look
	var lag := Vector2(clampf(turn.x * 0.012, -0.09, 0.09), clampf(-turn.y * 0.012, -0.07, 0.07))
	_sway = _sway.lerp(lag, 1.0 - exp(-12.0 * delta))
	_land_vel += (-_land * 180.0 - _land_vel * 16.0) * delta
	_land += _land_vel * delta
	_dash = move_toward(_dash, 0.0, delta * 3.0)
	_grapple = move_toward(_grapple, 1.0 if _grappling else 0.0, delta * 7.0)

	var breath: float = sin(_time * 1.8)
	var pos := Vector3(0.0, breath * 0.0016, 0.0)
	var rot := Vector3(breath * 0.006, 0.0, 0.0)
	pos += Vector3(sin(_bob_phase) * 0.007, -absf(cos(_bob_phase)) * 0.007, 0.0) * _bob
	rot += Vector3(0.0, 0.0, sin(_bob_phase) * 0.025) * _bob
	pos += Vector3(_sway.x * 0.14, _sway.y * 0.1, 0.0)
	rot += Vector3(_sway.y, -_sway.x, _sway.x * 0.6)
	pos.y += clampf(_land, -0.06, 0.03) * 0.6
	rot.x += clampf(_land, -0.06, 0.03) * 2.0
	var tilt: float = sin(PI * clampf(absf(_dash), 0.0, 1.0)) * signf(_dash)
	pos += Vector3(tilt * 0.022, -absf(tilt) * 0.01, 0.0)
	rot.z += -tilt * 0.55
	pos += Vector3(-0.012, -0.012, 0.024) * _grapple
	rot += Vector3(0.14, 0.0, 0.22) * _grapple
	if _parry_age < PARRY_TUCK_S:
		var w: float = clampf(minf(_parry_age / 0.07, (PARRY_TUCK_S - _parry_age) / 0.18), 0.0, 1.0)
		pos += Vector3(0.05, -0.022, 0.012) * w
		rot += Vector3(0.05, -0.3, -0.55) * w
	if _throw_age < THROW_S:
		var w: float = sin(PI * _throw_age / THROW_S)
		pos += Vector3(0.032, -0.02, 0.012) * w
		rot += Vector3(-0.12, -0.12, -0.3) * w
	pose[0] += pos * k
	pose[1] += rot * k


## The bolt, trigger, magazines, break action and volley barrels.
func _move_pieces(mode: StringName) -> void:
	var handle := Vector3.ZERO
	var trigger := Vector3.ZERO
	var receiver := Vector3.ZERO
	var barrel_z: Array[float] = [0.0, 0.0, 0.0, 0.0]
	var fire_s: float = FIRE_S * (1.3 if _fire_scale > 1.0 else 1.0)
	if _fire_age < fire_s:
		var cycle: float = _keys(_fire_age / fire_s, [[0.0, 0.3], [0.2, 1.0], [0.75, -0.12], [1.0, 0.0]])
		handle.z = 0.055 * cycle * _fire_scale
		trigger.z = 0.012 * (1.0 - _fire_age / fire_s)
		if mode == &"rifle":
			receiver.z = 0.014 * cycle * _fire_scale
	if mode == &"volley":
		for i: int in 4:
			var t: float = (_fire_age - BARREL_STEP_S * i) / 0.22
			if t > 0.0 and t < 1.0:
				barrel_z[i] = 0.075 * _fire_scale * float(_keys(t, [[0.0, 0.0], [0.18, 1.0], [0.7, -0.14], [1.0, 0.0]]))
	# empty: the bolt stays open
	if int(_gun.call("in_mag", mode)) <= 0 and _reload_u < 0.0:
		handle.z = 0.055

	var mags: Dictionary = {}
	var broke: float = 0.0
	if _reload_u >= 0.0:
		var u: float = _reload_u
		match _reload_mode:
			&"pistol":
				mags[&"pistol_magazine"] = _pistol_magazine(u)
				# racked by the left hand: pulled back, let go; an empty pistol's bolt stays open until then
				var open: float = 0.055 if int(_gun.call("in_mag", mode)) <= 0 else 0.0
				handle.z = _keys(u, [[0.84, open], [0.89, 0.075], [0.92, 0.0]])
			&"rifle":
				if u < 0.48:
					mags[&"rifle_magazine"] = [
						_keys(u, [[0.14, Vector3.ZERO], [0.24, Vector3(0.0, 0.05, 0.0)], [0.47, Vector3(0.6, -0.15, 0.15)]]),
						Vector3(float(_keys(u, [[0.1, 0.0], [0.24, 0.45], [0.47, 1.4]])), 0.0, float(_keys(u, [[0.24, 0.0], [0.47, -2.4]]))),
						RIFLE_HINGE]
				else:
					mags[&"rifle_magazine"] = [
						_keys(u, [[0.5, Vector3(-0.45, -0.3, 0.1)], [0.74, Vector3(-0.02, 0.1, -0.01)], [0.86, Vector3(0.0, 0.045, -0.01)], [1.0, Vector3.ZERO]]),
						Vector3(float(_keys(u, [[0.55, 0.6], [0.8, -0.4], [0.9, -0.25], [1.0, 0.0]])), 0.0, float(_keys(u, [[0.5, 0.7], [0.8, 0.0]]))),
						RIFLE_HINGE]
			&"volley":
				broke = _keys(u, [[0.1, 0.0], [0.24, -0.78], [0.28, -0.68], [0.84, -0.7], [0.9, -0.76], [1.0, 0.0]])
				if u >= 0.3 and not _dumped:
					_dumped = true
					for axis: Vector2 in BARREL_AXES:
						var at := Vector3(axis.x, axis.y, -0.4)
						at = BREAK_HINGE + Basis(Vector3.RIGHT, broke) * (at - BREAK_HINGE)
						_eject(at, Vector3((axis.x * 14.0) + randf_range(-0.15, 0.35), 0.45 + axis.y * 3.0, 0.9 + randf() * 0.3), true)

	_place(&"charging_handle", handle)
	_place(&"trigger", trigger)
	_place(&"upper_receiver", receiver)
	for id: StringName in [&"pistol_magazine", &"rifle_magazine", &"volley_magazine"]:
		var spec: Array = mags.get(id, [Vector3.ZERO, Vector3.ZERO])
		if id == &"volley_magazine" and broke != 0.0:
			spec = [Vector3.ZERO, Vector3(broke, 0.0, 0.0), BREAK_HINGE]
		_place(id, spec[0], spec[1], spec[2] if spec.size() > 2 else Vector3.INF)
	_place(&"volley_block", Vector3.ZERO, Vector3(broke, 0.0, 0.0), BREAK_HINGE)
	for i: int in _barrels.size():
		_barrels[i].position.z = barrel_z[i]


## A camera-space vector (metres on screen: down is down) in the gun model's space.
func _from_camera(v: Vector3) -> Vector3:
	return (_camera.global_basis.inverse() * _rig.global_basis).inverse() * v


## The old magazine slides out of the well and falls; the fresh one comes up from below, is fed
## in, pulled back a little and slapped home. `[offset, euler]`.
func _pistol_magazine(u: float) -> Array:
	if u < PISTOL_SWAP_U:
		var slide: float = _keys(u, [[0.08, 0.0], [0.14, 0.1]])
		var fall: float = clampf((u - 0.12) / (PISTOL_SWAP_U - 0.12), 0.0, 1.0)
		return [Vector3(0.0, -slide, 0.0) + _from_camera(Vector3(-0.02, -0.17, 0.0)) * fall * fall,
				Vector3(2.2, 0.0, 1.4) * fall]
	var seat: float = _keys(u, [[0.4, 0.17], [0.62, 0.09], [0.69, 0.04], [0.76, 0.085], [PISTOL_SLAP_U, 0.0]])
	var below: Vector3 = _keys(u, [[PISTOL_SWAP_U, Vector3(-0.05, -0.085, 0.0)], [0.36, Vector3(-0.016, -0.018, 0.0)],
			[0.54, Vector3.ZERO]])
	return [Vector3(0.0, -seat, 0.0) + _from_camera(below), Vector3.ZERO]


## Offsets and turns a piece about `pivot` (its own middle when not given) on top of where the gun put it.
func _place(id: StringName, offset: Vector3, euler := Vector3.ZERO, pivot := Vector3.INF) -> void:
	var mesh := _pieces.get(id) as MeshInstance3D
	if mesh == null or mesh.mesh == null:
		return
	var base: Vector3 = mesh.position
	if _written.has(id) and mesh.position.is_equal_approx(_written[id]):
		base = mesh.position - _added[id]
	var added: Vector3 = offset
	var basis := Basis.from_euler(euler)
	if euler != Vector3.ZERO:
		if pivot == Vector3.INF:
			pivot = mesh.mesh.get_aabb().get_center()
		added += pivot - basis * pivot
	mesh.basis = basis
	mesh.position = base + added
	_written[id] = mesh.position
	_added[id] = added


func _move_hands(mode: StringName, switch_left: float, delta: float) -> void:
	var left: Vector3 = LEFT_HOLD[mode]
	var follow: float = 18.0
	_held_shells.visible = false
	var right: Vector3 = RIGHT_HOLD
	var turn := Basis.IDENTITY
	if _reload_u >= 0.0:
		var u: float = _reload_u
		follow = 40.0
		match _reload_mode:
			&"pistol":
				left = _pistol_hand(u)
				follow = 60.0
				# the forearm keeps coming from below while the gun rolls over
				var back := _gun.basis.get_rotation_quaternion().inverse()
				turn = Basis(Quaternion.IDENTITY.slerp(back, float(_keys(u, [[0.05, 0.0], [0.2, 1.0], [0.86, 1.0], [1.0, 0.0]]))))
			&"rifle":
				var mag := _pieces.get(MAGAZINE[_reload_mode]) as MeshInstance3D
				var center: Vector3 = mag.transform * mag.mesh.get_aabb().get_center() if mag != null else left
				var grab := Vector3(-0.045, 0.02, 0.02)
				if u < 0.3:
					left = _keys(u, [[0.0, left], [0.12, center + grab], [0.3, Vector3(-0.2, -0.3, 0.05)]])
				elif u < 0.5:
					left = Vector3(-0.3, -0.45, 0.1)
				else:
					left = center + grab
			&"volley":
				var breech := Vector3(-0.03, 0.09, -0.36)
				left = _keys(u, [[0.0, left], [0.12, Vector3(-0.03, -0.02, -0.5)], [0.3, Vector3(-0.06, -0.08, -0.45)],
						[0.48, Vector3(-0.3, -0.4, 0.05)], [0.72, breech + Vector3(-0.05, 0.05, 0.09)],
						[0.82, breech], [0.9, Vector3(-0.04, -0.03, -0.5)], [1.0, Vector3(-0.02, -0.06, -0.47)]])
				_held_shells.visible = u > 0.46 and u < 0.82
	if switch_left > 0.0 and _switch_total > 0.0:
		var s: float = sin(PI * clampf(1.0 - switch_left / _switch_total, 0.0, 1.0))
		left += Vector3(-0.16, -0.18, 0.05) * s
	if _inspect_age >= 0.0:
		left = Vector3(-0.18, -0.3, 0.0)
		follow = 9.0
	if _parry_age < PARRY_TUCK_S:
		left = Vector3(-0.35, -0.4, 0.05)  # the left arm is off parrying (#2046)
		follow = 40.0
	if _throw_age < THROW_S:
		left = _keys(_throw_age / THROW_S, [[0.0, Vector3(-0.25, -0.25, 0.0)], [0.3, Vector3(-0.3, 0.0, -0.15)],
				[0.6, Vector3(-0.22, 0.06, -0.55)], [1.0, Vector3(-0.15, -0.2, -0.4)]])
		follow = 40.0
	_left.root.position = _left.root.position.lerp(left, 1.0 - exp(-follow * delta))
	_right.root.position = right
	_left.root.basis = turn


## Down out of the way for the old magazine, up with the fresh one, under it for the slap, over
## to the slide to rack it, and back to the hold.
func _pistol_hand(u: float) -> Vector3:
	var hold: Vector3 = LEFT_HOLD[&"pistol"]
	var mag := _pieces.get(&"pistol_magazine") as MeshInstance3D
	var slide := _pieces.get(&"charging_handle") as MeshInstance3D
	if mag == null or mag.mesh == null or slide == null or slide.mesh == null:
		return hold
	var under: Vector3 = mag.transform * mag.mesh.get_aabb().get_center() + _from_camera(Vector3(-0.012, -0.016, 0.006))
	var on_slide: Vector3 = slide.transform * slide.mesh.get_aabb().get_center() + _from_camera(Vector3(-0.022, -0.004, 0.004))
	if u < PISTOL_SWAP_U:
		return _keys(u, [[0.0, hold], [0.1, hold + _from_camera(Vector3(-0.03, -0.01, 0.0))],
				[PISTOL_SWAP_U, hold + _from_camera(Vector3(-0.06, -0.08, 0.0))]])
	if u < PISTOL_SLAP_U + PISTOL_KICK_U:
		return under
	if u < 0.92:
		return under.lerp(on_slide, smoothstep(0.0, 1.0, (u - PISTOL_SLAP_U - PISTOL_KICK_U) / 0.05))
	return on_slide.lerp(hold, smoothstep(0.0, 1.0, (u - 0.92) / 0.08))


## The volley block is one mesh: cut its four barrels out so they can recoil one by one. The block
## keeps its old bounds, which the muzzle and the clipping rules are measured from.
func _split_barrels() -> void:
	var block := _pieces.get(&"volley_block") as MeshInstance3D
	if block == null or block.mesh == null or block.mesh.get_surface_count() == 0:
		return
	var source: Mesh = block.mesh
	var bounds: AABB = source.get_aabb()
	var data := MeshDataTool.new()
	var whole := ArrayMesh.new()
	whole.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, source.surface_get_arrays(0))
	if data.create_from_surface(whole, 0) != OK:
		return
	var tools: Array[SurfaceTool] = []
	for i: int in 5:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools.append(st)
	var counts: Array[int] = [0, 0, 0, 0, 0]
	for f: int in data.get_face_count():
		var part: int = 4
		for a: int in 4:
			var inside := true
			for c: int in 3:
				var v: Vector3 = data.get_vertex(data.get_face_vertex(f, c))
				if v.z > -0.483 or v.y < 0.035 or Vector2(v.x, v.y).distance_to(BARREL_AXES[a]) > 0.0238:
					inside = false
					break
			if inside:
				part = a
				break
		counts[part] += 1
		for c: int in 3:
			var index: int = data.get_face_vertex(f, c)
			tools[part].set_normal(data.get_vertex_normal(index))
			tools[part].set_uv(data.get_vertex_uv(index))
			tools[part].add_vertex(data.get_vertex(index))
	if counts[4] == 0 or counts.min() == 0:
		return
	var material: Material = source.surface_get_material(0)
	# two zero-area triangles at the old corners: the bounds stay, nothing extra is drawn
	for corner: Vector3 in [bounds.position, bounds.end]:
		for c: int in 3:
			tools[4].set_normal(Vector3.UP)
			tools[4].set_uv(Vector2.ZERO)
			tools[4].add_vertex(corner)
	var body: ArrayMesh = tools[4].commit()
	body.surface_set_material(0, material)
	for i: int in 4:
		var mesh: ArrayMesh = tools[i].commit()
		mesh.surface_set_material(0, material)
		var barrel := MeshInstance3D.new()
		barrel.mesh = mesh
		barrel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_barrel_rig.add_child(barrel)
		_barrels.append(barrel)
	block.mesh = body


func _make_shell(red: bool) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.016 if red else 0.009
	mesh.bottom_radius = mesh.top_radius
	mesh.height = 0.055 if red else 0.032
	mesh.radial_segments = 8
	mesh.rings = 1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("b9382a") if red else Color("e0a63c")
	mesh.material = mat
	var shell := MeshInstance3D.new()
	shell.mesh = mesh
	shell.rotation.x = PI * 0.5
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return shell


## A spent shell leaves from `at` (model space) and falls away.
func _eject(at: Vector3, velocity: Vector3, red: bool) -> void:
	var shell := _make_shell(red)
	_rig.add_child(shell)
	shell.position = at
	_shells.append({"node": shell, "vel": velocity, "age": 0.0})


func _step_shells(delta: float) -> void:
	for i: int in range(_shells.size() - 1, -1, -1):
		var s: Dictionary = _shells[i]
		var node := s["node"] as Node3D
		var vel: Vector3 = s["vel"]
		vel.y -= 4.5 * delta
		s["vel"] = vel
		s["age"] += delta
		if s["age"] > 0.5 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_shells.remove_at(i)
			continue
		node.position += vel * delta
		node.rotate_x(14.0 * delta)
		node.rotate_z(9.0 * delta)
