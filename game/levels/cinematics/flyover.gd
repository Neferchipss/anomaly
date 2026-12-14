class_name Flyover
extends Node
## #2027: the 8 s flyover that opens a New Game, run by Level 1. From the wreck on the horizon it rushes back
## over the scrapyard, passes a pack of Jackals whose heads turn, and lands in the player's eyes as the gun comes
## up. It drives the player's own camera, so there is no cut: the last frame is the first gameplay frame.
## Any key, mouse button or pad button skips to that same state.

signal finished()

const CinePath := preload("res://levels/cinematics/cine_path.gd")
const JackalVisual := preload("res://enemies/jackal_claw/jackal_claw_visual.gd")
const DURATION_S := 8.0
## The gun rises over the last stretch.
const GUN_UP_S := 0.7
const GUN_DROP_M := 0.45
## A save older than this is not the one NEW GAME just wrote.
const FRESH_SAVE_S := 120.0
## The path up to the landing; the last key (the player's eyes) is added in `begin`.
const KEYS: Array = [
	[0.0, Vector3(1.6, -14.3, -404.0), Vector3(0.0, 138.0, -700.0)],
	[1.5, Vector3(0.8, -14.0, -390.0), Vector3(0.0, 124.0, -700.0)],
	[2.6, Vector3(-1.0, -11.0, -330.0), Vector3(0.0, 22.0, -600.0)],
	[3.4, Vector3(-2.0, 14.0, -255.0), Vector3(0.0, -2.0, -430.0)],
	[4.4, Vector3(0.0, 24.0, -130.0), Vector3(0.0, -2.0, -235.0)],
	[5.4, Vector3(0.6, 4.6, -66.0), Vector3(0.0, 1.0, -96.0)],
	[6.3, Vector3(0.5, 2.0, -40.0), Vector3(0.0, 1.0, -62.0)],
	[7.1, Vector3(0.1, 1.9, -17.0), Vector3(0.0, 1.3, -40.0)],
]
## Jackals beside the low pass: [spot, yaw of the body].
const PACK: Array = [
	[Vector3(-3.3, 0.0, -41.0), -0.25], [Vector3(3.4, 0.0, -35.0), 0.3], [Vector3(-2.9, 0.0, -31.0), -0.1],
	[Vector3(2.8, 0.0, -26.0), 0.2], [Vector3(3.9, 0.0, -45.0), 0.35],
]
const HEADS_TURN_AT_S := 5.3
const HEAD_YAW_MAX := 2.2
const LEAP_AT_S := 6.95
## The opening shot lies on the sand under the wreck, then widens to the player's view as the rush back starts.
const ZOOM_FOV := 66.0
const ZOOM_HELD_S := 1.0
const ZOOM_OUT_S := 3.4
## The yard under the level, seen from the air; gone once the camera is down in the street.
const YARD_Y := -16.0
const YARD_GONE_S := 6.9
const LANE := Rect2(-7.5, -600.0, 15.0, 330.0)
## Cars nosing into the lane where the camera starts and passes: [x, z, yaw].
const LANE_CARS: Array = [
	[-7.0, -412.0, 1.1], [7.4, -417.0, -1.25], [-8.0, -398.0, 1.45], [8.2, -400.0, -1.7], [-7.4, -382.0, 1.2],
	[7.6, -384.0, -1.4], [-7.8, -366.0, 1.6], [7.2, -362.0, -1.2], [-7.2, -348.0, 1.3], [8.0, -343.0, -1.5],
]
const LEAP_S := 0.8

var elapsed_s: float = 0.0
var _level: Node3D
var _player: CharacterBody3D
var _camera: Camera3D
var _gun: Node3D
var _keys: Array = []
var _pack: Array[Node3D] = []
var _head_yaw: Array[float] = []
var _done: bool = false
var _skip_frames: int = -1
var _camera_local: Transform3D
var _gun_local: Vector3
var _player_mode: Node.ProcessMode
var _player_disable: CollisionObject3D.DisableMode
var _hidden: Array[CanvasLayer] = []
var _yard: Node3D
var _fov: float
var _lessons: Node


## Where the flyover's camera starts, for a cinematic that hands its camera over.
static func start_transform() -> Transform3D:
	return CinePath.sample(KEYS, 0.0)


## True only for the Level 1 that NEW GAME (or PLAY on a game with no save at all) is loading: never for
## CONTINUE or a loaded slot, a retry, or level select once anything has been played.
static func is_new_game_start(level_path: String, saves: Node, progress: Progress) -> bool:
	if saves == null or not (saves.get(&"_pending") as Dictionary).is_empty():
		return false
	if float(saves.get(&"play_time_s")) > 0.0:
		return false
	if int(saves.call(&"newest_slot")) < 0:
		for id: StringName in Progress.LEVELS:
			if progress.is_completed(id):
				return false
		return true
	var data: Dictionary = saves.call(&"read_slot", 0)
	return String(data.get("level", "")) == level_path and str(data.get("arena", "-")) == "" \
			and (data.get("cleared", [0]) as Array).is_empty() and (data.get("checkpoint", {0: 0}) as Dictionary).is_empty() \
			and float(data.get("play_time_s", -1.0)) == 0.0 \
			and Time.get_unix_time_from_system() - float(data.get("saved_unix", 0.0)) < FRESH_SAVE_S


## Takes the camera and the controls from `level`'s player until `finished`.
func begin(level: Node3D) -> void:
	_level = level
	process_mode = Node.PROCESS_MODE_ALWAYS
	_player = level.get_node(^"Player") as CharacterBody3D
	_camera = _player.get_node(^"Camera") as Camera3D
	_camera_local = _camera.transform
	var eye: Transform3D = _camera.global_transform
	_keys = KEYS.duplicate()
	_keys.append([DURATION_S, eye.origin, eye.origin - eye.basis.z * 23.0])

	_player_mode = _player.process_mode
	_player_disable = _player.disable_mode
	_player.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_camera.top_level = true
	_gun = _camera.get_node_or_null(^"MultiF") as Node3D
	if _gun != null:
		_gun_local = _gun.position
		_gun.visible = false
	_hidden = hide_layers(level.get_node_or_null(^"HUD"))
	_fov = _camera.fov
	_build_ground()
	_lessons = level.get_node_or_null(^"Onboarding/Lessons")
	if _lessons != null:
		_lessons.process_mode = Node.PROCESS_MODE_DISABLED
	# The whole route is in shot from the air; streaming takes over again on landing.
	if level.has_method(&"show_all_pieces"):
		level.call(&"show_all_pieces")
	_spawn_pack()
	_apply(0.0)


## Hides `hud` and every layer in it (the crosshair is a layer of its own); returns the ones to show again.
static func hide_layers(hud: Node) -> Array[CanvasLayer]:
	var hidden: Array[CanvasLayer] = []
	if hud == null:
		return hidden
	var layers: Array[Node] = hud.find_children("*", "CanvasLayer", true, false)
	layers.append(hud)
	for node: Node in layers:
		var layer := node as CanvasLayer
		if layer != null and layer.visible:
			layer.visible = false
			hidden.append(layer)
	return hidden


func is_done() -> bool:
	return _done


## The camera's transform at `t` seconds (after `begin`).
func pose_at(t: float) -> Transform3D:
	return CinePath.sample(_keys, t)


func skip() -> void:
	if not _done:
		_finish()


func _input(event: InputEvent) -> void:
	if _done or get_tree().paused:
		return
	var key := event as InputEventKey
	var press: bool = (key != null and key.pressed and not key.echo) \
			or (event is InputEventMouseButton and event.is_pressed()) \
			or (event is InputEventJoypadButton and event.is_pressed())
	if press:
		get_viewport().set_input_as_handled()
		# Two frames later, so the same press is not also the first jump of the game.
		if _skip_frames < 0:
			_skip_frames = 2


func _process(delta: float) -> void:
	if _done:
		return
	var loader: Node = get_node_or_null(^"/root/SceneLoader")
	var held: bool = get_tree().paused or (loader != null and bool(loader.call(&"is_loading")))
	if not held:
		if _skip_frames > 0:
			_skip_frames -= 1
		elif _skip_frames == 0:
			_finish()
			return
		# A long load frame must not eat the opening shot.
		elapsed_s = minf(elapsed_s + minf(delta, 0.05 * maxf(1.0, Engine.time_scale)), DURATION_S)
	_apply(0.0 if held else delta)
	if elapsed_s >= DURATION_S:
		_finish()


func _apply(delta: float) -> void:
	_camera.global_transform = pose_at(elapsed_s)
	_camera.fov = lerpf(ZOOM_FOV, _fov, smoothstep(ZOOM_HELD_S, ZOOM_OUT_S, elapsed_s))
	_yard.visible = elapsed_s < YARD_GONE_S
	var left: float = DURATION_S - elapsed_s
	if _gun != null and left < GUN_UP_S:
		var up: float = 1.0 - clampf(left / GUN_UP_S, 0.0, 1.0)
		_gun.visible = true
		_gun.position = _gun_local + Vector3.DOWN * GUN_DROP_M * pow(1.0 - up, 2.0)
	_drive_pack(delta)


func _finish() -> void:
	_done = true
	elapsed_s = DURATION_S
	_camera.top_level = false
	_camera.transform = _camera_local
	_camera.reset_physics_interpolation()
	if _gun != null:
		_gun.visible = true
		_gun.position = _gun_local
	for layer: CanvasLayer in _hidden:
		layer.visible = true
	_camera.fov = _fov
	_yard.queue_free()
	if _lessons != null:
		_lessons.process_mode = Node.PROCESS_MODE_INHERIT
	_player.process_mode = _player_mode
	_player.disable_mode = _player_disable
	if _level.has_method(&"restore_streaming"):
		_level.call(&"restore_streaming")
	for jackal: Node3D in _pack:
		jackal.queue_free()
	_pack.clear()
	finished.emit()
	queue_free()


## The level stands alone in the haze: lay the scrapyard under it, clear of its pieces.
func _build_ground() -> void:
	var under: Array[Rect2] = []
	for piece: Node in _level.get_children():
		if not (piece is Node3D) or piece.name == &"WreckBackdrop":
			continue
		var bounds := AABB()
		for node: Node in piece.find_children("*", "GeometryInstance3D", true, false):
			var mesh := node as GeometryInstance3D
			var box: AABB = mesh.global_transform * mesh.get_aabb()
			if box.size.length() < 150.0:
				bounds = box if not bounds.has_volume() else bounds.merge(box)
		if bounds.has_volume():
			under.append(Rect2(bounds.position.x, bounds.position.z, bounds.size.x, bounds.size.z).grow(6.0))
	_yard = Node3D.new()
	_yard.name = "FlyoverYard"
	_level.add_child(_yard)
	# The lane the camera rushes down between the cars, with the pump's cables running along it to the wreck.
	under.append(LANE)
	for spot: Array in LANE_CARS:
		var car := ClosingCinematic.YARD_CARS[0].instantiate() as Node3D
		car.position = Vector3(spot[0], YARD_Y, spot[1])
		car.rotation.y = spot[2]
		car.scale = Vector3.ONE * 1.25
		_yard.add_child(car)
	for side: float in [-1.0, 1.0]:
		var cable := PumpCable.new()
		var spots := PackedVector3Array()
		for i: int in 34:
			var z: float = -300.0 - 9.0 * i
			spots.append(Vector3(side * (2.6 + 0.9 * sin(z * 0.045 + side)), YARD_Y, z))
		cable.points = spots
		_yard.add_child(cable)
	ClosingCinematic.build_yard(_yard, YARD_Y, Rect2(-170.0, -480.0, 340.0, 520.0), 380, under)


func _spawn_pack() -> void:
	for spot: Array in PACK:
		var jackal: Node3D = JackalVisual.new()
		_level.add_child(jackal)
		jackal.global_position = spot[0]
		jackal.rotation.y = spot[1]
		_pack.append(jackal)
		_head_yaw.append(0.0)


## Idle until the camera reaches them, heads following it past, then over the walls and gone.
func _drive_pack(delta: float) -> void:
	for i: int in _pack.size():
		var jackal: Node3D = _pack[i]
		var spot: Vector3 = PACK[i][0]
		var leap: float = clampf((elapsed_s - LEAP_AT_S - 0.07 * i) / LEAP_S, 0.0, 1.0)
		if leap > 0.0:
			var side: float = signf(spot.x)
			var land := Vector3(side * 10.0, 0.0, spot.z - 5.0)
			jackal.global_position = spot.lerp(land, leap) + Vector3.UP * 26.0 * leap * (1.0 - leap)
			jackal.rotation.y = atan2(-(land.x - spot.x), -(land.z - spot.z))
			jackal.visible = leap < 1.0
		jackal.call(&"update_pose", delta, leap)
		if elapsed_s >= HEADS_TURN_AT_S and leap <= 0.0:
			var to: Vector3 = jackal.global_transform.basis.inverse() * (_camera.global_position - jackal.global_position)
			var wanted: float = clampf(atan2(-to.x, -to.z), -HEAD_YAW_MAX, HEAD_YAW_MAX)
			_head_yaw[i] = lerp_angle(_head_yaw[i], wanted, clampf(delta * 5.0, 0.0, 1.0))
			_turn_head(jackal, _head_yaw[i])


## Turns the neck and head by half of `yaw` each, after the clip has posed them.
func _turn_head(jackal: Node3D, yaw: float) -> void:
	var skeleton: Skeleton3D = jackal.call(&"get_skeleton")
	if skeleton == null:
		return
	for bone_name: StringName in [&"neck", &"head"]:
		var bone: int = skeleton.find_bone(bone_name)
		if bone < 0:
			continue
		var parent: Basis = skeleton.get_bone_global_pose(skeleton.get_bone_parent(bone)).basis.orthonormalized()
		var turn := Basis(Vector3.UP, yaw * 0.5)
		var local := Basis(skeleton.get_bone_pose_rotation(bone))
		skeleton.set_bone_pose_rotation(bone, (parent.inverse() * turn * parent * local).get_rotation_quaternion())
