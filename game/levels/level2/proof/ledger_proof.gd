extends Node3D
## Proof scene for #662. From a high camera: an orthographic map of Level 2 with the 12 marked props numbered,
## the 5 Remnants (R) and the two Secrets marked. Near the ground: the level as played. The shot taken from
## `OPEN_VIEW_X` opens the padlock pocket; the shot from `HOOK_VIEW_X` hooks the dead hook.

const OPEN_VIEW_X := 8.4
const HOOK_VIEW_X := -0.7
const MAP_HEIGHT := 60.0
const MAP_SIZE := 72.0

var _level: Node3D
var _markers: Node3D
var _open: Node
var _tool: Node
var _hooked: bool = false


func _ready() -> void:
	_level = (load("res://levels/level2/level_2.tscn") as PackedScene).instantiate()
	add_child(_level)
	_level.get_node("HUD").queue_free()
	_level.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	_open = _level.get_node("Ledger/Secrets/OpenSecret")
	_tool = _level.get_node("Ledger/Secrets/ToolSecret")
	_markers = Node3D.new()
	add_child(_markers)
	var number: int = 0
	var props: Array = _level.get_tree().get_nodes_in_group(&"marked_prop")
	props.sort_custom(func(a: Node, b: Node) -> bool: return String(a.prop_id) < String(b.prop_id))
	for prop: Node3D in props:
		number += 1
		var nudge := Vector3(0, 0, 4.0 if prop.prop_id == &"l2_m12" else -4.0) if prop.get_parent().name == &"OpenSecret" else Vector3.ZERO
		_mark(str(number), prop.global_position + nudge, Color(1.0, 0.1, 0.8))
	for rem: Node3D in _level.find_child("Remnants", true, false).get_children():
		_mark("R", rem.global_position, Color(0.1, 0.6, 1.0))
	_mark("R", _tool.get_node("PocketRemnant").global_position + Vector3(0, 0, 4.0), Color(0.1, 0.6, 1.0))
	_mark("SECRET OPEN", (_open as Node3D).global_position + Vector3(9, 0, 0), Color(1.0, 0.5, 0.0))
	_mark("SECRET GRAPPLE", (_tool as Node3D).global_position + Vector3(9, 0, 0), Color(0.1, 0.9, 0.3))


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var map: bool = cam.global_position.y > MAP_HEIGHT
	_markers.visible = map
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL if map else Camera3D.PROJECTION_PERSPECTIVE
	if map:
		cam.size = MAP_SIZE
		cam.far = 600.0
	elif is_equal_approx(cam.global_position.x, OPEN_VIEW_X):
		_open.call(&"open")
	elif is_equal_approx(cam.global_position.x, HOOK_VIEW_X) and not _hooked:
		_hooked = true
		_tool.call(&"open")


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
