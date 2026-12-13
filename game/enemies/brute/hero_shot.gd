extends Node3D
## #2023: the Brute's hero moment, played by `EnemyIntro` the first time one is met. The ground jumps, dust
## falls, a scrap wall bursts and it walks through, plants its front legs, turns its head and spins the gatling
## up to white-hot at the camera. 5 s; the last pose holds behind the info card.
##
## Everything is a pure function of `shot_time`, which the `hero` animation drives, so seeking to any second
## (the intro does) gives the same picture. The body animation is keyed here on the game rig (`BruteVisual`'s
## skeleton, not its clips): key poses with eased segments, two-bone leg IK and a gait with world-planted feet.
## The enemy ends at the origin facing -Z. Sounds are the Brute's own takes, on the animation's method track.

const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
const AudioBusesScript := preload("res://audio/audio_buses.gd")
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")

## Cue -> [recorded id, level dB]. `whine` is the game's own spin-up whine.
const CUES: Dictionary = {
	&"footstep": [&"sfx_enemy_brute_footstep", 2.0],
	&"stomp_land": [&"sfx_enemy_brute_stomp_land", 4.0],
	&"wall_hit": [&"sfx_enemy_brute_wall_hit", 4.0],
	&"blast": [&"sfx_enemy_brute_tank_blast", -4.0],
	&"windup": [&"sfx_enemy_brute_charge_windup", 0.0],
	&"whine": [&"sfx_enemy_brute_whine", 2.0],
}

const HOLD_AT_S := 5.0
const BURST_S := 1.15
const WALL_Z := 0.55
const WALK_FROM_S := 0.95
const SLAM_S := 3.0
const SPIN_FROM_S := 3.6
const SPIN_FULL_S := 4.45
const SPIN_SPEED := 30.0

const LEG_IDS: Array[String] = ["FL", "FR", "RL", "RR"]
## Gait: touchdown phase of each leg in the cycle (4-beat lateral), cycle and swing length.
const LEG_PHASE: Array[float] = [0.25, 0.75, 0.0, 0.5]
const CYCLE_S := 0.6
const SWING_S := 0.24
## Where the front feet slam down, from their rest spot.
const PLANT_OUT_M := 0.24
const PLANT_FORWARD_M := 0.26

## Body z along the walk: [time, z].
const WALK_KEYS: Array = [[0.95, 3.4], [1.2, 3.0], [1.6, 2.15], [2.1, 1.15], [2.5, 0.4], [2.75, 0.08], [2.95, 0.0]]

## Key poses: [time, ease, {parameter: value}]. Parameters as in `tools/rig/characters/brute_actions.py`
## (degrees / metres, 0 = rest): x y body offset, rp rr body pitch (+ nose up) and roll, sp sy spine pitch and
## twist, hp hy head pitch and yaw (+ to its left), gp gy gun pitch and yaw, tk dk tank and drum jiggle.
## Ease shapes the segment arriving at the key: s smooth, l linear, o fast start, i slow start.
const POSE_KEYS: Array = [
	[0.0, "s", {"y": -0.2, "sp": 4.0, "hp": -16.0, "hy": 26.0, "gp": -8.0}],
	[0.95, "s", {"y": -0.34, "rp": -7.0, "sp": 7.0, "hp": -22.0, "hy": 26.0, "gp": -10.0}],  # coiled behind the wall
	[1.2, "o", {"y": -0.16, "rp": 6.0, "sp": -5.0, "hp": 8.0, "hy": 30.0, "gp": 6.0, "tk": -5.0, "dk": 4.0}],  # through
	[1.55, "s", {"y": -0.24, "rp": -3.0, "rr": 2.5, "sp": 3.0, "sy": 4.0, "hp": -6.0, "hy": 34.0, "gp": -4.0}],
	[1.85, "s", {"y": -0.19, "rp": 1.0, "rr": -2.5, "sp": -1.0, "sy": -3.0, "hp": 0.0, "hy": 36.0, "gp": 0.0}],
	[2.15, "s", {"y": -0.25, "rp": -3.0, "rr": 2.5, "sp": 3.0, "sy": 3.0, "hp": -7.0, "hy": 38.0, "gp": -4.0}],
	[2.45, "s", {"y": -0.19, "rp": 0.0, "rr": -1.5, "sp": 0.0, "hp": -2.0, "hy": 40.0, "gp": -1.0}],
	[2.84, "s", {"y": -0.04, "rp": 13.0, "sp": -8.0, "hp": 8.0, "hy": 42.0, "gp": 14.0, "tk": -4.0, "dk": -3.0}],  # rears
	[3.0, "i", {"y": -0.36, "rp": -8.0, "sp": 8.0, "hp": -18.0, "hy": 42.0, "gp": -10.0, "tk": 6.0, "dk": 4.0}],  # slam
	[3.17, "o", {"y": -0.13, "rp": 2.0, "sp": -2.0, "hp": -4.0, "hy": 42.0, "gp": 2.0, "tk": -3.0, "dk": -2.0}],
	[3.34, "s", {"y": -0.22, "rp": -2.0, "sp": 2.0, "sy": 7.0, "hp": -15.0, "hy": 50.0, "gp": -8.0, "gy": 12.0}],  # wind back
	[3.6, "o", {"y": -0.2, "rp": -1.0, "sp": -2.0, "sy": -6.0, "hp": 6.0, "hy": -10.0, "gp": -6.0, "gy": 16.0}],  # snap to us
	[3.8, "s", {"y": -0.2, "rp": -1.0, "sy": -2.0, "hp": -3.0, "hy": 3.0, "gp": -12.0, "gy": 20.0}],  # gun draws back
	[4.15, "o", {"y": -0.16, "rp": 4.0, "sp": -5.0, "hp": -5.0, "gp": 6.0}],  # and comes up past the mark
	[4.45, "s", {"y": -0.26, "rp": -4.0, "sp": 4.0, "hp": -8.0, "tk": 3.0, "dk": -2.0}],  # braced, white-hot
	[5.0, "s", {"y": -0.25, "rp": -3.5, "sp": 3.5, "hp": -7.0, "tk": 2.0, "dk": -1.5}],
]

## Camera: [time, position, look at]. One low arc from beside the wall to in front of the muzzle.
const CAM_KEYS: Array = [
	[0.0, Vector3(3.3, 0.55, -4.6), Vector3(0.0, 1.55, 0.5)],
	[1.1, Vector3(3.0, 0.55, -4.9), Vector3(0.0, 1.6, 0.4)],
	[3.0, Vector3(1.1, 0.6, -6.0), Vector3(0.0, 1.7, -0.6)],
	[4.45, Vector3(-0.85, 0.7, -5.6), Vector3(0.0, 1.8, -1.0)],
	[5.0, Vector3(-0.95, 0.72, -5.5), Vector3(0.0, 1.8, -1.0)],
]

## Ground shocks: [time, strength].
const SHOCKS: Array = [[0.25, 0.55], [0.7, 0.75], [BURST_S, 1.4], [SLAM_S, 1.3]]

## Driven by the `hero` animation.
var shot_time: float = 0.0:
	set(value):
		shot_time = value
		if _built:
			_apply(value)

var _built := false
var _skeleton: Skeleton3D
var _bones: Dictionary = {}
var _barrel: MeshInstance3D
var _leg_rest: Array[Dictionary] = []
var _footfalls: Array[Array] = [] # [time, position, strength], for dust and shake
var _steps: Array[Array] = [] # per leg: [[lift_s, land_s, from, to], ...]
var _plates: Array[Dictionary] = []
var _puffs: Array[Dictionary] = []
var _pebbles: Array[Dictionary] = []
var _glow: MeshInstance3D
var _glow_mat: StandardMaterial3D
var _rng := RandomNumberGenerator.new()
var _takes := TakesScript.new()

@onready var _camera: Camera3D = $Shot
@onready var _brute: BruteVisual = $Brute


func _ready() -> void:
	_rng.seed = 2023
	_skeleton = _brute.get_skeleton()
	if _skeleton == null:
		push_error("Brute hero shot: the rig did not load")
		return
	var tree: AnimationTree = _brute.get_animation_tree()
	if tree != null:
		tree.active = false # the shot poses the bones itself
	_skeleton.reset_bone_poses()
	for bone: String in ["root", "body_2", "rear_tank_2", "spine", "feed_drum_2", "head_2", "gatling", "barrel"]:
		_bones[bone] = _skeleton.find_bone(bone)
	for id: String in LEG_IDS:
		var thigh: int = _skeleton.find_bone("thigh_" + id)
		var shin: int = _skeleton.find_bone("shin_" + id)
		var hoof: int = _skeleton.find_bone("hoof_" + id)
		var hip_at: Vector3 = _skeleton.get_bone_global_rest(thigh).origin
		var knee_at: Vector3 = _skeleton.get_bone_global_rest(shin).origin
		var ankle_at: Vector3 = _skeleton.get_bone_global_rest(hoof).origin
		_leg_rest.append({"thigh": thigh, "shin": shin, "hoof": hoof, "ankle": ankle_at,
				"upper": knee_at - hip_at, "lower": ankle_at - knee_at})
	_barrel = _brute.get_barrel_arm_meshes()[1]
	_plan_steps()
	_build_wall()
	_build_dust()
	_build_glow()
	_built = true
	_apply(shot_time)
	if get_tree().current_scene == self:
		_stand_alone()


## Method track: one of the Brute's own takes. All are one-shots: nothing keeps sounding behind the card.
func play_cue(cue: StringName) -> void:
	var takes: Array = TakesScript.load_takes(CUES[cue][0])
	if takes.is_empty():
		return
	var player := get_node_or_null(NodePath("Sound_%s" % cue)) as AudioStreamPlayer3D
	if player == null:
		player = AudioStreamPlayer3D.new()
		player.name = "Sound_%s" % cue
		player.bus = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
		player.volume_db = CUES[cue][1]
		player.max_db = CUES[cue][1]
		player.unit_size = 8.0
		player.max_polyphony = 4
		player.position = Vector3(0.0, 1.8, 0.0)
		add_child(player)
	player.stream = _takes.pick(cue, takes)
	player.pitch_scale = _takes.pitch()
	player.play()


## Run on its own (no level): a floor, a sky and a sun, then the shot.
func _stand_alone() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#3a2a30")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8a7a80")
	env.ambient_light_energy = 0.7
	env.glow_enabled = true
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 145.0, 0.0)
	sun.light_color = Color("#ffd9b0")
	sun.shadow_enabled = true
	add_child(sun)
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(40.0, 40.0)
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	floor_node.material_override = _comic(Color("#5a4a44"))
	add_child(floor_node)
	_camera.make_current()
	($AnimationPlayer as AnimationPlayer).play(&"hero")


func _apply(time: float) -> void:
	var t: float = clampf(time, 0.0, HOLD_AT_S)
	_brute.position = Vector3(0.0, 0.0, _walk_z(t))
	var p: Dictionary = _pose_at(t)
	_skeleton.reset_bone_poses()
	_pose_body(p, t)
	for i: int in LEG_IDS.size():
		_solve_leg(i, _foot_at(i, t) - _brute.position, _hoof_pitch(i, t))
	_pose_camera(t)
	_pose_gun(t)
	_pose_wall(t)
	_pose_dust(t)


# ------------------------------------------------------------------ body

func _pose_at(t: float) -> Dictionary:
	var j := 0
	while j < POSE_KEYS.size() - 2 and t > POSE_KEYS[j + 1][0]:
		j += 1
	var a: Array = POSE_KEYS[j]
	var b: Array = POSE_KEYS[j + 1]
	var u: float = _ease(b[1], clampf((t - a[0]) / (b[0] - a[0]), 0.0, 1.0))
	var out: Dictionary = {}
	for key: String in ["x", "y", "rp", "rr", "sp", "sy", "hp", "hy", "gp", "gy", "tk", "dk"]:
		out[key] = lerpf(a[2].get(key, 0.0), b[2].get(key, 0.0), u)
	return out


func _ease(kind: String, u: float) -> float:
	match kind:
		"o":
			return 1.0 - pow(1.0 - u, 2.5)
		"i":
			return pow(u, 2.5)
		"l":
			return u
	return smoothstep(0.0, 1.0, u)


func _pose_body(p: Dictionary, t: float) -> void:
	# The gun shakes the whole frame as it spins up, and settles to a still pose by the hold.
	var shake: float = smoothstep(SPIN_FROM_S, SPIN_FULL_S, t) * (1.0 - smoothstep(4.7, HOLD_AT_S, t))
	var root_bone: int = _bones["root"]
	_skeleton.set_bone_pose_position(root_bone, _skeleton.get_bone_rest(root_bone).origin
			+ Vector3(p["x"] + 0.012 * shake * sin(t * 87.0), p["y"] + 0.008 * shake * sin(t * 111.0), 0.0))
	_turn("body_2", Vector3.BACK, p["rr"])
	_turn("body_2", Vector3.RIGHT, p["rp"])
	_turn("rear_tank_2", Vector3.RIGHT, p["tk"])
	_turn("spine", Vector3.UP, p["sy"])
	_turn("spine", Vector3.RIGHT, p["sp"])
	_turn("feed_drum_2", Vector3.RIGHT, p["dk"])
	_turn("head_2", Vector3.UP, p["hy"])
	_turn("head_2", Vector3.RIGHT, p["hp"])
	_turn("gatling", Vector3.UP, p["gy"])
	_turn("gatling", Vector3.RIGHT, p["gp"] + 0.9 * shake * sin(t * 97.0))


## Turns a bone about a model-space axis through its own head.
func _turn(bone: String, axis: Vector3, degrees: float) -> void:
	var index: int = _bones[bone]
	var pose: Transform3D = _skeleton.get_bone_global_pose(index)
	_point_basis(index, Basis(axis, deg_to_rad(degrees)) * pose.basis)


## Sets a bone's pose rotation so that its basis in skeleton space is `basis_wanted`.
func _point_basis(index: int, basis_wanted: Basis) -> void:
	var parent: int = _skeleton.get_bone_parent(index)
	var local: Basis = _skeleton.get_bone_global_pose(parent).basis.inverse() * basis_wanted
	_skeleton.set_bone_pose_rotation(index, local.orthonormalized().get_rotation_quaternion())


## Two-bone IK: thigh and shin reach `target` (skeleton space) for the ankle, knee forward.
func _solve_leg(i: int, target: Vector3, pitch_deg: float) -> void:
	var leg: Dictionary = _leg_rest[i]
	var thigh: int = leg["thigh"]
	var shin: int = leg["shin"]
	var upper: Vector3 = leg["upper"]
	var lower: Vector3 = leg["lower"]
	var hip: Vector3 = _skeleton.get_bone_global_pose(thigh).origin
	var l1: float = upper.length()
	var l2: float = lower.length()
	var to: Vector3 = target - hip
	var d: float = clampf(to.length(), absf(l1 - l2) + 0.01, 0.999 * (l1 + l2))
	var u: Vector3 = to.normalized()
	var forward: Vector3 = (Vector3.FORWARD - u * Vector3.FORWARD.dot(u)).normalized()
	var a: float = (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var knee: Vector3 = hip + u * a + forward * sqrt(maxf(l1 * l1 - a * a, 0.0))
	_point_basis(thigh, Basis(Quaternion(upper.normalized(), (knee - hip).normalized()))
			* _skeleton.get_bone_global_rest(thigh).basis)
	var knee_now: Vector3 = _skeleton.get_bone_global_pose(shin).origin
	_point_basis(shin, Basis(Quaternion(lower.normalized(), (target - knee_now).normalized()))
			* _skeleton.get_bone_global_rest(shin).basis)
	var hoof: int = leg["hoof"]
	_point_basis(hoof, Basis(Vector3.RIGHT, deg_to_rad(pitch_deg)) * _skeleton.get_bone_global_rest(hoof).basis)


func _walk_z(t: float) -> float:
	if t <= WALK_KEYS[0][0]:
		return WALK_KEYS[0][1]
	for j: int in WALK_KEYS.size() - 1:
		if t <= WALK_KEYS[j + 1][0]:
			return lerpf(WALK_KEYS[j][1], WALK_KEYS[j + 1][1],
					(t - WALK_KEYS[j][0]) / (WALK_KEYS[j + 1][0] - WALK_KEYS[j][0]))
	return 0.0


## Every swing of every leg, with where it leaves from and lands, in shot space.
func _plan_steps() -> void:
	var walk_end: float = WALK_KEYS[WALK_KEYS.size() - 1][0]
	for i: int in LEG_IDS.size():
		var rest: Vector3 = _leg_rest[i]["ankle"]
		var steps: Array = []
		var at: Vector3 = rest + Vector3(0.0, 0.0, _walk_z(0.0))
		var land: float = WALK_FROM_S + LEG_PHASE[i] * CYCLE_S + SWING_S
		while land < walk_end:
			var to: Vector3 = rest + Vector3(0.0, 0.0, _walk_z(land + (CYCLE_S - SWING_S) * 0.5))
			if not to.is_equal_approx(at):
				steps.append([land - SWING_S, land, at, to])
				_footfalls.append([land, to, 0.35])
				at = to
			land += CYCLE_S
		if i < 2: # both front feet rear up and slam down wide
			var side: float = signf(rest.x)
			var planted: Vector3 = rest + Vector3(side * PLANT_OUT_M, 0.0, -PLANT_FORWARD_M)
			var lift: float = maxf(2.66, steps.back()[1] if not steps.is_empty() else 0.0)
			steps.append([lift, SLAM_S, at, planted])
			_footfalls.append([SLAM_S, planted, 1.0])
		elif not at.is_equal_approx(rest): # the rear feet take their last step
			var lift: float = maxf(2.5 + 0.14 * (i - 2), steps.back()[1] if not steps.is_empty() else 0.0)
			steps.append([lift, lift + SWING_S, at, rest])
			_footfalls.append([lift + SWING_S, rest, 0.3])
		_steps.append(steps)


func _foot_at(i: int, t: float) -> Vector3:
	var steps: Array = _steps[i]
	var at: Vector3 = _leg_rest[i]["ankle"] + Vector3(0.0, 0.0, _walk_z(0.0))
	for step: Array in steps:
		if t >= step[1]:
			at = step[3]
		elif t > step[0]:
			var u: float = (t - step[0]) / (step[1] - step[0])
			var high: float = 0.55 if step[1] == SLAM_S else 0.24
			# The slam hangs, then drops; a walking step is even.
			var along: float = smoothstep(0.0, 1.0, u)
			var arc: float = sin(PI * pow(u, 1.5 if step[1] == SLAM_S else 1.0))
			return (step[2] as Vector3).lerp(step[3], along) + Vector3.UP * high * maxf(arc, 0.0)
		else:
			break
	return at


func _hoof_pitch(i: int, t: float) -> float:
	for step: Array in _steps[i]:
		if t > step[0] and t < step[1]:
			var u: float = (t - step[0]) / (step[1] - step[0])
			return -32.0 * sin(PI * u) * (1.0 - u)
	return 0.0


# ------------------------------------------------------------------ gun and camera

func _barrel_xform() -> Transform3D:
	var holder := _barrel.get_parent() as Node3D
	var pose: Transform3D = _skeleton.get_bone_global_pose(_bones["barrel"])
	return _brute.transform * pose * holder.transform * _barrel.transform


## Spins and heats the barrels, and turns the gun onto the lens.
func _pose_gun(t: float) -> void:
	var u: float = clampf((t - SPIN_FROM_S) / (SPIN_FULL_S - SPIN_FROM_S), 0.0, 1.0)
	_brute.set_spinup(u)
	var spun: float = SPIN_SPEED * (SPIN_FULL_S - SPIN_FROM_S) * u * u * u / 3.0 \
			+ SPIN_SPEED * maxf(t - SPIN_FULL_S, 0.0)
	var turn := Basis(BruteVisual.BARREL_AXIS.normalized(), wrapf(spun, -PI, PI))
	_barrel.transform = Transform3D(turn, BruteVisual.BARREL_AXIS_POINT - turn * BruteVisual.BARREL_AXIS_POINT)

	var aim: float = smoothstep(3.7, 4.3, t)
	var out: Vector3 = -BruteVisual.BARREL_AXIS.normalized()
	if aim > 0.0:
		for _pass: int in 3: # the muzzle moves as the gun turns
			var xform: Transform3D = _barrel_xform()
			var muzzle: Vector3 = xform * (BruteVisual.BARREL_AXIS_POINT + out * 0.45)
			var now: Vector3 = (xform.basis * out).normalized()
			var wanted: Vector3 = (_camera.position - muzzle).normalized()
			var gun: int = _bones["gatling"]
			var swing := Quaternion.IDENTITY.slerp(Quaternion(now, wanted), aim)
			_point_basis(gun, Basis(swing) * _skeleton.get_bone_global_pose(gun).basis)

	var front: Transform3D = _barrel_xform()
	_glow.position = front * (BruteVisual.BARREL_AXIS_POINT + out * 0.62)
	_glow.visible = u > 0.05
	_glow.scale = Vector3.ONE * lerpf(0.2, 1.0, u * u) * (1.0 + 0.08 * sin(t * 61.0) * (1.0 - smoothstep(4.7, 5.0, t)))
	_glow_mat.albedo_color.a = 0.85 * u * u


func _pose_camera(t: float) -> void:
	var j := 0
	while j < CAM_KEYS.size() - 2 and t > CAM_KEYS[j + 1][0]:
		j += 1
	var u: float = smoothstep(0.0, 1.0, clampf((t - CAM_KEYS[j][0]) / (CAM_KEYS[j + 1][0] - CAM_KEYS[j][0]), 0.0, 1.0))
	var at: Vector3 = (CAM_KEYS[j][1] as Vector3).lerp(CAM_KEYS[j + 1][1], u)
	var look: Vector3 = (CAM_KEYS[j][2] as Vector3).lerp(CAM_KEYS[j + 1][2], u)
	var jolt := Vector3.ZERO
	for hit: Array in SHOCKS + _footfalls:
		var since: float = t - hit[0]
		if since >= 0.0 and since < 0.6:
			var strength: float = hit[2] * 0.5 if hit.size() > 2 else hit[1]
			jolt += Vector3(0.4 * sin(since * 61.0), sin(since * 47.0), 0.0) * (0.09 * strength * exp(-9.0 * since))
	_camera.position = at + jolt
	_camera.basis = Basis.looking_at(look + jolt * 0.4 - _camera.position, Vector3.UP)


# ------------------------------------------------------------------ wall, dust, glow

func _comic(colour: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = COMIC_SHADER
	mat.set_shader_parameter(&"albedo_color", colour)
	mat.set_shader_parameter(&"specular_strength", 0.08)
	return mat


func _box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	add_child(node)
	return node


## Scrap plates, 6.4 m wide and about 3.6 m high. The middle bursts; the sides stay as a frame.
func _build_wall() -> void:
	var mats: Array[ShaderMaterial] = [_comic(Color("#6e2f2a")), _comic(Color("#55565c")),
			_comic(Color("#8a4a26")), _comic(Color("#3b3136"))]
	for column: int in 8:
		var x: float = -2.8 + column * 0.8
		var rows: int = 4 if absf(x) < 2.5 else 3
		for row: int in rows:
			var size := Vector3(_rng.randf_range(0.78, 0.9), _rng.randf_range(0.88, 1.0), 0.09)
			var node: MeshInstance3D = _box(size, mats[(column * 3 + row) % mats.size()])
			var start := Transform3D(Basis(Vector3.BACK, _rng.randf_range(-0.07, 0.07)),
					Vector3(x, 0.45 + row * 0.9, WALL_Z + _rng.randf_range(-0.07, 0.07)))
			# Welded-on battens: each plate reads as a sheet of scrap, not a tile.
			var batten: ShaderMaterial = mats[(column + row * 3 + 1) % mats.size()]
			for edge: float in [-0.32, 0.29]:
				var strip: MeshInstance3D = _box(Vector3(size.x * _rng.randf_range(0.75, 1.0), 0.07, 0.05), batten)
				strip.reparent(node, false)
				strip.position = Vector3(0.0, edge * size.y, -0.07)
				strip.rotation.z = _rng.randf_range(-0.12, 0.12)
			var flies: bool = absf(x) < 1.7 or (absf(x) < 2.5 and row > 1)
			var side: float = signf(x)
			var velocity := Vector3(side * _rng.randf_range(2.2, 3.8), _rng.randf_range(0.5, 3.5),
					-_rng.randf_range(0.8, 3.2))
			_plates.append({"node": node, "start": start, "flies": flies, "velocity": velocity,
					"spin_axis": Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0),
					_rng.randf_range(-1.0, 1.0)).normalized(), "spin": _rng.randf_range(4.0, 9.0),
					"late": _rng.randf_range(0.0, 0.07), "yaw": _rng.randf_range(-PI, PI)})
	# Two bent posts hold the ends up.
	for x: float in [-3.3, 3.3]:
		var post: MeshInstance3D = _box(Vector3(0.22, 3.9, 0.22), mats[1])
		post.position = Vector3(x, 1.9, WALL_Z)
		post.rotation.z = -signf(x) * 0.07


func _pose_wall(t: float) -> void:
	for plate: Dictionary in _plates:
		var node: MeshInstance3D = plate["node"]
		var start: Transform3D = plate["start"]
		var since: float = t - BURST_S - plate["late"]
		if not plate["flies"] or since <= 0.0:
			# It shudders on each thud before it goes.
			var rattle := 0.0
			for hit: Array in SHOCKS:
				var ago: float = t - hit[0]
				if ago >= 0.0 and ago < 0.45:
					rattle += hit[1] * 0.05 * exp(-8.0 * ago) * sin(ago * 55.0 + start.origin.x * 3.0)
			node.transform = Transform3D(start.basis, start.origin + Vector3(0.0, 0.0, rattle))
			continue
		var v: Vector3 = plate["velocity"]
		var height: float = start.origin.y - 0.05
		var fall_s: float = (v.y + sqrt(v.y * v.y + 2.0 * 14.0 * height)) / 14.0
		var air: float = minf(since, fall_s)
		var at: Vector3 = start.origin + v * air + Vector3.DOWN * 7.0 * air * air
		at.x = clampf(at.x, -4.2, 4.2)
		var tumbling := Basis(plate["spin_axis"], plate["spin"] * air) * start.basis
		var flat := Basis(Vector3.UP, plate["yaw"]) * Basis(Vector3.RIGHT, PI * 0.5)
		var settle: float = smoothstep(fall_s * 0.7, fall_s, since)
		node.transform = Transform3D(tumbling.slerp(flat, settle), at)


func _soft_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.width = 64
	texture.height = 64
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(0.5, 0.0)
	return texture


func _soft_quad(mat: StandardMaterial3D, size: float) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var node := MeshInstance3D.new()
	node.mesh = quad
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node


func _soft_material(colour: Color, texture: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = texture
	mat.albedo_color = colour
	return mat


func _build_dust() -> void:
	var soft: GradientTexture2D = _soft_texture()
	# Falling from above on the first thuds.
	for hit: Array in [SHOCKS[0], SHOCKS[1], SHOCKS[3]]:
		for n: int in 9:
			var from := Vector3(_rng.randf_range(-2.8, 2.8), _rng.randf_range(3.2, 4.2), _rng.randf_range(-1.5, WALL_Z))
			_puff(soft, hit[0] + _rng.randf_range(0.0, 0.2), from, Vector3(0.0, -2.6, 0.0), 0.2, 0.45, 1.1, 0.7, 3.5)
	# The burst: a wall of it, thrown out to the sides.
	for n: int in 26:
		var from := Vector3(_rng.randf_range(-1.8, 1.8), _rng.randf_range(0.2, 2.8), WALL_Z + 0.2)
		var push := Vector3(from.x * _rng.randf_range(0.8, 1.8), _rng.randf_range(-0.2, 0.8), -_rng.randf_range(0.3, 2.2))
		_puff(soft, BURST_S + _rng.randf_range(0.0, 0.12), from, push, 0.5, 1.7, 1.6, 0.75)
	# Under every footfall; a ring under the front feet as they slam.
	for fall: Array in _footfalls:
		var big: bool = fall[2] > 0.9
		for n: int in (10 if big else 3):
			var angle: float = TAU * n / (10.0 if big else 3.0) + _rng.randf_range(-0.3, 0.3)
			var out := Vector3(cos(angle), 0.12, sin(angle)) * (1.9 if big else 0.6)
			_puff(soft, fall[0], Vector3(fall[1].x, 0.12, fall[1].z), out,
					0.25 if big else 0.2, 0.9 if big else 0.55, 1.0 if big else 0.6, 0.6 if big else 0.45)
	# Pebbles hop with each shock.
	var stone: ShaderMaterial = _comic(Color("#4a3c38"))
	for n: int in 30:
		var size: float = _rng.randf_range(0.05, 0.13)
		var node: MeshInstance3D = _box(Vector3(size, size * 0.7, size), stone)
		var at := Vector3(_rng.randf_range(-3.0, 3.0), size * 0.35, _rng.randf_range(-3.2, WALL_Z - 0.2))
		node.position = at
		_pebbles.append({"node": node, "at": at, "hop": _rng.randf_range(0.8, 1.8)})


func _puff(soft: Texture2D, born: float, from: Vector3, velocity: Vector3, size_from: float, size_to: float,
		life: float, alpha: float, stretch: float = 1.0) -> void:
	var tone: float = _rng.randf_range(0.0, 1.0)
	var colour := Color("#8b7466").lerp(Color("#5a4a48"), tone)
	var node: MeshInstance3D = _soft_quad(_soft_material(colour, soft), 1.0)
	node.visible = false
	_puffs.append({"node": node, "born": born, "from": from, "velocity": velocity, "size_from": size_from,
			"size_to": size_to, "life": life, "alpha": alpha, "stretch": stretch})


func _pose_dust(t: float) -> void:
	for puff: Dictionary in _puffs:
		var node: MeshInstance3D = puff["node"]
		var u: float = (t - puff["born"]) / puff["life"]
		node.visible = u > 0.0 and u < 1.0
		if not node.visible:
			continue
		var drag: float = (1.0 - exp(-3.0 * u)) / 3.0
		var at: Vector3 = puff["from"] + puff["velocity"] * drag * puff["life"]
		at.y = maxf(at.y, 0.1)
		node.position = at
		var size: float = lerpf(puff["size_from"], puff["size_to"], sqrt(u))
		var stretch: float = puff["stretch"]
		node.scale = Vector3(size / sqrt(stretch), size * sqrt(stretch), size)
		(node.material_override as StandardMaterial3D).albedo_color.a = puff["alpha"] * (1.0 - u) * minf(u * 8.0, 1.0)
	for pebble: Dictionary in _pebbles:
		var height := 0.0
		for hit: Array in SHOCKS:
			var ago: float = t - hit[0]
			if ago >= 0.0:
				height = maxf(height, pebble["hop"] * hit[1] * ago - 7.0 * ago * ago)
		(pebble["node"] as Node3D).position = pebble["at"] + Vector3.UP * height


func _build_glow() -> void:
	_glow_mat = _soft_material(Color(1.0, 0.956, 0.88, 0.0), _soft_texture())
	_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow = _soft_quad(_glow_mat, 0.85)
	_glow.name = "MuzzleGlow"
	_glow.visible = false
