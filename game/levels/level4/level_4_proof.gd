extends Node3D
## Proof driver for Level 4 (not shipped): instances the level, hides the HUD and screens, and draws the route
## as a line high above the geometry so a top-down shot shows it. Eye-level shots do not see it.

const LEVEL := preload("res://levels/level4/level_4.tscn")
const LINE_Y := 40.0
## The route is only drawn for a camera higher than this (the overview).
const ROUTE_VISIBLE_ABOVE_Y := 100.0

var _route := Node3D.new()


func _process(_delta: float) -> void:
	var cam: Camera3D = get_viewport().get_camera_3d()
	_route.visible = cam != null and cam.global_position.y > ROUTE_VISIBLE_ABOVE_Y


func _ready() -> void:
	add_child(_route)
	var level: Node3D = LEVEL.instantiate()
	add_child(level)
	for hidden: String in ["HUD", "DeathScreen", "LevelClearScreen"]:
		(level.get_node(hidden) as CanvasLayer).visible = false
	var env: Environment = (level.get_node("C4APerimeterTrench/WorldEnvironment") as WorldEnvironment).environment
	env.fog_enabled = false
	for door: Node in level.get_node("A2KillingYard/Arena").call(&"get_doors"):
		door.call(&"unlock", true)
	var points: Array[Vector3] = [(level.get_node("PlayerSpawn") as Node3D).global_position]
	_add_waypoints(level.get_node("C4APerimeterTrench"), points)
	var a1: Node3D = level.get_node("A1CheckpointRampart") as Node3D
	points.append(a1.to_global(Vector3(0, 0, 15)))
	points.append(a1.to_global(Vector3(0, 0, -17)))
	_add_waypoints(level.get_node("C4BArmoryGallery"), points)
	var a2: Node3D = level.get_node("A2KillingYard") as Node3D
	points.append(a2.to_global(Vector3(0, 0, 26)))
	points.append(a2.to_global(Vector3(0, 0, 8)))
	points.append(a2.to_global(Vector3(-6, 0, -14)))
	points.append(a2.to_global(Vector3(-6, 0, -40)))
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color.WHITE
	for i: int in range(points.size() - 1):
		var from := Vector3(points[i].x, LINE_Y, points[i].z)
		var to := Vector3(points[i + 1].x, LINE_Y, points[i + 1].z)
		if from.distance_to(to) < 0.1:
			continue
		var segment := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(1.4, 0.2, from.distance_to(to))
		segment.mesh = box
		segment.material_override = material
		segment.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_route.add_child(segment)
		segment.look_at_from_position((from + to) * 0.5, to, Vector3.UP)
	_add_label("1 TRENCH (spawn)", points[0] + Vector3(0, 0, -40))
	_add_label("2 RAMPART", a1.global_position)
	_add_label("3 GALLERY", (level.get_node("C4BArmoryGallery") as Node3D).to_global(Vector3(0, 0, -100)))
	_add_label("4 KILLING YARD", a2.global_position)
	_add_label("EXIT", (level.get_node("ExitRun/LevelExit") as Node3D).global_position)


func _add_waypoints(piece: Node, points: Array[Vector3]) -> void:
	points.append((piece.get_node("Start") as Node3D).global_position)
	for mark: Node in piece.get_node("PathWaypoints").get_children():
		points.append((mark as Node3D).global_position)
	points.append((piece.get_node("End") as Node3D).global_position)


func _add_label(text: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 96
	label.outline_size = 32
	label.pixel_size = 0.09
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.position = Vector3(at.x + 24.0, LINE_Y + 2.0, at.z)
	_route.add_child(label)
