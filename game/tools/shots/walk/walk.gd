extends Node
## The reveal walk of Level 4 (#2157): the real player is moved along the real route, one 1920x1080 frame
## with the HUD every ~9 m, plus looks up at the hooks and into the fights. Not shipped.
##   godot --path game --rendering-driver vulkan res://tools/shots/walk/walk.tscn -- --tag=before [--only=12,13]

const LEVEL := preload("res://levels/level4/level_4.tscn")
const STEP_M := 9.0
const LOOK_AHEAD_M := 12.0
const SETTLE := 8
## Frames to wait after entering a fight, so the wave is out of its chutes.
const FIGHT_SETTLE := 150

## Feet route, level space: the pieces' PathWaypoints, then the arenas and the exit run.
const ROUTE: Array[Vector3] = [
	Vector3(0, 0, -1), Vector3(0, 0, -14), Vector3(0, 3.84, -44), Vector3(-6, 3.84, -70), Vector3(4, 3.84, -96),
	Vector3(0, 1.28, -116), Vector3(0, 1.28, -150), Vector3(-4, 1.28, -172), Vector3(0, 3.84, -200),
	Vector3(0, 3.84, -228), Vector3(0, 0.34, -236), Vector3(0, 0.34, -248), Vector3(3, 0.34, -262),
	Vector3(0, 0.34, -277), Vector3(-9, 0.34, -301), Vector3(9, 0.34, -323), Vector3(10, 4.18, -377),
	Vector3(10, 4.18, -389), Vector3(-4, 8.02, -409), Vector3(-9, 8.02, -453), Vector3(-13, 8.02, -455),
	Vector3(-32, 0.34, -455), Vector3(-45, -3.16, -455), Vector3(-60, -3.16, -455), Vector3(-75, -3.16, -452),
	Vector3(-86, -3.16, -449), Vector3(-101, -3.16, -449),
]
## Extra looks: [name, feet, look target].
const LOOKS: Array = [
	["rim_wreck", Vector3(-6, 3.84, -70), Vector3(0, 30, -250)],
	["rim_west", Vector3(0, 3.84, -82), Vector3(-16, 4, -76)],
	["rim_east", Vector3(0, 3.84, -82), Vector3(16, 4, -76)],
	["trench_west", Vector3(3, 1.28, -135), Vector3(-16, 4, -140)],
	["trench_east", Vector3(-3, 1.28, -135), Vector3(16, 4, -140)],
	["gate_up", Vector3(0, 3.84, -215), Vector3(0, 12, -232)],
	["a1_hook_bridge", Vector3(0, 0.34, -241), Vector3(-3.5, 6.76, -251)],
	["a1_west", Vector3(0, 0.34, -247), Vector3(-16, 3, -256)],
	["a1_hook_roofs", Vector3(0, 0.34, -262), Vector3(9.8, 6.44, -257.6)],
	["a1_back", Vector3(0, 0.34, -265), Vector3(0, 3, -240)],
	["hall_west", Vector3(4, 0.34, -300), Vector3(-16, 3, -305)],
	["hall_east", Vector3(-4, 0.34, -320), Vector3(16, 3, -318)],
	["hall_up", Vector3(0, 0.34, -340), Vector3(0, 12, -370)],
	["deck_yard", Vector3(-9, 8.02, -430), Vector3(-60, 0, -450)],
	["deck_east", Vector3(-9, 8.02, -440), Vector3(16, 9, -435)],
	["yard_hook_gantry", Vector3(-45, -3.16, -455), Vector3(-63.1, 4.34, -445)],
	["yard_hook_west", Vector3(-63, -3.16, -446), Vector3(-78.1, 3.84, -434)],
	["yard_hook_north", Vector3(-63, -3.16, -458), Vector3(-81.6, 3.34, -467.5)],
	["yard_south", Vector3(-60, -3.16, -455), Vector3(-60, 2, -425)],
	["yard_northwall", Vector3(-60, -3.16, -455), Vector3(-60, 2, -490)],
	["yard_back", Vector3(-70, -3.16, -455), Vector3(-35, 4, -455)],
	["annex", Vector3(-63, -3.16, -470), Vector3(-63, -1, -495)],
]

var _level: Node3D
var _player: CharacterBody3D
var _camera: Camera3D
var _shots: Array = []
var _index := 0
var _wait := 60
var _set := false
var _tag := "before"
var _only: PackedStringArray = []
var _fought: Dictionary = {}


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tag="):
			_tag = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7).split(",")
	get_window().size = Vector2i(1920, 1080)
	Engine.max_fps = 30
	_level = LEVEL.instantiate()
	# the game pauses itself when the window loses focus: the walk carries on and unpauses
	process_mode = Node.PROCESS_MODE_ALWAYS
	_level.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(_level)
	_player = _level.get_node(^"Player") as CharacterBody3D
	_camera = _player.get_node(^"Camera") as Camera3D
	_player.set_physics_process(false)
	_build_shots()


func _build_shots() -> void:
	var along: float = 0.0
	var total: float = 0.0
	for i: int in range(ROUTE.size() - 1):
		total += ROUTE[i].distance_to(ROUTE[i + 1])
	var n: int = 0
	while along < total - 3.0:
		var feet: Vector3 = _at(along)
		var target: Vector3 = _at(along + LOOK_AHEAD_M) + Vector3(0, 1.6, 0)
		_shots.append(["%02d" % n, feet, target])
		along += STEP_M
		n += 1
	for look: Array in LOOKS:
		_shots.append([look[0], look[1], look[2]])
	if not _only.is_empty():
		_shots = _shots.filter(func(s: Array) -> bool: return _only.has(String(s[0])))


func _at(distance: float) -> Vector3:
	var left: float = distance
	for i: int in range(ROUTE.size() - 1):
		var length: float = ROUTE[i].distance_to(ROUTE[i + 1])
		if left <= length:
			return ROUTE[i].lerp(ROUTE[i + 1], left / length)
		left -= length
	var last: Vector3 = ROUTE[ROUTE.size() - 1]
	return last + (last - ROUTE[ROUTE.size() - 2]).normalized() * left


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		get_tree().paused = false
		for menu: Node in get_tree().root.find_children("PauseMenu*", "CanvasLayer", true, false):
			(menu as CanvasLayer).visible = false
	var health: Node = _player.get_node(^"Health")
	health.set(&"health", 100.0)
	if _wait > 0:
		_wait -= 1
		return
	if _index >= _shots.size():
		print("walk: %d shots saved" % _shots.size())
		get_tree().quit()
		return
	var shot: Array = _shots[_index]
	if not _set:
		_place(shot[1], shot[2])
		var z: float = (shot[1] as Vector3).z
		var x: float = (shot[1] as Vector3).x
		var fight := ""
		if z < -238.0 and z > -276.0:
			fight = "a1"
		elif x < -42.0:
			fight = "a2"
		_wait = SETTLE
		if fight != "" and not _fought.has(fight):
			_fought[fight] = true
			_wait = FIGHT_SETTLE
		_set = true
		return
	var image: Image = get_viewport().get_texture().get_image()
	var path: String = ProjectSettings.globalize_path("res://proof_out/walk/%s_%s.png" % [_tag, shot[0]])
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	image.save_png(path)
	_index += 1
	_set = false


func _place(feet: Vector3, target: Vector3) -> void:
	var space := _player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(feet + Vector3(0, 1.8, 0), feet + Vector3(0, -6, 0))
	query.exclude = [_player.get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	if not hit.is_empty():
		feet.y = (hit["position"] as Vector3).y
	_player.global_position = feet + Vector3(0, 0.05, 0)
	_player.velocity = Vector3.ZERO
	var dir: Vector3 = target - (feet + Vector3(0, _camera.position.y, 0))
	_player.rotation.y = atan2(-dir.x, -dir.z)
	_camera.rotation = Vector3(atan2(dir.y, Vector2(dir.x, dir.z).length()), 0, 0)
