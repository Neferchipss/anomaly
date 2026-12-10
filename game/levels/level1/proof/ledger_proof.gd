extends Node3D
## Proof scene for #630. From a high camera: an orthographic map with the 12 marked props numbered and the Secret
## marked (roofs hidden). Near the ground: the level as played. The shot taken from `OPEN_VIEW_X` opens the pocket.

const OPEN_VIEW_X := -3.4
const MAP_HEIGHT := 60.0
const MAP_SIZE := 56.0

var _level: Node3D
var _pocket: Node
var _markers: Node3D
var _roofs: Array[Node3D] = []


func _ready() -> void:
	_level = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate()
	add_child(_level)
	_level.get_node("HUD").queue_free()
	_level.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	_pocket = _level.get_node("Ledger/Secret/Pocket")
	_markers = Node3D.new()
	add_child(_markers)
	var number: int = 0
	for prop: Node3D in _level.get_node("Ledger/Props").get_children():
		number += 1
		# the two pocket props sit 1.7 m apart: pull their numbers apart so both read
		var nudge := Vector3.ZERO
		if prop.name == &"PocketCrate":
			nudge.z = 3.0
		elif prop.name == &"PocketJar":
			nudge.z = -4.0
		_mark(str(number), prop.global_position + nudge, Color(1.0, 0.1, 0.8))
	_mark("SECRET", (_pocket as Node3D).global_position + Vector3(7, 0, 0), Color(0.1, 0.3, 1.0))
	for n: Node in _level.find_children("*", "Node3D", true, false):
		var id: String = String(n.name)
		if id.contains("Ceiling") or id.contains("Roof") or id.contains("Overhang"):
			_roofs.append(n as Node3D)


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var map: bool = cam.global_position.y > MAP_HEIGHT
	_markers.visible = map
	for roof: Node3D in _roofs:
		roof.visible = not map
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL if map else Camera3D.PROJECTION_PERSPECTIVE
	if map:
		cam.size = MAP_SIZE
		cam.far = 600.0
	if is_equal_approx(cam.global_position.x, OPEN_VIEW_X):
		_pocket.call(&"open")


func _mark(text: String, at: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.shaded = false
	label.font_size = 96
	label.pixel_size = 0.05
	label.outline_size = 40
	label.modulate = color
	label.outline_modulate = Color.WHITE
	label.position = Vector3(at.x, 30.0, at.z)
	_markers.add_child(label)
