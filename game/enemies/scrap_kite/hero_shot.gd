extends Node3D
## The Scrap Kite's hero moment (#2022): its shadow sweeps the ground, the camera whips up, it drops
## into the sky, unfolds its wings one rib at a time and shrieks. The `hero` animation is baked here
## from the keys below onto the real Kite visual's rig, so it holds its last pose for the info card.
## The root is the floor spot under the Kite; the Kite ends hovering above it, facing -Z.

const TakesScript := preload("res://audio/enemy_sfx_takes.gd")
const AudioBusesScript := preload("res://audio/audio_buses.gd")
const COMIC_SHADER := preload("res://shaders/comic/spatial_comic_surface.gdshader")

const ANIM := &"hero"
const LENGTH_S := 3.0
const FPS := 30
const HOVER_M := 2.15
const SOUNDS := {
	&"creak": &"sfx_enemy_kite_circle_loop", &"whoosh": &"sfx_enemy_kite_throw", &"thump": &"sfx_enemy_kite_crash",
	&"ratchet": &"sfx_enemy_kite_tell_ratchet", &"rattle": &"sfx_enemy_kite_pain", &"clang": &"sfx_enemy_kite_clang",
}

## Keys are [time, value, ease into it]. Ease: "lin", "in", "out", "io".
const ROOT_POS := [
	[0.0, Vector3(1.4, 7.5, 1.2), "lin"], [0.72, Vector3(1.0, 6.2, 1.0), "lin"], [1.10, Vector3(0.0, 1.78, 0.0), "in"],
	[1.28, Vector3(0.0, 2.36, 0.0), "out"], [1.46, Vector3(0.0, 2.10, 0.0), "io"], [2.10, Vector3(0.0, 2.15, 0.0), "io"],
	[2.34, Vector3(0.0, 2.02, 0.12), "io"], [2.48, Vector3(0.0, 2.28, -0.14), "out"], [2.66, Vector3(0.0, 2.14, -0.06), "io"],
	[2.82, Vector3(0.0, HOVER_M, -0.08), "io"],
]
## Degrees about X: positive lifts the nose.
const ROOT_PITCH := [
	[0.0, -40.0, "lin"], [0.8, -45.0, "lin"], [1.10, 24.0, "io"], [1.30, -8.0, "io"], [1.50, 4.0, "io"],
	[2.10, 2.0, "io"], [2.34, -12.0, "io"], [2.48, -6.0, "out"], [2.66, 2.0, "io"], [2.82, 0.0, "io"],
]
## Wing keys: [time, raise deg (up), sweep deg (back), ease]. Folded tight, then each rib snaps open.
const FOLD_SH := Vector2(-28.0, 72.0)
const FOLD_EL := Vector2(12.0, -135.0)
const NECK_PITCH := [
	[0.0, -20.0, "lin"], [1.10, -30.0, "lin"], [1.40, -25.0, "io"], [1.90, -26.0, "io"], [2.12, -4.0, "io"],
	[2.34, -2.0, "io"], [2.47, -50.0, "out"], [2.62, -36.0, "io"], [2.82, -40.0, "io"],
]
const HEAD_PITCH := [
	[0.0, 0.0, "lin"], [2.12, -6.0, "io"], [2.34, 10.0, "io"], [2.49, -12.0, "out"], [2.66, -2.0, "io"],
	[2.84, -6.0, "io"],
]
const HEAD_YAW := [
	[0.0, 0.0, "lin"], [1.55, 0.0, "lin"], [1.72, 18.0, "io"], [1.95, -14.0, "io"], [2.15, 0.0, "io"],
	[2.50, 0.0, "lin"], [2.55, 11.0, "io"], [2.61, -10.0, "io"], [2.67, 7.0, "io"], [2.73, -5.0, "io"],
	[2.79, 2.0, "io"], [2.86, 0.0, "io"],
]
const TAIL_PITCH := [
	[0.0, 35.0, "lin"], [0.9, 45.0, "lin"], [1.12, -35.0, "io"], [1.32, 22.0, "io"], [1.52, -8.0, "io"],
	[1.75, 0.0, "io"], [2.34, 16.0, "io"], [2.50, -26.0, "out"], [2.70, -6.0, "io"], [2.86, -12.0, "io"],
]
const CORE_SWING := [
	[0.0, -30.0, "lin"], [1.10, -35.0, "lin"], [1.30, 34.0, "io"], [1.55, -20.0, "io"], [1.80, 11.0, "io"],
	[2.05, -5.0, "io"], [2.34, 0.0, "io"], [2.50, -24.0, "out"], [2.72, 14.0, "io"], [2.92, -4.0, "io"],
]
## Camera: [time, position, look-at, ease]. Low and wide; one whip up, then a slow push in.
const CAM := [
	[0.0, Vector3(0.95, 1.55, -3.6), Vector3(0.5, 0.0, 0.0), "lin"],
	[0.66, Vector3(0.95, 1.50, -3.55), Vector3(-0.35, 0.0, 0.1), "io"],
	[0.96, Vector3(0.80, 0.90, -2.90), Vector3(0.0, 2.75, 0.0), "io"],
	[1.14, Vector3(0.75, 0.95, -2.75), Vector3(0.0, 1.95, 0.0), "io"],
	[1.45, Vector3(0.65, 1.15, -2.40), Vector3(0.0, 2.18, 0.0), "io"],
	[2.36, Vector3(0.45, 1.40, -1.95), Vector3(0.0, 2.20, 0.0), "io"],
	[2.52, Vector3(0.38, 1.38, -1.66), Vector3(0.0, 2.24, 0.0), "out"],
	[3.0, Vector3(0.36, 1.38, -1.62), Vector3(0.0, 2.23, 0.0), "out"],
]
## Camera impacts: [time, strength in metres of view offset].
const SHAKES := [[1.11, 0.07], [2.47, 0.06]]
## Shadow on the floor: [time, position, scale].
const SHADOW_POS := [
	[0.0, Vector3(4.6, 0.02, 1.8), "lin"], [0.74, Vector3(-4.6, 0.02, -0.6), "lin"], [0.76, Vector3(0.0, 0.02, 0.2), "lin"],
]
const SHADOW_SCALE := [
	[0.0, 1.5, "lin"], [0.74, 1.5, "lin"], [0.76, 0.25, "lin"], [1.12, 1.0, "in"], [3.0, 0.95, "io"],
]

@onready var _kite: Node3D = $Kite
@onready var _camera: Camera3D = $Shot
@onready var _player: AnimationPlayer = $AnimationPlayer

var _shadow: MeshInstance3D
var _dust: CPUParticles3D
var _voices: Dictionary = {} # cue -> AudioStreamPlayer3D
var _takes := TakesScript.new()
var _debris: Array[Node3D] = []


func _ready() -> void:
	_quiet_kite()
	_build_shadow()
	_build_props()
	_build_dust()
	_build_voices()
	_build_animation()
	_player.play(ANIM)
	_player.advance(0.0)


## The visual is the game's own: its animation tree is off (this shot drives the bones) and its
## hitboxes are inert, so nothing in the arena can shoot or aim at the actor.
func _quiet_kite() -> void:
	var tree: AnimationTree = _kite.call(&"get_animation_tree")
	if tree != null:
		tree.active = false
	var clips := _kite.find_child("AnimationPlayer", true, false) as AnimationPlayer
	if clips != null:
		clips.stop()
	for area: Node in _kite.find_children("*", "Area3D", true, false):
		(area as Area3D).collision_layer = 0
		(area as Area3D).monitorable = false
		for group: StringName in area.get_groups():
			area.remove_from_group(group)


# --- animation ---

func _build_animation() -> void:
	var anim := Animation.new()
	anim.length = LENGTH_S
	var skeleton := _kite.find_child("Skeleton3D", true, false) as Skeleton3D
	_value_track(anim, "Kite:position", func(t: float) -> Variant: return _sample(ROOT_POS, t))
	_value_track(anim, "Kite:rotation", func(t: float) -> Variant:
		return Vector3(deg_to_rad(_sample(ROOT_PITCH, t) as float), 0.0, 0.0))
	_visibility_track(anim, "Kite:visible", [[0.0, false], [0.72, true]])
	if skeleton != null:
		_wing_tracks(anim, skeleton)
		_bone_track(anim, skeleton, "neck", func(t: float) -> Quaternion: return _pitch(NECK_PITCH, t))
		_bone_track(anim, skeleton, "head", func(t: float) -> Quaternion:
			return Quaternion(Vector3.UP, deg_to_rad(_sample(HEAD_YAW, t) as float)) * _pitch(HEAD_PITCH, t))
		_bone_track(anim, skeleton, "tail_01", func(t: float) -> Quaternion: return _pitch(TAIL_PITCH, t))
		_bone_track(anim, skeleton, "lift_core", func(t: float) -> Quaternion: return _pitch(CORE_SWING, t))

	_value_track(anim, "Shot:position", func(t: float) -> Variant: return _sample_cam(t, 1))
	_value_track(anim, "Shot:quaternion", func(t: float) -> Variant:
		var from: Vector3 = _sample_cam(t, 1)
		var to: Vector3 = _sample_cam(t, 2)
		return Basis.looking_at(to - from, Vector3.UP).get_rotation_quaternion())
	_value_track(anim, "Shot:h_offset", func(t: float) -> Variant: return _shake(t, 71.0))
	_value_track(anim, "Shot:v_offset", func(t: float) -> Variant: return _shake(t, 93.0))
	_value_track(anim, "Shadow:position", func(t: float) -> Variant: return _sample(SHADOW_POS, t))
	_value_track(anim, "Shadow:scale", func(t: float) -> Variant: return Vector3.ONE * (_sample(SHADOW_SCALE, t) as float))
	_debris_tracks(anim)

	var calls := anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(calls, NodePath("."))
	_call_key(anim, calls, 0.02, &"play_sound", [&"creak", 1.25, -5.0])
	_call_key(anim, calls, 0.74, &"play_sound", [&"whoosh", 0.8, 0.0])
	_call_key(anim, calls, 1.08, &"stop_sound", [&"creak"])
	_call_key(anim, calls, 1.11, &"play_sound", [&"thump", 1.35, -5.0])
	_call_key(anim, calls, 1.12, &"kick_dust", [])
	_call_key(anim, calls, 1.34, &"play_sound", [&"ratchet", 1.15, 0.0])
	_call_key(anim, calls, 1.52, &"play_sound", [&"rattle", 0.85, -8.0])
	_call_key(anim, calls, 1.90, &"play_sound", [&"rattle", 0.75, -6.0])
	_call_key(anim, calls, 2.44, &"play_sound", [&"rattle", 1.45, 2.0])
	_call_key(anim, calls, 2.46, &"play_sound", [&"clang", 1.7, -4.0])
	_call_key(anim, calls, 2.50, &"play_sound", [&"creak", 2.2, 0.0])
	_call_key(anim, calls, 2.96, &"stop_sound", [&"creak"])

	var library := AnimationLibrary.new()
	library.add_animation(ANIM, anim)
	_player.add_animation_library(&"", library)


## Each rib snaps open on its own beat: right shoulder, left shoulder, right elbow, left elbow.
func _wing_tracks(anim: Animation, skeleton: Skeleton3D) -> void:
	for side: String in ["R", "L"]:
		var sign: float = 1.0 if side == "R" else -1.0
		var lag: float = 0.0 if side == "R" else 0.17
		var shoulder: Array = _wing_keys(FOLD_SH, 1.36 + lag, [
			Vector2(26.0, -8.0), Vector2(2.0, 0.0), Vector2(24.0, -12.0), Vector2(-14.0, -6.0), Vector2(6.0, -4.0),
			Vector2(0.0, -4.0)])
		var elbow: Array = _wing_keys(FOLD_EL, 1.70 + lag, [
			Vector2(-10.0, -12.0), Vector2(6.0, 0.0), Vector2(-20.0, -6.0), Vector2(64.0, 2.0), Vector2(46.0, 0.0),
			Vector2(54.0, -2.0)])
		for pair: Array in [["wing_%s_shoulder" % side, shoulder], ["wing_%s_elbow" % side, elbow]]:
			var keys: Array = pair[1]
			_bone_track(anim, skeleton, pair[0], func(t: float) -> Quaternion:
				var v: Vector2 = _sample(keys, t)
				return Quaternion(Vector3.UP, deg_to_rad(-v.y * sign)) * Quaternion(Vector3.BACK, deg_to_rad(v.x * sign)))


## `poses`: snap overshoot, snap rest, anticipation, shriek overshoot, settle, hold.
func _wing_keys(fold: Vector2, open_at: float, poses: Array) -> Array:
	return [
		[0.0, fold, "lin"], [open_at - 0.12, fold, "lin"], [open_at - 0.07, fold + Vector2(-6.0, 8.0), "io"],
		[open_at, poses[0], "in"], [open_at + 0.11, poses[1], "io"], [2.10, poses[1], "lin"],
		[2.34, poses[2], "io"], [2.48, poses[3], "out"], [2.66, poses[4], "io"], [2.84, poses[5], "io"],
	]


func _pitch(keys: Array, t: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, deg_to_rad(_sample(keys, t) as float))


## `delta` is a turn in the Kite's own axes, applied on top of the bone's rest pose.
func _bone_track(anim: Animation, skeleton: Skeleton3D, bone: String, delta: Callable) -> void:
	var index: int = skeleton.find_bone(bone)
	if index < 0:
		index = skeleton.find_bone(bone + "_2") # the glb suffixes bones that share a mesh's name
	if index < 0:
		push_error("ScrapKite hero shot: no bone %s" % bone)
		return
	var rest_local: Quaternion = skeleton.get_bone_rest(index).basis.get_rotation_quaternion()
	var rest_global: Quaternion = skeleton.get_bone_global_rest(index).basis.get_rotation_quaternion()
	var track := anim.add_track(Animation.TYPE_ROTATION_3D)
	anim.track_set_path(track, NodePath("%s:%s" % [get_path_to(skeleton), skeleton.get_bone_name(index)]))
	for i: int in int(LENGTH_S * FPS) + 1:
		var t: float = float(i) / FPS
		var turn: Quaternion = delta.call(t)
		anim.rotation_track_insert_key(track, t, rest_local * rest_global.inverse() * turn * rest_global)


func _value_track(anim: Animation, path: String, value: Callable) -> void:
	var track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track, NodePath(path))
	for i: int in int(LENGTH_S * FPS) + 1:
		var t: float = float(i) / FPS
		anim.track_insert_key(track, t, value.call(t))


func _visibility_track(anim: Animation, path: String, keys: Array) -> void:
	var track := anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track, NodePath(path))
	anim.value_track_set_update_mode(track, Animation.UPDATE_DISCRETE)
	for key: Array in keys:
		anim.track_insert_key(track, key[0], key[1])


func _call_key(anim: Animation, track: int, at: float, method: StringName, args: Array) -> void:
	anim.track_insert_key(track, at, {"method": method, "args": args})


func _sample(keys: Array, t: float) -> Variant:
	return _lerp_keys(keys, t, 1, keys[0].size() - 1)


func _sample_cam(t: float, column: int) -> Vector3:
	return _lerp_keys(CAM, t, column, 3)


func _lerp_keys(keys: Array, t: float, column: int, ease_column: int) -> Variant:
	if t <= float(keys[0][0]):
		return keys[0][column]
	for i: int in range(1, keys.size()):
		var to: Array = keys[i]
		if t > float(to[0]):
			continue
		var from: Array = keys[i - 1]
		var k: float = (t - float(from[0])) / (float(to[0]) - float(from[0]))
		match String(to[ease_column]):
			"in":
				k = k * k
			"out":
				k = 1.0 - (1.0 - k) * (1.0 - k)
			"io":
				k = smoothstep(0.0, 1.0, k)
		return lerp(from[column], to[column], k)
	return keys[-1][column]


func _shake(t: float, freq: float) -> float:
	var total: float = 0.0
	for shake: Array in SHAKES:
		var since: float = t - float(shake[0])
		if since >= 0.0 and since < 0.35:
			total += float(shake[1]) * (1.0 - since / 0.35) * sin(since * freq)
	return total


# --- what the method tracks call ---

func play_sound(cue: StringName, pitch: float, volume_db: float) -> void:
	var voice: AudioStreamPlayer3D = _voices.get(cue)
	if voice == null:
		return
	voice.stream = _takes.pick(cue, TakesScript.load_takes(SOUNDS[cue], cue == &"creak"))
	voice.pitch_scale = pitch
	voice.volume_db = volume_db
	voice.max_db = volume_db
	voice.play()


func stop_sound(cue: StringName) -> void:
	var voice: AudioStreamPlayer3D = _voices.get(cue)
	if voice != null:
		voice.stop()


func kick_dust() -> void:
	_dust.restart()
	_dust.emitting = true


func _build_voices() -> void:
	var bus: StringName = AudioBusesScript.resolve_bus_name(AudioBusesScript.BUS_SFX)
	for cue: StringName in SOUNDS:
		var voice := AudioStreamPlayer3D.new()
		voice.name = "Sfx_%s" % cue
		voice.bus = bus
		voice.unit_size = 12.0
		voice.position = Vector3(0.0, HOVER_M, 0.0)
		add_child(voice)
		_voices[cue] = voice


# --- the shot's own small things ---

## A flat jagged bird shape: what sweeps the ground before the Kite is seen.
func _build_shadow() -> void:
	var half: Array[Vector2] = [ # x, z of the right half, nose (-Z) to tail
		Vector2(0.0, -0.55), Vector2(0.09, -0.38), Vector2(0.13, -0.2), Vector2(0.55, -0.34), Vector2(1.0, -0.16),
		Vector2(1.45, 0.2), Vector2(1.08, 0.13), Vector2(1.14, 0.43), Vector2(0.82, 0.22), Vector2(0.78, 0.52),
		Vector2(0.54, 0.24), Vector2(0.4, 0.45), Vector2(0.17, 0.18), Vector2(0.3, 0.68), Vector2(0.08, 0.55),
		Vector2(0.0, 0.7),
	]
	var outline := PackedVector2Array(half)
	for i: int in range(half.size() - 2, 0, -1):
		outline.append(Vector2(-half[i].x, half[i].y))
	var verts := PackedVector3Array()
	var indices: PackedInt32Array = Geometry2D.triangulate_polygon(outline)
	for point: Vector2 in outline:
		verts.append(Vector3(point.x, 0.0, point.y))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.08, 0.05, 0.06, 0.62)
	mesh.surface_set_material(0, mat)
	_shadow = MeshInstance3D.new()
	_shadow.name = "Shadow"
	_shadow.mesh = mesh
	_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_shadow)


## Loose scrap plates under the Kite (they jump in its downdraft) and a bent post with a rag.
func _build_props() -> void:
	var rust := _paint(Color("#8a4a2c"))
	var steel := _paint(Color("#6d6a66"))
	var rag := _paint(Color("#7c2530"))
	var plates: Array = [ # position, size, yaw
		[Vector3(-0.85, 0.03, -0.5), Vector3(0.42, 0.04, 0.3), 25.0], [Vector3(0.7, 0.03, 0.3), Vector3(0.3, 0.035, 0.46), -40.0],
		[Vector3(-0.3, 0.03, 0.85), Vector3(0.26, 0.05, 0.2), 70.0], [Vector3(1.25, 0.03, -0.45), Vector3(0.2, 0.03, 0.2), 12.0],
	]
	for i: int in plates.size():
		var plate := _box("Scrap%d" % i, plates[i][1], rust if i % 2 == 0 else steel)
		plate.position = plates[i][0]
		plate.rotation.y = deg_to_rad(plates[i][2])
		add_child(plate)
		_debris.append(plate)
	var post := _box("Post", Vector3(0.09, 1.9, 0.09), steel)
	post.position = Vector3(-1.9, 0.92, 0.9)
	post.rotation.z = deg_to_rad(9.0)
	add_child(post)
	var flag := _box("Rag", Vector3(0.55, 0.3, 0.02), rag)
	flag.position = Vector3(0.3, 0.75, 0.0)
	post.add_child(flag)


func _debris_tracks(anim: Animation) -> void:
	for i: int in _debris.size():
		var plate: Node3D = _debris[i]
		var home: Vector3 = plate.position
		var push := Vector3(home.x, 0.0, home.z).normalized() * (0.25 + 0.07 * i)
		var height: float = 0.28 + 0.09 * i
		var turn: float = (1.0 if i % 2 == 0 else -1.0) * PI
		var yaw: float = plate.rotation.y
		var flight: Callable = func(t: float) -> float: return clampf((t - 1.13 - 0.02 * i) / 0.5, 0.0, 1.0)
		_value_track(anim, "%s:position" % plate.name, func(t: float) -> Variant:
			var k: float = flight.call(t)
			return home + push * k + Vector3.UP * (height * 4.0 * k * (1.0 - k)))
		_value_track(anim, "%s:rotation" % plate.name, func(t: float) -> Variant:
			var k: float = flight.call(t)
			return Vector3(sin(k * PI) * turn * 0.4, yaw + turn * k, 0.0))


func _build_dust() -> void:
	var puff := SphereMesh.new()
	puff.radius = 0.06
	puff.height = 0.1
	puff.radial_segments = 8
	puff.rings = 4
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.86, 0.72, 0.52, 0.7)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff.material = mat
	_dust = CPUParticles3D.new()
	_dust.name = "Dust"
	_dust.mesh = puff
	_dust.emitting = false
	_dust.one_shot = true
	_dust.amount = 48
	_dust.lifetime = 0.75
	_dust.explosiveness = 0.95
	_dust.position = Vector3(0.0, 0.08, 0.0)
	_dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_dust.emission_ring_axis = Vector3.UP
	_dust.emission_ring_radius = 0.75
	_dust.emission_ring_inner_radius = 0.35
	_dust.emission_ring_height = 0.05
	_dust.direction = Vector3.UP
	_dust.spread = 75.0
	_dust.initial_velocity_min = 0.5
	_dust.initial_velocity_max = 1.3
	_dust.radial_accel_min = 2.0
	_dust.radial_accel_max = 4.0
	_dust.gravity = Vector3(0.0, -1.2, 0.0)
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 0.6))
	shrink.add_point(Vector2(0.3, 1.2))
	shrink.add_point(Vector2(1.0, 0.0))
	_dust.scale_amount_curve = shrink
	add_child(_dust)


func _paint(color: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = COMIC_SHADER
	mat.set_shader_parameter(&"albedo_color", color)
	return mat


func _box(node_name: String, size: Vector3, mat: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = box
	node.material_override = mat
	return node
