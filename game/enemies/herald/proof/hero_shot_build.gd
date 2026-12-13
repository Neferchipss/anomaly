extends Node
## Dev tool for #2024: bakes `hero_shot_anim.tres`, the `hero` animation of `hero_shot.tscn`.
## The poses are keyed here (hips height, spine and arm angles, cloth, where the stilt feet are),
## eased frame by frame; the legs are solved with two-bone IK on the Herald's own rig, so a planted
## stilt stays planted. Prints the lowest skinned point at each key. Run after changing a number:
##   godot --headless --path game res://enemies/herald/proof/hero_shot_build.tscn

const VISUAL := preload("res://enemies/herald/herald_visual.gd")
const OUT_PATH := "res://enemies/herald/hero_shot_anim.tres"
const SKEL_PATH := "Herald/Model/herald_rig/Skeleton3D"
const FPS := 30.0
const LENGTH := 5.0

## Degrees about model axes on top of the rest pose (X: + leans back / swings a hanging piece
## forward; Z: left side out is -). `_L` values are mirrored to the right unless `_R` is given.
## `hips` is (side, height, depth) off the rest; `foot` an ankle position.
const BASE := {
	"hips": Vector3.ZERO, "hips_turn": Vector3.ZERO,
	"spine_01": Vector3.ZERO, "spine_02": Vector3.ZERO, "spine_03": Vector3.ZERO,
	"neck": Vector3.ZERO, "head": Vector3.ZERO, "crown": Vector3.ZERO,
	"upperarm_L": Vector3.ZERO, "forearm_L": Vector3.ZERO,
	"cape_L": Vector3.ZERO, "tarp_L": Vector3.ZERO, "tarp_front": Vector3.ZERO, "tarp_back": Vector3.ZERO,
	"foot_L": Vector3(-0.42, 0.12, -0.2), "foot_R": Vector3(0.42, 0.12, -0.2),
}

## Folded on its stilts: a heap with the cloth pooled round it.
const HEAP := {
	"hips": Vector3(0.0, -0.98, 0.24),
	"spine_01": Vector3(-32, 0, 0), "spine_02": Vector3(-32, 0, 0), "spine_03": Vector3(-24, 0, 0),
	"neck": Vector3(-14, 0, 0), "head": Vector3(-22, 0, 0), "crown": Vector3(-8, 0, 0),
	"upperarm_L": Vector3(58, 0, -58), "forearm_L": Vector3(40, 0, -20),
	"cape_L": Vector3(20, 0, -34), "tarp_L": Vector3(0, 0, -68),
	"tarp_front": Vector3(68, 0, 0), "tarp_back": Vector3(-62, 0, 0),
	"foot_L": Vector3(-0.62, 0.12, 0.02), "foot_R": Vector3(0.62, 0.12, 0.02),
}
const HEAVE := {
	"hips": Vector3(0.12, -0.45, 0.12),
	"spine_01": Vector3(-22, 0, 0), "spine_02": Vector3(-24, 0, 0), "spine_03": Vector3(-16, 0, 0),
	"neck": Vector3(-10, 0, 0), "head": Vector3(-24, 0, 0), "crown": Vector3(-8, 0, 0),
	"upperarm_L": Vector3(30, 0, -40), "forearm_L": Vector3(16, 0, -8),
	"cape_L": Vector3(8, 0, -20), "tarp_L": Vector3(0, 0, -40),
	"tarp_front": Vector3(40, 0, 0), "tarp_back": Vector3(-36, 0, 0),
}
## Up on locked stilts, still bowed: taller than it ever walks.
const TOWER := {
	"hips": Vector3(0.0, 0.17, 0.02),
	"spine_01": Vector3(-8, 0, 0), "spine_02": Vector3(-12, 0, 0), "spine_03": Vector3(-12, 0, 0),
	"neck": Vector3(-10, 0, 0), "head": Vector3(-20, 0, 0),
	"upperarm_L": Vector3(-6, 0, -12), "forearm_L": Vector3(-8, 0, 0),
	"cape_L": Vector3(-14, 0, -16), "tarp_L": Vector3(0, 0, -30),
	"tarp_front": Vector3(30, 0, 0), "tarp_back": Vector3(-30, 0, 0),
}
const STAND := {
	"hips": Vector3(0.0, 0.06, 0.0),
	"spine_01": Vector3(-4, 0, 0), "spine_02": Vector3(-6, 0, 0), "spine_03": Vector3(-6, 0, 0),
	"neck": Vector3(-6, 0, 0), "head": Vector3(-14, 0, 0),
	"upperarm_L": Vector3(4, 0, -18), "forearm_L": Vector3(-6, 0, 0),
}
## Head comes up as the crown opens.
const OPEN := {
	"hips": Vector3(0.0, 0.1, 0.0),
	"spine_01": Vector3(1, 0, 0), "spine_02": Vector3(2, 0, 0), "spine_03": Vector3(2, 0, 0),
	"neck": Vector3(4, 0, 0), "head": Vector3(8, 0, 0), "crown": Vector3(4, 0, 0),
	"upperarm_L": Vector3(14, 0, -34), "forearm_L": Vector3(-14, 0, 0),
}
## The breath in: reared back, fists drawn to the chest.
const INHALE := {
	"hips": Vector3(0.0, -0.08, 0.12),
	"spine_01": Vector3(10, 0, 0), "spine_02": Vector3(15, 0, 0), "spine_03": Vector3(14, 0, 0),
	"neck": Vector3(10, 0, 0), "head": Vector3(14, 0, 0), "crown": Vector3(14, 0, 0),
	"upperarm_L": Vector3(48, 0, -26), "forearm_L": Vector3(46, 0, 24),
	"cape_L": Vector3(10, 0, -6), "tarp_front": Vector3(10, 0, 0),
}
## The sermon hits: horns driven at the camera, arms flung wide, cloth blown back.
const BLAST := {
	"hips": Vector3(0.0, -0.2, -0.2),
	"spine_01": Vector3(-12, 0, 0), "spine_02": Vector3(-13, 0, 0), "spine_03": Vector3(-8, 0, 0),
	"neck": Vector3(8, 0, 0), "head": Vector3(8, 0, 0), "crown": Vector3(-6, 0, 0),
	"upperarm_L": Vector3(34, 0, -92), "forearm_L": Vector3(-10, 0, -20),
	"cape_L": Vector3(-44, 0, -36), "tarp_L": Vector3(-14, 0, -40),
	"tarp_front": Vector3(-6, 0, 0), "tarp_back": Vector3(-52, 0, 0),
	"foot_L": Vector3(-0.56, 0.12, -0.34), "foot_R": Vector3(0.56, 0.12, -0.1),
}
## The held pose: a preacher over the whole yard.
const HELD := {
	"hips": Vector3(0.0, -0.05, -0.1),
	"spine_01": Vector3(-5, 0, 0), "spine_02": Vector3(-6, 0, 0), "spine_03": Vector3(-3, 0, 0),
	"neck": Vector3(4, 0, 0), "head": Vector3(2, 0, 0),
	"upperarm_L": Vector3(24, 0, -84), "forearm_L": Vector3(-6, 0, -34),
	"cape_L": Vector3(-24, 0, -30), "tarp_L": Vector3(0, 0, -24),
	"tarp_front": Vector3(6, 0, 0), "tarp_back": Vector3(-26, 0, 0),
	"foot_L": Vector3(-0.56, 0.12, -0.34), "foot_R": Vector3(0.56, 0.12, -0.1),
}

## [time, pose, ease into it, overrides]
var _keys: Array = [
	[0.00, HEAP, "io", {}],
	[0.35, HEAP, "io", {}],
	# dips before it heaves (anticipation)
	[0.55, HEAP, "io", {"hips": Vector3(-0.06, -1.03, 0.26), "head": Vector3(-30, 0, 0)}],
	[0.88, HEAVE, "out", {"foot_L": Vector3(-0.54, 0.62, -0.2), "foot_R": Vector3(0.62, 0.12, 0.02)}],
	[1.05, HEAVE, "in", {"hips": Vector3(-0.08, -0.5, 0.12), "foot_R": Vector3(0.62, 0.12, 0.02)}],
	[1.34, HEAVE, "out", {"hips": Vector3(-0.14, -0.3, 0.08), "foot_R": Vector3(0.54, 0.62, -0.2)}],
	[1.52, HEAVE, "in", {"hips": Vector3(0.0, -0.36, 0.08)}],
	[2.15, TOWER, "io", {}],
	[2.35, TOWER, "io", {"hips": Vector3(0.0, 0.11, 0.0), "tarp_front": Vector3(-14, 0, 0),
			"tarp_back": Vector3(14, 0, 0), "tarp_L": Vector3(0, 0, 4), "cape_L": Vector3(10, 0, 4)}],
	[2.55, STAND, "io", {"tarp_front": Vector3(12, 0, 0), "tarp_back": Vector3(-12, 0, 0),
			"tarp_L": Vector3(0, 0, -16), "cape_L": Vector3(-6, 0, -10)}],
	[2.75, STAND, "io", {"tarp_front": Vector3(-5, 0, 0), "tarp_back": Vector3(5, 0, 0),
			"cape_L": Vector3(3, 0, 0)}],
	[2.95, STAND, "io", {}],
	[3.45, OPEN, "io", {}],
	[3.78, INHALE, "io", {}],
	[3.88, INHALE, "io", {"spine_02": Vector3(17, 0, 0)}],
	[4.00, BLAST, "in", {}],
	[4.10, BLAST, "out", {"hips": Vector3(0.0, -0.26, -0.24), "spine_02": Vector3(-17, 0, 0),
			"upperarm_L": Vector3(34, 0, -102), "forearm_L": Vector3(-10, 0, -34)}],
	[4.55, HELD, "back", {}],
	[LENGTH, HELD, "io", {}],
]


func _ready() -> void:
	var visual: Node3D = VISUAL.new()
	visual.name = "Herald"
	add_child(visual)
	var animation := Animation.new()
	animation.length = LENGTH
	animation.step = 1.0 / FPS
	_bake_body(animation, visual)
	_bake_camera(animation)
	_bake_events(animation)
	var library := AnimationLibrary.new()
	library.add_animation(&"hero", animation)
	var error: int = ResourceSaver.save(library, OUT_PATH)
	print("hero_shot_build: saved %s (%d tracks, error %d)" % [OUT_PATH, animation.get_track_count(), error])
	get_tree().quit(0 if error == OK else 1)


static func _with(a: Dictionary, b: Dictionary) -> Dictionary:
	var out: Dictionary = a.duplicate()
	out.merge(b, true)
	return out


static func _full(key: Array) -> Dictionary:
	return _with(_with(BASE, key[1]), key[3])


static func _ease(kind: String, t: float) -> float:
	match kind:
		"in":
			return t * t
		"out":
			return 1.0 - (1.0 - t) * (1.0 - t)
		"back": # fast, past the pose, back onto it
			var u: float = t - 1.0
			return 1.0 + u * u * (2.7 * u + 1.7)
	return t * t * (3.0 - 2.0 * t)


func _sample(time: float) -> Dictionary:
	var i: int = 0
	while i < _keys.size() - 2 and time > float(_keys[i + 1][0]):
		i += 1
	var a: Dictionary = _full(_keys[i])
	var b: Dictionary = _full(_keys[i + 1])
	var t: float = clampf(inverse_lerp(_keys[i][0], _keys[i + 1][0], time), 0.0, 1.0)
	var w: float = _ease(_keys[i + 1][2], t)
	var out: Dictionary = {}
	for name_: String in a:
		out[name_] = (a[name_] as Vector3).lerp(b[name_], w)
	return out


func _bake_body(animation: Animation, visual: Node3D) -> void:
	var skeleton := visual.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	for tree: Node in visual.find_children("*", "AnimationTree", true, false):
		(tree as AnimationTree).active = false
	var tracks: Dictionary = {}
	var last: Dictionary = {}
	var checkpoints: Array = []
	for key: Array in _keys:
		checkpoints.append(int(round(float(key[0]) * FPS)))
	var frames: int = int(round(LENGTH * FPS))
	for frame: int in frames + 1:
		var time: float = minf(frame / FPS, LENGTH)
		_solve(skeleton, _sample(time))
		if frame in checkpoints:
			var low: Array = _lowest(visual, skeleton)
			print("  t %.2f lowest %.2f m (%s)" % [time, low[0], low[1]])
		for bone: int in skeleton.get_bone_count():
			var bone_name: String = skeleton.get_bone_name(bone)
			if bone_name.begins_with("foot_ik") or bone_name.begins_with("knee") or bone_name == "root":
				continue
			var values: Dictionary = {Animation.TYPE_ROTATION_3D: skeleton.get_bone_pose_rotation(bone)}
			if bone_name == "hips":
				values[Animation.TYPE_POSITION_3D] = skeleton.get_bone_pose_position(bone)
			for type: int in values:
				var id: String = "%s/%d" % [bone_name, type]
				if not tracks.has(id):
					var track: int = animation.add_track(type)
					animation.track_set_path(track, "%s:%s" % [SKEL_PATH, bone_name])
					tracks[id] = track
				var value: Variant = values[type]
				if value is Quaternion and last.has(id) and (value as Quaternion).dot(last[id]) < 0.0:
					value = -(value as Quaternion)
				if not last.has(id) or not value.is_equal_approx(last[id]) or frame == frames:
					# Keep the key before a change so a held pose stays held.
					if last.has(id) and animation.track_get_key_time(tracks[id],
							animation.track_get_key_count(tracks[id]) - 1) < time - 1.5 / FPS:
						animation.track_insert_key(tracks[id], time - 1.0 / FPS, last[id])
					animation.track_insert_key(tracks[id], time, value)
					last[id] = value


func _solve(skeleton: Skeleton3D, pose: Dictionary) -> void:
	skeleton.reset_bone_poses()
	var hips: int = skeleton.find_bone("hips")
	var parent: Transform3D = skeleton.get_bone_global_rest(skeleton.get_bone_parent(hips))
	skeleton.set_bone_pose_position(hips,
			parent.affine_inverse() * (skeleton.get_bone_global_rest(hips).origin + (pose["hips"] as Vector3)))
	_turn(skeleton, "hips", pose["hips_turn"])
	for bone_name: String in ["spine_01", "spine_02", "spine_03", "neck", "head", "crown", "tarp_front", "tarp_back"]:
		_turn(skeleton, bone_name, pose[bone_name])
	for left: String in ["upperarm_L", "forearm_L", "cape_L", "tarp_L"]:
		_turn(skeleton, left, pose[left])
		var right: String = left.trim_suffix("_L") + "_R"
		_turn(skeleton, right, pose.get(right, (pose[left] as Vector3) * Vector3(1.0, -1.0, -1.0)))
	for side: String in ["L", "R"]:
		# the stilt knees bend backward
		_limb(skeleton, "thigh_" + side, "shin_" + side, "foot_" + side, pose["foot_" + side],
				Vector3(-0.3 if side == "L" else 0.3, 0.0, 1.0), Vector3(0.0, 0.0, 1.0))
		var foot: int = skeleton.find_bone("foot_" + side)
		_set_global(skeleton, foot, skeleton.get_bone_global_rest(foot).basis.orthonormalized())


## `deg` about model axes, expressed in the bone's local pose (as `herald_anims.gd` does).
func _turn(skeleton: Skeleton3D, bone_name: String, deg: Vector3) -> void:
	var i: int = skeleton.find_bone(bone_name)
	var parent: int = skeleton.get_bone_parent(i)
	var parent_basis: Basis = skeleton.get_bone_global_rest(parent).basis.orthonormalized()
	var turn: Basis = Basis(Vector3.BACK, deg_to_rad(deg.z)) * Basis(Vector3.RIGHT, deg_to_rad(deg.x)) \
			* Basis(Vector3.UP, deg_to_rad(deg.y))
	var local: Basis = parent_basis.inverse() * turn * parent_basis * skeleton.get_bone_rest(i).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(i, local.get_rotation_quaternion())


static func _frame(along: Vector3, side: Vector3) -> Basis:
	var y: Vector3 = along.normalized()
	var x: Vector3 = side - y * side.dot(y)
	if x.length() < 0.001:
		x = Vector3.RIGHT - y * y.x
	x = x.normalized()
	return Basis(x, y, x.cross(y))


func _set_global(skeleton: Skeleton3D, bone: int, basis: Basis) -> void:
	var parent: Basis = skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.orthonormalized()
	skeleton.set_bone_pose_rotation(bone, (parent.inverse() * basis.orthonormalized()).get_rotation_quaternion())


## Two-bone IK: `end` on `target`, the middle joint bent toward `pole`.
func _limb(skeleton: Skeleton3D, upper_name: String, lower_name: String, end_name: String, target: Vector3,
		pole: Vector3, rest_pole: Vector3) -> void:
	var upper: int = skeleton.find_bone(upper_name)
	var lower: int = skeleton.find_bone(lower_name)
	var ra: Vector3 = skeleton.get_bone_global_rest(upper).origin
	var rb: Vector3 = skeleton.get_bone_global_rest(lower).origin
	var rc: Vector3 = skeleton.get_bone_global_rest(skeleton.find_bone(end_name)).origin
	var l1: float = ra.distance_to(rb)
	var l2: float = rb.distance_to(rc)
	var a: Vector3 = skeleton.get_bone_global_pose(upper).origin
	var dir: Vector3 = a.direction_to(target)
	var d: float = clampf(a.distance_to(target), (l1 + l2) * 0.2, (l1 + l2) * 0.995)
	var cos_a: float = clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var perp: Vector3 = (pole - dir * pole.dot(dir)).normalized()
	var mid: Vector3 = a + dir * l1 * cos_a + perp * l1 * sqrt(1.0 - cos_a * cos_a)
	var tip: Vector3 = a + dir * d
	var rest_upper: Basis = skeleton.get_bone_global_rest(upper).basis.orthonormalized()
	var rest_lower: Basis = skeleton.get_bone_global_rest(lower).basis.orthonormalized()
	_set_global(skeleton, upper, _frame(mid - a, perp) * _frame(rb - ra, rest_pole).inverse() * rest_upper)
	_set_global(skeleton, lower, _frame(tip - mid, perp) * _frame(rc - rb, rest_pole).inverse() * rest_lower)


## [height of the lowest skinned body vertex, the bone that carries it]
func _lowest(visual: Node3D, skeleton: Skeleton3D) -> Array:
	var mesh := visual.find_child("herald", true, false) as MeshInstance3D
	var binds: Array[Transform3D] = []
	var bind_bones: Array[int] = []
	for i: int in mesh.skin.get_bind_count():
		var bone: int = mesh.skin.get_bind_bone(i)
		if not String(mesh.skin.get_bind_name(i)).is_empty():
			bone = skeleton.find_bone(mesh.skin.get_bind_name(i))
		bind_bones.append(bone)
		binds.append(skeleton.get_bone_global_pose(bone) * mesh.skin.get_bind_pose(i))
	var arrays: Array = mesh.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per: int = bones.size() / verts.size()
	var low: float = INF
	var carrier: String = ""
	for v: int in verts.size():
		var at := Vector3.ZERO
		for k: int in per:
			if weights[v * per + k] > 0.0:
				at += binds[bones[v * per + k]] * verts[v] * weights[v * per + k]
		if at.y < low:
			low = at.y
			carrier = skeleton.get_bone_name(bind_bones[bones[v * per]])
	return [low, carrier]


func _value_track(animation: Animation, path: String, keys: Array) -> void:
	var track: int = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, path)
	animation.value_track_set_update_mode(track, Animation.UPDATE_CONTINUOUS)
	for key: Array in keys:
		animation.track_insert_key(track, key[0], key[1])


## Low and wide, one move: from the ground beside the heap, tilting up and drawing back as it rises,
## shaken by each stilt stamp and hard by the blast.
func _bake_camera(animation: Animation) -> void:
	var from := Vector3(1.25, 0.28, -3.0)
	var to := Vector3(0.35, 0.42, -3.85)
	var places: Array = []
	var turns: Array = []
	var shift_x: Array = []
	var shift_y: Array = []
	for frame: int in int(round(LENGTH * FPS)) + 1:
		var time: float = minf(frame / FPS, LENGTH)
		var w: float = _ease("io", clampf((time - 0.3) / 2.6, 0.0, 1.0))
		var at: Vector3 = from.lerp(to, w)
		var look: Vector3 = Vector3(0.0, 0.85, 0.0).lerp(Vector3(0.0, 2.05, 0.0), w)
		places.append([time, at])
		turns.append([time, Basis.looking_at(look - at).get_euler()])
		var shake: float = _shake(time, 1.05, 0.25, 0.035) + _shake(time, 1.52, 0.25, 0.04) \
				+ _shake(time, 3.98, 0.7, 0.14)
		shift_x.append([time, shake * sin(time * 91.0)])
		shift_y.append([time, shake * cos(time * 67.0)])
	_value_track(animation, "Shot:position", places)
	_value_track(animation, "Shot:rotation", turns)
	_value_track(animation, "Shot:h_offset", shift_x)
	_value_track(animation, "Shot:v_offset", shift_y)


static func _shake(time: float, at: float, length: float, size: float) -> float:
	if time < at or time > at + length:
		return 0.0
	var left: float = 1.0 - (time - at) / length
	return size * left * left


## Sounds, dust, the horns opening one by one and the blast ring.
func _bake_events(animation: Animation) -> void:
	var calls: Array = [
		["Sfx/Stilts", 0.3, &"play"], ["Sfx/Stilts", 3.0, &"stop"], ["Sfx/StampL", 1.04, &"play"],
		["Sfx/StampR", 1.51, &"play"], ["Sfx/Lock", 2.13, &"play"], ["Sfx/HornA", 2.85, &"play"],
		["Sfx/HornB", 3.11, &"play"], ["Sfx/HornC", 3.37, &"play"], ["Sfx/Inhale", 3.2, &"play"],
		["Sfx/Inhale", 3.95, &"stop"], ["Sfx/Blast", 3.95, &"play"], ["Sfx/BlastLow", 3.98, &"play"],
		["DustL", 1.05, &"restart"], ["DustR", 1.52, &"restart"], ["DustBlast", 3.98, &"restart"],
	]
	var tracks: Dictionary = {}
	for call_: Array in calls:
		if not tracks.has(call_[0]):
			var track: int = animation.add_track(Animation.TYPE_METHOD)
			animation.track_set_path(track, call_[0])
			tracks[call_[0]] = track
		animation.track_insert_key(tracks[call_[0]], call_[1], {"method": call_[2], "args": []})
	# ten horns, one every 0.085 s from 2.85 s
	_value_track(animation, ".:horns_open", [[0.0, 0.0], [2.85, 0.0], [3.7, 10.0], [LENGTH, 10.0]])
	_value_track(animation, ".:ring", [[0.0, 0.0], [3.97, 0.0], [3.98, 0.01], [4.6, 1.0], [LENGTH, 1.0]])
