extends Node3D
## Proof scene for #1076. From a high camera: an orthographic map of Level 1 with the 5 Remnants and both Secrets
## marked (roofs hidden). Near the ground: the grapple pocket shut with its dead hook, seen from the main route,
## then open (debug grapple unlock) with the Contraband and the Remnant inside. The shot taken from `OPEN_VIEW_X`
## owns the grapple, hooks the dead hook and so opens the pocket.

const OPEN_VIEW_X := 5.6
const MAP_HEIGHT := 60.0
const MAP_SIZE := 60.0

var _level: Node3D
var _pocket: SecretPocket
var _markers: Node3D
var _roofs: Array[Node3D] = []
var _opened: bool = false


func _ready() -> void:
	_level = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate()
	add_child(_level)
	_level.get_node("HUD").queue_free()
	_level.get_node("Player").process_mode = Node.PROCESS_MODE_DISABLED
	_pocket = _level.find_child("ToolPocket", true, false) as SecretPocket
	_markers = Node3D.new()
	add_child(_markers)
	var number: int = 0
	for r: Node3D in _level.get_node("Ledger/Remnants").get_children():
		number += 1
		_mark("R%d %s" % [number, String((r as RemnantPickup).remnant_id).trim_prefix("l1_").substr(0, 8)], r.global_position,
				Color(1.0, 0.1, 0.8), Vector3(0, 0, 0))
	_mark("R5 radio_battery (in S2)", _pocket.global_position, Color(1.0, 0.1, 0.8), Vector3(-8, 0, 20))
	_mark("S2 grapple pocket", _pocket.global_position, Color(0.1, 0.3, 1.0), Vector3(-17, 0, 20))
	_mark("S1 padlock", (_level.get_node("Ledger/Secret/Pocket") as Node3D).global_position, Color(0.1, 0.3, 1.0),
			Vector3(0, 0, 0))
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
	if not _opened and is_equal_approx(cam.global_position.x, OPEN_VIEW_X):
		_opened = true
		_level.get_node("Player/ToolUnlocks").call(&"unlock", &"grapple")
		Events.grapple_started.emit(_pocket.get_node("DeadHook"))


func _mark(text: String, at: Vector3, color: Color, nudge: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.shaded = false
	label.font_size = 96
	label.pixel_size = 0.04
	label.outline_size = 40
	label.modulate = color
	label.outline_modulate = Color.WHITE
	label.position = Vector3(at.x, 30.0, at.z) + nudge
	_markers.add_child(label)
