extends Node
## Dev tool for #2020: bakes `hero_shot_anim.tres`, the `hero` animation of `hero_shot.tscn`.
## The poses are keyed here as a few targets (hips, spine angles, where the hands and feet are), eased
## frame by frame and solved with two-bone IK on the Claw's own rig, so planted limbs stay planted
## between keys. Run after changing a number:
##   godot --headless --path game res://enemies/jackal_claw/proof/hero_shot_build.tscn

const VISUAL := preload("res://enemies/jackal_claw/jackal_claw_visual.gd")
const OUT_PATH := "res://enemies/jackal_claw/hero_shot_anim.tres"
const SKEL_PATH := "RigRoot/Model/jackal_claw_rigged_runtime/jackal_rig/Skeleton3D"
const FPS := 30.0
const LENGTH := 2.2
## The piston rods' y scale follows the gap to the cylinder (measured on the glb's clips).
const ROD_FIXED_M := 0.365
const ROD_SCALE_PER_M := 7.0

## Every pose is in the Claw's own space (floor at y 0, facing -Z, its left is -X). Left values are
## written; the right side mirrors them unless a `_r` key says otherwise. Angles are forward lean.
const BASE := {
	"root": Vector3.ZERO,
	"hips": Vector3(0.0, 0.84, 0.0), "p_hips": 8.0, "p_s2": 14.0, "p_s3": 18.0, "p_neck": 0.0, "p_head": 0.0,
	"twist": 0.0,
	"hand": Vector3(-0.55, 0.82, -0.15), "fingers": Vector3(-0.1, -0.9, -0.4), "pole": Vector3(-0.3, 0.0, 1.0),
	"foot": Vector3(-0.29, 0.146, -0.07), "toe_pitch": 0.0,
}

const PERCH := {
	"root": Vector3(0.0, 1.55, 1.68), "hips": Vector3(0.0, 0.5, 0.12), "p_hips": 38.0, "p_s2": 55.0,
	"p_s3": 66.0, "p_neck": 10.0, "p_head": -6.0,
	"hand": Vector3(-0.42, 0.24, -0.46), "fingers": Vector3(-0.25, -0.45, -0.85), "pole": Vector3(-1.0, 0.4, 0.5),
	"foot": Vector3(-0.3, 0.146, 0.04),
}
const COIL := {
	"root": Vector3(0.0, 1.55, 1.72), "hips": Vector3(0.0, 0.4, 0.2), "p_hips": 52.0, "p_s2": 70.0,
	"p_s3": 82.0, "p_neck": 28.0, "p_head": 4.0,
	"hand": Vector3(-0.4, 0.22, -0.36), "fingers": Vector3(-0.3, -0.4, -0.85), "pole": Vector3(-1.0, 0.6, 0.4),
	"foot": Vector3(-0.3, 0.146, 0.04),
}
const LEAP := {
	"root": Vector3(0.0, 1.72, 0.95), "hips": Vector3(0.0, 0.86, 0.1), "p_hips": 42.0, "p_s2": 48.0,
	"p_s3": 50.0, "p_neck": -8.0, "p_head": -20.0,
	"hand": Vector3(-0.62, 1.38, -0.5), "fingers": Vector3(-0.45, 0.25, -0.85), "pole": Vector3(-1.0, -0.3, 0.5),
	"foot": Vector3(-0.27, 0.34, 0.42), "toe_pitch": 45.0,
}
const FALL := {
	"root": Vector3(0.0, 0.62, 0.22), "hips": Vector3(0.0, 0.72, 0.12), "p_hips": 50.0, "p_s2": 58.0,
	"p_s3": 62.0, "p_neck": 0.0, "p_head": -18.0,
	"hand": Vector3(-0.55, 0.46, -0.66), "fingers": Vector3(-0.25, -0.55, -0.8), "pole": Vector3(-1.0, 0.2, 0.5),
	"foot": Vector3(-0.34, 0.2, 0.14), "toe_pitch": 20.0,
}
const LAND := {
	"hips": Vector3(0.0, 0.36, 0.14), "p_hips": 62.0, "p_s2": 76.0, "p_s3": 84.0, "p_neck": 40.0, "p_head": 18.0,
	"hand": Vector3(-0.5, 0.27, -0.58), "fingers": Vector3(-0.35, -0.16, -0.92), "pole": Vector3(-1.0, 0.7, 0.3),
	"foot": Vector3(-0.42, 0.146, 0.12),
}
const PROWL := {
	"hips": Vector3(0.0, 0.52, 0.12), "p_hips": 52.0, "p_s2": 68.0, "p_s3": 72.0, "p_neck": -4.0, "p_head": -22.0,
	"hand": Vector3(-0.5, 0.26, -0.62), "fingers": Vector3(-0.3, -0.18, -0.93), "pole": Vector3(-1.0, 0.5, 0.4),
	"foot": Vector3(-0.42, 0.146, 0.12),
}
## Anticipation: curls up and crosses its blades before the snap.
const GATHER := {
	"hips": Vector3(0.0, 0.46, 0.08), "p_hips": 30.0, "p_s2": 46.0, "p_s3": 58.0, "p_neck": 38.0, "p_head": 24.0,
	"hand": Vector3(0.1, 0.72, -0.5), "fingers": Vector3(0.7, -0.35, -0.55), "pole": Vector3(-1.0, -0.2, 0.3),
	"hand_r": Vector3(-0.1, 0.6, -0.54), "fingers_r": Vector3(-0.7, -0.35, -0.55),
	"foot": Vector3(-0.42, 0.146, 0.1),
}
## Both blades flung wide and low, lunging at the camera.
const SNAP := {
	"hips": Vector3(0.0, 0.62, -0.08), "p_hips": 16.0, "p_s2": 24.0, "p_s3": 30.0, "p_neck": -6.0, "p_head": -18.0,
	"hand": Vector3(-0.8, 0.86, -0.3), "fingers": Vector3(-0.9, 0.05, -0.42), "pole": Vector3(-0.3, -0.2, 1.0),
	"foot": Vector3(-0.46, 0.146, 0.02),
}
## Reared up, blades raised, mane thrown back: the held pose.
const HOWL := {
	"hips": Vector3(0.0, 0.76, -0.02), "p_hips": 0.0, "p_s2": -6.0, "p_s3": -12.0, "p_neck": -16.0, "p_head": -30.0,
	"hand": Vector3(-0.68, 1.5, -0.2), "fingers": Vector3(-0.5, 0.85, -0.18), "pole": Vector3(-0.8, -0.5, 0.4),
	"foot": Vector3(-0.46, 0.146, 0.02),
}
## The other two: hunkered behind the wall, then up and answering.
const HIDDEN := {
	"hips": Vector3(0.0, 0.4, 0.1), "p_hips": 40.0, "p_s2": 56.0, "p_s3": 66.0, "p_neck": 40.0, "p_head": 30.0,
	"hand": Vector3(-0.4, 0.3, -0.4), "fingers": Vector3(-0.2, -0.5, -0.8), "pole": Vector3(-1.0, 0.3, 0.6),
	"foot": Vector3(-0.32, 0.146, 0.0),
}
const ANSWER := {
	"hips": Vector3(0.0, 0.84, 0.0), "p_hips": 0.0, "p_s2": -6.0, "p_s3": -12.0, "p_neck": -30.0, "p_head": -50.0,
	"hand": Vector3(-0.6, 0.9, 0.04), "fingers": Vector3(-0.5, -0.8, 0.1), "pole": Vector3(-0.5, 0.0, 1.0),
	"foot": Vector3(-0.3, 0.146, -0.05),
}

## [time, pose, ease into it, extra overrides]
var _main_keys: Array = [
	[0.00, PERCH, "io", {}],
	[0.20, COIL, "io", {}],
	[0.33, LEAP, "out", {}],
	[0.43, FALL, "in", {}],
	[0.50, LAND, "in", {}],
	[0.58, LAND, "out", {"hips": Vector3(0.0, 0.32, 0.14), "p_neck": 48.0}],
	[0.76, PROWL, "back", {}],
	[0.88, PROWL, "io", {"p_head": -28.0, "twist": 5.0}],
	[1.04, GATHER, "io", {}],
	[1.22, SNAP, "back", {}],
	[1.44, HOWL, "back", {}],
	[1.58, HOWL, "io", {"p_head": -35.0, "twist": 3.0}],
	[1.70, HOWL, "io", {"p_head": -27.0, "twist": -3.0}],
	[1.82, HOWL, "io", {"p_head": -34.0, "twist": 2.0}],
	[2.00, HOWL, "io", {}],
	[LENGTH, HOWL, "io", {}],
]

## name -> [floor position, start of the rise, turn in degrees]
const HOWLERS := {
	"HowlerL": [Vector3(-1.3, 0.85, 2.4), 1.24, -16.0],
	"HowlerR": [Vector3(1.35, 0.7, 2.45), 1.42, 18.0],
}


func _ready() -> void:
	var library := AnimationLibrary.new()
	var animation := Animation.new()
	animation.length = LENGTH
	animation.step = 1.0 / FPS
	_bake_body(animation, "Claw", _main_keys, 0.0)
	for name_: String in HOWLERS:
		var start: float = HOWLERS[name_][1]
		var at: Vector3 = HOWLERS[name_][0]
		var down := {"root": at + Vector3(0.0, -1.0, 0.0)}
		var up := {"root": at}
		_bake_body(animation, name_, [
			[0.0, HIDDEN, "io", down],
			[start, HIDDEN, "io", down],
			[start + 0.3, ANSWER, "back", up],
			[start + 0.5, ANSWER, "io", _with(up, {"p_head": -56.0, "twist": 4.0})],
			[start + 0.66, ANSWER, "io", _with(up, {"p_head": -46.0, "twist": -3.0})],
			[LENGTH, ANSWER, "io", up],
		], HOWLERS[name_][2])
		_value_track(animation, "%s:visible" % name_, [[0.0, false], [start, true]], Animation.UPDATE_DISCRETE)
	_bake_camera(animation)
	_bake_events(animation)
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


static func _sample(keys: Array, time: float) -> Dictionary:
	var i: int = 0
	while i < keys.size() - 2 and time > float(keys[i + 1][0]):
		i += 1
	var a: Dictionary = _full(keys[i])
	var b: Dictionary = _full(keys[i + 1])
	var t: float = clampf(inverse_lerp(keys[i][0], keys[i + 1][0], time), 0.0, 1.0)
	var w: float = _ease(keys[i + 1][2], t)
	var out: Dictionary = {}
	for side_key: String in ["hand", "fingers", "pole", "foot"]:
		for p: Dictionary in [a, b]:
			if not p.has(side_key + "_r"):
				p[side_key + "_r"] = (p[side_key] as Vector3) * Vector3(-1.0, 1.0, 1.0)
	for name_: String in a:
		if a[name_] is Vector3:
			out[name_] = (a[name_] as Vector3).lerp(b[name_], w)
		else:
			out[name_] = lerpf(a[name_], b[name_], w)
	return out


func _bake_body(animation: Animation, node_name: String, keys: Array, turn_deg: float) -> void:
	var visual: Node3D = VISUAL.new()
	add_child(visual)
	var skeleton: Skeleton3D = visual.call(&"get_skeleton")
	var base: String = "%s/%s" % [node_name, SKEL_PATH]
	var tracks: Dictionary = {} # [bone, type] -> track
	var frames: int = int(round(LENGTH * FPS))
	var last: Dictionary = {}
	var root_positions: Array = []
	for frame: int in frames + 1:
		var time: float = minf(frame / FPS, LENGTH)
		var pose: Dictionary = _sample(keys, time)
		_solve(skeleton, pose)
		root_positions.append([time, pose["root"]])
		for bone: int in skeleton.get_bone_count():
			var bone_name: String = skeleton.get_bone_name(bone)
			if bone_name.begins_with("hair") or bone_name.begins_with("pack") or bone_name.begins_with("foot_ik") \
					or bone_name.begins_with("knee") or bone_name.begins_with("piston_cyl"):
				continue
			var values: Dictionary = {Animation.TYPE_ROTATION_3D: skeleton.get_bone_pose_rotation(bone)}
			if bone_name == "hips":
				values[Animation.TYPE_POSITION_3D] = skeleton.get_bone_pose_position(bone)
			if bone_name.begins_with("piston_rod"):
				values[Animation.TYPE_SCALE_3D] = skeleton.get_bone_pose_scale(bone)
			for type: int in values:
				var id: String = "%s/%d" % [bone_name, type]
				if not tracks.has(id):
					var track: int = animation.add_track(type)
					animation.track_set_path(track, "%s:%s" % [base, bone_name])
					tracks[id] = track
				var value: Variant = values[type]
				if value is Quaternion and last.has(id) and (value as Quaternion).dot(last[id]) < 0.0:
					value = -(value as Quaternion)
				if not last.has(id) or not value.is_equal_approx(last[id]) or frame == frames:
					# Keep the key before a change so a held pose stays held.
					if last.has(id) and animation.track_get_key_time(tracks[id], animation.track_get_key_count(tracks[id]) - 1) < time - 1.5 / FPS:
						animation.track_insert_key(tracks[id], time - 1.0 / FPS, last[id])
					animation.track_insert_key(tracks[id], time, value)
					last[id] = value
	_value_track(animation, "%s:position" % node_name, root_positions, Animation.UPDATE_CONTINUOUS)
	_value_track(animation, "%s:rotation_degrees" % node_name, [[0.0, Vector3(0.0, turn_deg, 0.0)]], Animation.UPDATE_CONTINUOUS)
	visual.free()


func _solve(skeleton: Skeleton3D, pose: Dictionary) -> void:
	skeleton.reset_bone_poses()
	var hips: int = skeleton.find_bone("hips")
	var parent: Transform3D = skeleton.get_bone_global_pose(skeleton.get_bone_parent(hips))
	var rest_hips: Vector3 = skeleton.get_bone_global_rest(hips).origin
	var at: Vector3 = pose["hips"]
	skeleton.set_bone_pose_position(hips, parent.affine_inverse() * Vector3(at.x, at.y, rest_hips.z + at.z))
	var twist: float = pose["twist"]
	_lean(skeleton, "hips", pose["p_hips"], twist * 0.3)
	_lean(skeleton, "spine_01", lerpf(pose["p_hips"], pose["p_s2"], 0.5), twist * 0.5)
	_lean(skeleton, "spine_02", pose["p_s2"], twist * 0.7)
	_lean(skeleton, "spine_03", pose["p_s3"], twist)
	_lean(skeleton, "neck", pose["p_neck"], twist * 1.3)
	_lean(skeleton, "head", pose["p_head"], twist * 1.6)
	for side: String in ["L", "R"]:
		var suffix: String = "" if side == "L" else "_r"
		var hand_target: Vector3 = pose["hand" + suffix]
		# The shoulder girdle follows the reach a little.
		_aim(skeleton, "clavicle_" + side, "upperarm_" + side, hand_target, 0.25)
		_limb(skeleton, "upperarm_" + side, "forearm_" + side, "hand_" + side, hand_target,
				pose["pole" + suffix], Vector3(0.0, 0.0, 1.0))
		var fingers: Vector3 = pose["fingers" + suffix]
		var out_ref := Vector3(-1.0 if side == "L" else 1.0, 0.0, 0.0)
		var hand: int = skeleton.find_bone("hand_" + side)
		var rest: Basis = skeleton.get_bone_global_rest(hand).basis.orthonormalized()
		_set_global(skeleton, hand, _frame(fingers, Vector3.UP.cross(fingers) * out_ref.x * -1.0)
				* _frame(rest.y, Vector3.UP.cross(rest.y) * out_ref.x * -1.0).inverse() * rest)
		var foot_target: Vector3 = pose["foot" + suffix]
		_limb(skeleton, "thigh_" + side, "shin_" + side, "foot_" + side, foot_target,
				Vector3(-0.35 if side == "L" else 0.35, 0.0, -1.0), Vector3(0.0, 0.0, -1.0))
		var foot: int = skeleton.find_bone("foot_" + side)
		_set_global(skeleton, foot, Basis(Vector3.RIGHT, -deg_to_rad(pose["toe_pitch"]))
				* skeleton.get_bone_global_rest(foot).basis.orthonormalized())
		var toe: int = skeleton.find_bone("toe_" + side)
		_set_global(skeleton, toe, Basis(Vector3.RIGHT, -deg_to_rad(pose["toe_pitch"]))
				* skeleton.get_bone_global_rest(toe).basis.orthonormalized())
	for side: String in ["L", "R"]:
		_piston(skeleton, side)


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


## Global orientation = the rest one, leaned forward by `lean_deg` and turned by `turn_deg`.
func _lean(skeleton: Skeleton3D, bone_name: String, lean_deg: float, turn_deg: float) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	var turn := Basis(Vector3.UP, deg_to_rad(turn_deg)) * Basis(Vector3.RIGHT, -deg_to_rad(lean_deg))
	_set_global(skeleton, bone, turn * skeleton.get_bone_global_rest(bone).basis.orthonormalized())


## Swings `bone` `amount` of the way from where its parent carries it toward `target`.
func _aim(skeleton: Skeleton3D, bone_name: String, child_name: String, target: Vector3, amount: float) -> void:
	var bone: int = skeleton.find_bone(bone_name)
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var now: Vector3 = pose.origin.direction_to(skeleton.get_bone_global_pose(skeleton.find_bone(child_name)).origin)
	var want: Vector3 = pose.origin.direction_to(target)
	var swing := Quaternion.IDENTITY.slerp(Quaternion(now, want), amount)
	_set_global(skeleton, bone, Basis(swing) * pose.basis.orthonormalized())


## Two-bone IK: `end` on `target`, the middle joint bent toward `pole`.
func _limb(skeleton: Skeleton3D, upper_name: String, lower_name: String, end_name: String, target: Vector3,
		pole: Vector3, rest_pole: Vector3) -> void:
	var upper: int = skeleton.find_bone(upper_name)
	var lower: int = skeleton.find_bone(lower_name)
	var end: int = skeleton.find_bone(end_name)
	var ra: Vector3 = skeleton.get_bone_global_rest(upper).origin
	var rb: Vector3 = skeleton.get_bone_global_rest(lower).origin
	var rc: Vector3 = skeleton.get_bone_global_rest(end).origin
	var l1: float = ra.distance_to(rb)
	var l2: float = rb.distance_to(rc)
	var a: Vector3 = skeleton.get_bone_global_pose(upper).origin
	var dir: Vector3 = a.direction_to(target)
	# A joint never goes dead straight or folds flat.
	var d: float = clampf(a.distance_to(target), (l1 + l2) * 0.42, (l1 + l2) * 0.985)
	var cos_a: float = clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
	var perp: Vector3 = (pole - dir * pole.dot(dir)).normalized()
	var mid: Vector3 = a + dir * l1 * cos_a + perp * l1 * sqrt(1.0 - cos_a * cos_a)
	var tip: Vector3 = a + dir * d
	var rest_upper: Basis = skeleton.get_bone_global_rest(upper).basis.orthonormalized()
	var rest_lower: Basis = skeleton.get_bone_global_rest(lower).basis.orthonormalized()
	_set_global(skeleton, upper, _frame(mid - a, perp) * _frame(rb - ra, rest_pole).inverse() * rest_upper)
	_set_global(skeleton, lower, _frame(tip - mid, perp) * _frame(rc - rb, rest_pole).inverse() * rest_lower)


## The rod runs from its socket on the back to the cylinder on the hand, stretching to reach.
func _piston(skeleton: Skeleton3D, side: String) -> void:
	var rod: int = skeleton.find_bone("piston_rod_" + side)
	var pose: Transform3D = skeleton.get_bone_global_pose(rod)
	var cylinder: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone("piston_cyl_" + side)).origin
	var now: Vector3 = pose.basis.y.normalized()
	_set_global(skeleton, rod, Basis(Quaternion(now, pose.origin.direction_to(cylinder))) * pose.basis.orthonormalized())
	var stretch: float = maxf(0.1, (pose.origin.distance_to(cylinder) - ROD_FIXED_M) * ROD_SCALE_PER_M)
	skeleton.set_bone_pose_scale(rod, Vector3(1.0, stretch, 1.0))


func _value_track(animation: Animation, path: String, keys: Array, mode: int) -> void:
	var track: int = animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(track, path)
	animation.value_track_set_update_mode(track, mode)
	for key: Array in keys:
		animation.track_insert_key(track, key[0], key[1])


## Low and wide: one dolly from the wall top down onto the howl, shaken by the landing and the howl.
func _bake_camera(animation: Animation) -> void:
	var from := Vector3(1.2, 0.4, -3.4)
	var to := Vector3(0.3, 0.5, -2.28)
	var look_from := Vector3(0.0, 1.75, 1.4)
	var look_to := Vector3(0.0, 1.27, 0.1)
	var places: Array = []
	var turns: Array = []
	var shift_x: Array = []
	var shift_y: Array = []
	for frame: int in int(round(LENGTH * FPS)) + 1:
		var time: float = minf(frame / FPS, LENGTH)
		var w: float = _ease("io", clampf(time / 1.45, 0.0, 1.0))
		var at: Vector3 = from.lerp(to, w)
		var look: Vector3 = look_from.lerp(look_to, _ease("io", clampf(time / 0.7, 0.0, 1.0)))
		places.append([time, at])
		turns.append([time, Basis.looking_at(look - at).get_euler()])
		var shake: float = _shake(time, 0.5, 0.3, 0.07) + _shake(time, 1.3, 0.55, 0.022)
		shift_x.append([time, shake * sin(time * 91.0)])
		shift_y.append([time, shake * cos(time * 67.0)])
	_value_track(animation, "Shot:position", places, Animation.UPDATE_CONTINUOUS)
	_value_track(animation, "Shot:rotation", turns, Animation.UPDATE_CONTINUOUS)
	_value_track(animation, "Shot:h_offset", shift_x, Animation.UPDATE_CONTINUOUS)
	_value_track(animation, "Shot:v_offset", shift_y, Animation.UPDATE_CONTINUOUS)


static func _shake(time: float, at: float, length: float, size: float) -> float:
	if time < at or time > at + length:
		return 0.0
	var left: float = 1.0 - (time - at) / length
	return size * left * left


## Sounds, dust and the wind that throws the manes back.
func _bake_events(animation: Animation) -> void:
	var calls: Dictionary = {
		"Sfx/Leap": [0.18, &"play"], "Sfx/Land": [0.49, &"play"], "Sfx/Scrape": [0.52, &"play"],
		"Sfx/Gather": [0.9, &"play"], "Sfx/SnapL": [1.1, &"play"], "Sfx/SnapR": [1.14, &"play"],
		"Sfx/Howl": [1.3, &"play"], "Sfx/HowlLow": [1.34, &"play"], "Sfx/AnswerL": [1.5, &"play"],
		"Sfx/AnswerR": [1.7, &"play"], "DustLand": [0.5, &"restart"], "DustLeap": [0.24, &"restart"],
	}
	for path: String in calls:
		var track: int = animation.add_track(Animation.TYPE_METHOD)
		animation.track_set_path(track, path)
		animation.track_insert_key(track, calls[path][0], {"method": calls[path][1], "args": []})
	_value_track(animation, ".:mane_wind", [[0.0, 0.0], [0.5, 0.0], [1.0, 0.0], [1.3, 9.0], [1.8, 5.0], [LENGTH, 4.0]],
			Animation.UPDATE_CONTINUOUS)
