extends Node3D
## Proof rig for #2155: walks Level 2 with the real player (camera, gun and HUD on), one picture per stop, then
## writes full frames to `proof_out/walk_<tag>/` and contact sheets to `proof_out/task-2155-walk-<tag>-<n>.png`.
## Run through `tools/shots/task-2155.json` (`walk_tag` there; optional `walk_only`: list of stop names, no sheets).

const LEVEL := "res://levels/level2/level_2.tscn"
const SPEC := "res://tools/shots/task-2155.json"
const CLAW := "res://enemies/jackal_claw/jackal_claw.tscn"
const SETTLE := 16
const COLS := 3
const ROWS := 4
const CELL := Vector2i(640, 360)

## name, feet (y is where to start looking for the floor), look-at point.
const STOPS: Array = [
	["r01_derrick_lip", Vector3(0, 3.5, 21), Vector3(0, 2.5, 0)],
	["r02_derrick_yard", Vector3(0, 0, 13), Vector3(0, 2.0, 0)],
	["r03_derrick_west", Vector3(-7, 0, 5), Vector3(-6, 1.2, -10)],
	["r04_derrick_nw", Vector3(-8, 0, -5), Vector3(0, 1.5, -16)],
	["r05_derrick_exit", Vector3(0, 0, -12), Vector3(0, 2.0, -26)],
	["r06_join1", Vector3(0, 0, -20), Vector3(0, 0.5, -40)],
	["r07_bazaar_alcove", Vector3(0, 0, -29), Vector3(0, -2.0, -50)],
	["r08_bazaar_ramp", Vector3(0, -3, -37), Vector3(0, -2.5, -55)],
	["r09_bazaar_south", Vector3(0, -4, -46), Vector3(0, -3.0, -62)],
	["r10_bazaar_mid", Vector3(0, -4, -55), Vector3(0, -3.0, -72)],
	["r11_bazaar_north", Vector3(0, -4, -64), Vector3(0, -3.0, -80)],
	["r12_bazaar_exit", Vector3(0, -4, -73), Vector3(0, -3.5, -90)],
	["r13_plaza_alcove", Vector3(0, -5.7, -84), Vector3(0, -7.5, -105)],
	["r14_plaza_south", Vector3(0, -9, -93), Vector3(0, -7.0, -110)],
	["r15_plaza_mid", Vector3(-5, -9, -101), Vector3(2, -7.5, -120)],
	["r16_plaza_north", Vector3(0, -9, -113), Vector3(8, -7.5, -126)],
	["r17_plaza_exit", Vector3(8, -9, -120), Vector3(8, -8.0, -140)],
	["r18_corridor", Vector3(8, -9, -131), Vector3(8, -7.8, -148)],
	["r19_gate", Vector3(8, -9, -139), Vector3(8, -7.8, -148)],
	["s01_derrick_look_w", Vector3(0, 0, 8), Vector3(-19, 2.0, 2)],
	["s02_derrick_look_e", Vector3(0, 0, 8), Vector3(19, 2.0, 2)],
	["s03_derrick_look_back", Vector3(0, 0, -8), Vector3(0, 3.0, 20)],
	["s04_bazaar_look_w", Vector3(2, -4, -50), Vector3(-12, -2.0, -54)],
	["s05_bazaar_look_e", Vector3(-2, -4, -50), Vector3(12, -2.0, -54)],
	["s06_bazaar_look_back", Vector3(0, -4, -62), Vector3(0, -2.0, -35)],
	["s07_plaza_look_w", Vector3(3, -9, -104), Vector3(-20, -7.0, -104)],
	["s08_plaza_look_e", Vector3(-3, -9, -104), Vector3(20, -7.0, -104)],
	["s09_plaza_look_back", Vector3(0, -9, -114), Vector3(0, -6.0, -90)],
	["s10_corridor_back", Vector3(8, -9, -141), Vector3(8, -8.0, -120)],
	["h01_jib1", Vector3(-3, 0, 4), Vector3(-9.5, 10.6, -5.5)],
	["h02_jib2", Vector3(3, 0, 4), Vector3(9.5, 10.6, -5.5)],
	["h03_bazaar_towers", Vector3(0, -3, -38), Vector3(8, 3.5, -34)],
	["h04_bazaar_perches", Vector3(0, -4, -48), Vector3(-8, 2.5, -55)],
	["h05_bazaar_south_perch", Vector3(0, -4, -63), Vector3(9, 1.9, -71)],
	["h06_plaza_centre", Vector3(0, -9, -95), Vector3(0, -2.0, -105)],
	["h07_plaza_nw", Vector3(-3, -9, -108), Vector3(-11.5, -3.2, -120)],
]
## Frozen Claws placed for the "can you see an enemy" check (feet).
const ENEMIES: Array[Vector3] = [
	Vector3(-2, 0, -2), Vector3(6, 0, -8), Vector3(2, -4.4, -58), Vector3(-4, -4.4, -68), Vector3(3, -9.2, -108),
	Vector3(-6, -9.2, -116),
]

var _level: Node = null
var _player: Node3D = null
var _cam: Camera3D = null
var _stops: Array = []
var _images: Array[Image] = []
var _tag := "before"
var _only: Array = []
var _index := -1
var _frames := 0
var _boot := 0


func _ready() -> void:
	# Popups that freeze the game (first sighting of an enemy, pause on lost focus) must not stop the walk.
	process_mode = Node.PROCESS_MODE_ALWAYS
	var spec: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SPEC))
	_tag = spec.get("walk_tag", _tag)
	_only = spec.get("walk_only", [])
	for stop: Array in STOPS:
		if _only.is_empty() or _only.has(stop[0]):
			_stops.append(stop)
	_level = (load(LEVEL) as PackedScene).instantiate()
	add_child(_level)
	_player = _level.get_node("Player") as Node3D
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	# The pause menu (lost focus) and the first-sighting card would both cover the HUD.
	var pause := _level.get_node_or_null("HUD/PauseMenu")
	if pause != null:
		pause.free()
	for popup: Node in get_tree().get_nodes_in_group(&"enemy_intro"):
		popup.free()
	_cam = _player.get_node("Camera") as Camera3D
	for door: Node in _level.find_children("*", "BlastShutter", true, false):
		door.call(&"unlock")
	var claw: PackedScene = load(CLAW)
	for at: Vector3 in ENEMIES:
		var enemy := claw.instantiate() as Node3D
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		add_child(enemy)
		enemy.global_position = at


func _process(_delta: float) -> void:
	_cam.make_current()
	get_tree().paused = false
	_boot += 1
	if _boot < 90:
		return
	if _index < 0:
		_next()
		return
	_frames += 1
	if _frames < SETTLE:
		return
	var img := get_viewport().get_texture().get_image()
	var dir := ProjectSettings.globalize_path("res://proof_out/walk_%s" % _tag)
	DirAccess.make_dir_recursive_absolute(dir)
	img.save_png("%s/%s.png" % [dir, _stops[_index][0]])
	_images.append(img)
	_next()


func _next() -> void:
	_index += 1
	_frames = 0
	if _index >= _stops.size():
		_sheets()
		get_tree().quit(0)
		set_process(false)
		return
	var stop: Array = _stops[_index]
	var feet: Vector3 = stop[1]
	var query := PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 2.0, feet + Vector3.DOWN * 8.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		feet = hit.position
	_player.global_position = feet
	var to: Vector3 = (stop[2] as Vector3) - (feet + Vector3.UP * _cam.position.y)
	_player.rotation = Vector3(0.0, atan2(-to.x, -to.z), 0.0)
	_cam.rotation = Vector3(atan2(to.y, Vector2(to.x, to.z).length()), 0.0, 0.0)
	print("[walk] %s feet=%s image_next" % [stop[0], feet])


func _sheets() -> void:
	if not _only.is_empty():
		return
	var per := COLS * ROWS
	for page in ceili(float(_images.size()) / per):
		var sheet := Image.create(CELL.x * COLS, CELL.y * ROWS, false, Image.FORMAT_RGB8)
		for i in mini(per, _images.size() - page * per):
			var small := _images[page * per + i].duplicate() as Image
			small.convert(Image.FORMAT_RGB8)
			small.resize(CELL.x, CELL.y, Image.INTERPOLATE_LANCZOS)
			sheet.blit_rect(small, Rect2i(Vector2i.ZERO, CELL), Vector2i((i % COLS) * CELL.x, (i / COLS) * CELL.y))
		sheet.save_png(ProjectSettings.globalize_path("res://proof_out/task-2155-walk-%s-%d.png" % [_tag, page + 1]))
