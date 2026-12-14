extends SceneTree
## Bakes the Jackal Pouncer's entrance (#2021) into `hero.res`, the one `hero` animation of
## `hero_shot.tscn`: the body clip keyed in Blender (`art-src/enemies/jackal_pouncer/hero_actions.py`,
## read from `.swarm/hero/hero.glb`), the leap from the ledge, the camera, the bottles filling with light,
## the dust and the sound cues. Without the glb the body tracks of the current `hero.res` are kept, so the
## camera and the timing can be retuned with Godot alone:
##   godot --headless --path game -s res://enemies/jackal_pouncer/hero_bake.gd

const OUT := "res://enemies/jackal_pouncer/hero.res"
const VISUAL := "res://enemies/jackal_pouncer/jackal_pouncer_visual.gd"

const BODY_GLB := "../.swarm/hero/hero.glb"
const LENGTH_S := 2.0
const STEP_S := 1.0 / 60.0
const LAUNCH_S := 1.02
const LAND_S := 1.42
const PERCH := Vector3(0.0, 1.55, 2.3)
const LEAP_LIFT_M := 0.55

## Camera keys: time, position, look-at point, vertical FOV. One swoop: low under the ledge, out to a
## three-quarter view of the dive, then down to settle just under the Pouncer's face.
const CAMERA: Array = [
	[0.0, Vector3(0.45, 0.42, -1.25), Vector3(0.0, 2.1, 2.0), 46.0],
	[0.95, Vector3(0.34, 0.45, -1.12), Vector3(0.0, 2.05, 2.0), 42.0],
	[1.22, Vector3(1.1, 1.1, -1.2), Vector3(0.0, 2.4, 0.7), 34.0],
	[1.45, Vector3(0.1, 0.68, -1.75), Vector3(0.0, 0.85, -0.45), 67.0],
	[1.65, Vector3(0.1, 0.88, -1.62), Vector3(0.0, 1.17, -0.6), 64.0],
	[2.0, Vector3(0.1, 0.88, -1.57), Vector3(0.0, 1.18, -0.6), 63.0],
]
## Shakes: time, size (m). Gone before the held pose.
const SHAKES: Array = [[LAUNCH_S, 0.02], [LAND_S, 0.07]]
const SHAKE_S := 0.22

const SOUNDS: Array = [[0.0, &"hiss"], [0.08, &"whistle"], [LAUNCH_S, &"whoosh"], [LAND_S, &"landing"]]


func _initialize() -> void:
	_bake.call_deferred()


func _bake() -> void:
	await process_frame
	var visual := Node3D.new()
	visual.set_script(load(VISUAL))
	root.add_child(visual)
	await process_frame
	# The glb's own root gets a generated name; hero_shot.gd gives it this same one.
	visual.get_node("RigRoot/Model").get_child(0).name = "Rig"
	var skeleton: Skeleton3D = visual.call(&"get_skeleton")
	var skel_path := "Enemy/Visual/%s" % visual.get_path_to(skeleton)
	var bottle_paths: Array[String] = []
	for bottle_name: String in ["bottle_l", "bottle_r"]:
		bottle_paths.append("Enemy/Visual/%s" % visual.get_path_to(visual.find_child(bottle_name, true, false)))

	var anim := Animation.new()
	anim.length = LENGTH_S
	anim.loop_mode = Animation.LOOP_NONE
	_add_body(anim, skeleton, skel_path)
	_add_leap(anim)
	_add_camera(anim)
	_add_glow(anim, bottle_paths)
	_add_face(anim)
	_add_dust(anim)
	_add_sounds(anim)
	visual.queue_free()
	var err: Error = ResourceSaver.save(anim, OUT, ResourceSaver.FLAG_COMPRESS)
	print("hero_bake: %s, %d tracks (%s)" % [OUT, anim.get_track_count(), error_string(err)])
	quit(0 if err == OK else 1)


func _add_body(anim: Animation, skeleton: Skeleton3D, skel_path: String) -> void:
	var source: Animation = _glb_clip()
	# The export drops the rig's `root` bone, so the glb's hips are in model space; the game's skeleton
	# wants them relative to `root`. Tracks kept from `hero.res` are converted already.
	var to_root := Transform3D.IDENTITY
	if source != null:
		to_root = skeleton.get_bone_global_rest(skeleton.get_bone_parent(skeleton.find_bone("hips"))).affine_inverse()
	if source == null:
		source = load(OUT) as Animation
		print("hero_bake: no %s, keeping the body tracks of %s" % [BODY_GLB, OUT])
	for t: int in source.get_track_count():
		var kind: Animation.TrackType = source.track_get_type(t)
		if kind != Animation.TYPE_ROTATION_3D and kind != Animation.TYPE_POSITION_3D:
			continue
		var bone: String = source.track_get_path(t).get_concatenated_subnames()
		if skeleton.find_bone(bone) < 0 or (kind == Animation.TYPE_POSITION_3D and bone != "hips"):
			continue
		var track: int = anim.add_track(kind)
		anim.track_set_path(track, "%s:%s" % [skel_path, bone])
		for k: int in source.track_get_key_count(t):
			var value: Variant = source.track_get_key_value(t, k)
			if bone == "hips":
				if kind == Animation.TYPE_POSITION_3D:
					value = to_root * (value as Vector3)
				else:
					value = to_root.basis.get_rotation_quaternion() * (value as Quaternion)
			anim.track_insert_key(track, source.track_get_key_time(t, k), value)


func _glb_clip() -> Animation:
	var path: String = ProjectSettings.globalize_path("res://").path_join(BODY_GLB).simplify_path()
	if not FileAccess.file_exists(path):
		return null
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return null
	var scene: Node = doc.generate_scene(state)
	var player := scene.find_child("AnimationPlayer", true, false) as AnimationPlayer
	var clip: Animation = player.get_animation(player.get_animation_list()[0]).duplicate()
	scene.free()
	return clip


## Perched on the ledge, then an arc to the floor that ends at the origin.
func _add_leap(anim: Animation) -> void:
	var track: int = _value_track(anim, "Enemy:position")
	var steps: int = int(round(LENGTH_S / STEP_S))
	for i: int in steps + 1:
		var t: float = i * STEP_S
		var u: float = clampf((t - LAUNCH_S) / (LAND_S - LAUNCH_S), 0.0, 1.0)
		var at: Vector3 = PERCH.lerp(Vector3.ZERO, u)
		at.y += LEAP_LIFT_M * 4.0 * u * (1.0 - u)
		anim.track_insert_key(track, t, at)


func _add_camera(anim: Animation) -> void:
	var pos: int = _value_track(anim, "Shot:position")
	var rot: int = _value_track(anim, "Shot:quaternion")
	var fov: int = _value_track(anim, "Shot:fov")
	var steps: int = int(round(LENGTH_S / STEP_S))
	for i: int in steps + 1:
		var t: float = i * STEP_S
		var a: Array = CAMERA[0]
		var b: Array = CAMERA[0]
		for k: int in CAMERA.size() - 1:
			if t >= float(CAMERA[k][0]):
				a = CAMERA[k]
				b = CAMERA[k + 1]
		var u: float = smoothstep(0.0, 1.0, clampf((t - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0])), 0.0, 1.0))
		var from: Vector3 = (a[1] as Vector3).lerp(b[1], u)
		var target: Vector3 = (a[2] as Vector3).lerp(b[2], u)
		for shake: Array in SHAKES:
			var age: float = t - float(shake[0])
			if age >= 0.0 and age < SHAKE_S:
				var size: float = float(shake[1]) * (1.0 - age / SHAKE_S)
				var jolt := Vector3(sin(age * 95.0) * 0.6, cos(age * 70.0), 0.0) * size
				from += jolt
				target += jolt * 0.5
		anim.track_insert_key(pos, t, from)
		anim.track_insert_key(rot, t, Basis.looking_at(target - from).get_rotation_quaternion())
		anim.track_insert_key(fov, t, lerpf(a[3], b[3], u))


## The bottles fill with light while it coils and burn full from the launch on. `hero_sculpt.gd` leaves
## them nothing but their glow, so an energy of 1 is exactly the reserved amber `#ffb21f`: no more, or
## it clips toward yellow.
func _add_glow(anim: Animation, bottle_paths: Array[String]) -> void:
	var tracks: Array[int] = []
	for path: String in bottle_paths:
		tracks.append(_value_track(anim, path + ":surface_material_override/0:shader_parameter/emissive_energy"))
	var light: int = _value_track(anim, "Enemy/Glow:light_energy")
	for key: Array in [[0.0, 0.3, 0.0], [0.35, 0.45, 0.35], [0.6, 0.65, 0.8], [0.9, 1.0, 1.6], [LAUNCH_S, 1.0, 2.0],
			[LAND_S, 1.0, 1.0], [1.6, 1.0, 1.3], [LENGTH_S, 1.0, 1.1]]:
		for track: int in tracks:
			anim.track_insert_key(track, key[0], key[1])
		anim.track_insert_key(light, key[0], key[2])


## The back arms swing their blades forward in flight, overshoot on landing and settle; the jaw drops with them.
func _add_face(anim: Animation) -> void:
	var claws: int = _value_track(anim, ".:claws_forward")
	for key: Array in [[0.0, 0.0], [LAUNCH_S, 0.0], [1.22, 0.15], [LAND_S, 0.45], [1.52, 1.1], [1.65, 1.0], [LENGTH_S, 1.0]]:
		anim.track_insert_key(claws, key[0], key[1])
	var jaw: int = _value_track(anim, ".:jaw_open")
	for key: Array in [[0.0, 0.0], [LAUNCH_S, 0.0], [1.2, 0.8], [LAND_S, 0.6], [1.58, 1.0], [LENGTH_S, 1.0]]:
		anim.track_insert_key(jaw, key[0], key[1])


## Grit off the ledge at the launch and a ring of dust where it lands; hand-keyed, so it looks the same
## every time and has settled out of the face by the held pose.
func _add_dust(anim: Animation) -> void:
	for i: int in 6:
		var side: float = -1.0 if i % 2 == 0 else 1.0
		var from := PERCH + Vector3(side * (0.15 + 0.12 * float(i / 2)), 0.05, -0.25)
		_add_puff(anim, "Props/Grit%d" % i, LAUNCH_S, from, from + Vector3(side * 0.3, -0.55 - 0.1 * float(i % 3), -0.15), 0.1)
	for i: int in 14:
		var angle: float = TAU * (float(i) + 0.5) / 14.0
		var dir := Vector3(cos(angle), 0.0, sin(angle) * 0.7)
		var from: Vector3 = dir * 0.45 + Vector3(0.0, 0.08, 0.0)
		var to: Vector3 = dir * (1.35 + 0.15 * float(i % 3)) + Vector3(0.0, 0.22 + 0.06 * float(i % 4), 0.0)
		_add_puff(anim, "Props/Dust%d" % i, LAND_S, from, to, 0.2 + 0.03 * float(i % 3))


func _add_puff(anim: Animation, node: String, at_s: float, from: Vector3, to: Vector3, size: float) -> void:
	var show: int = _value_track(anim, node + ":visible")
	anim.value_track_set_update_mode(show, Animation.UPDATE_DISCRETE)
	var pos: int = _value_track(anim, node + ":position")
	var scale: int = _value_track(anim, node + ":scale")
	anim.track_insert_key(show, 0.0, false)
	anim.track_insert_key(show, at_s, true)
	anim.track_insert_key(pos, at_s, from)
	anim.track_insert_key(pos, at_s + 0.16, from.lerp(to, 0.75))
	anim.track_insert_key(pos, LENGTH_S, to)
	anim.track_insert_key(scale, at_s, Vector3.ONE * size * 0.4)
	anim.track_insert_key(scale, at_s + 0.16, Vector3.ONE * size)
	anim.track_insert_key(scale, LENGTH_S, Vector3.ONE * size * 0.35)


func _add_sounds(anim: Animation) -> void:
	var track: int = anim.add_track(Animation.TYPE_METHOD)
	anim.track_set_path(track, ".")
	for cue: Array in SOUNDS:
		anim.track_insert_key(track, cue[0], {"method": &"play_sound", "args": [cue[1]]})


func _value_track(anim: Animation, path: String) -> int:
	var track: int = anim.add_track(Animation.TYPE_VALUE)
	anim.track_set_path(track, path)
	return track
