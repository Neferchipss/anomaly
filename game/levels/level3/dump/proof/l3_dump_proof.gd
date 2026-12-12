extends Node3D
## Proof driver for `tools/shots/task-1126.json`: the screenshot rig only moves a camera, so this plays the
## Dump to match whichever shot the camera is on (door -> mid-smash -> clean run).

const LEVEL := preload("res://levels/level3/level_3.tscn")

var _level: Node3D
var _stage: int = 0
var _frames: int = 0


func _ready() -> void:
	Ledger.autosave = false
	BadIdeas.autosave = false
	Ledger._levels = {}
	_level = LEVEL.instantiate()
	add_child(_level)
	var player := _level.get_node(^"Player") as Node3D
	player.visible = false
	player.set_physics_process(false)
	(_level.get_node(^"HUD") as CanvasLayer).visible = false


func _physics_process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null or camera.get_parent() == null or camera.get_parent().name == "Player":
		return
	var at: Vector3 = camera.global_position
	var stage: int = 0
	if absf(at.z + 202.0) < 0.5:
		stage = 1
	elif absf(at.z + 212.0) < 0.5:
		stage = 2
	elif absf(at.z + 211.2) < 0.5:
		stage = 3
	if stage != _stage:
		_stage = stage
		_frames = 0
	_frames += 1
	var player := _level.get_node(^"Player") as Node3D
	var dump := _level.get_node(^"Dump") as L3Dump
	if _stage == 1:
		player.global_position = Vector3(5.5, 0.1, -213.0)
	elif _stage >= 2:
		player.global_position = Vector3(9.5, 0.1, -224.0)
	if _stage == 2 and _frames == 10:
		dump.step(23.0)
	# break a handful just before the frame is taken, so the debris is still in the air
	if _stage == 2 and (_frames == 12 or _frames == 28):
		var props: Array = dump.get_node(^"Room/Props").get_children().filter(
				func(n: Node) -> bool: return n is Breakable and not n.is_broken)
		for i: int in props.size():
			if i % 3 == 0:
				props[i].apply_damage(100.0, null)
	if _stage == 3 and _frames == 2:
		for prop: Node in dump.get_node(^"Room/Props").get_children():
			if prop is Breakable:
				prop.apply_damage(100.0, null)
