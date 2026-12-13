extends Node3D
## #728 proof: in the greybox test arena, a pull from below onto a ledge whose lip is 0.6 m above the
## hook. First with the mantle switched off (the snag), then with it on. Seen from the side.

const HOOK := Vector3(0.0, 6.0, 4.05)
const START := Vector3(0.0, 0.0, 16.0)
const LIP_M := 0.6

var _player: Player
var _grapple: Node
var _point: Node3D
var _label: Label
var _frame: int = 0


func _ready() -> void:
	add_child((load("res://levels/test/test_arena.tscn") as PackedScene).instantiate())
	_add_ledge()
	_point = (load("res://levels/props/grapple_point.tscn") as PackedScene).instantiate() as Node3D
	_point.position = HOOK
	add_child(_point)
	_player = (load("res://player/player.tscn") as PackedScene).instantiate() as Player
	_player.position = START
	add_child(_player)
	_grapple = _player.get_node(^"Abilities/Grapple")
	_add_body_marker()

	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(12.0, 8.0, 6.0)
	cam.look_at(Vector3(0.0, 5.0, 5.0))
	cam.current = true

	var layer := CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(24.0, 18.0)
	_label.add_theme_font_size_override(&"font_size", 40)
	_label.add_theme_color_override(&"font_outline_color", Color.BLACK)
	_label.add_theme_constant_override(&"outline_size", 10)
	layer.add_child(_label)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 2:
		Tune.data.grapple_mantle_min_progress = 2.0 # never mantle
		_label.text = "Mantle OFF: the lip snags the pull"
		_aim()
	elif _frame == 30:
		_grapple.call(&"try_grapple")
	elif _frame == 140:
		Tune.data.grapple_mantle_min_progress = 0.7
		_label.text = "Mantle ON: lifted up and over"
		_player.global_position = START
		_player.velocity = Vector3.ZERO
		_grapple.call(&"reset")
		_aim()
	elif _frame == 170:
		_grapple.call(&"try_grapple")


func _aim() -> void:
	var camera := _player.get_node(^"Camera") as Camera3D
	var to: Vector3 = (HOOK - (START + camera.position)).normalized()
	_player.rotation.y = atan2(-to.x, -to.z)
	camera.rotation.x = asin(clampf(to.y, -1.0, 1.0))


func _add_ledge() -> void:
	var top: float = HOOK.y + LIP_M
	var size := Vector3(5.0, top, 16.0)
	var body := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.4, 0.36)
	box.material = mat
	mesh.mesh = box
	body.add_child(mesh)
	body.position = Vector3(0.0, top * 0.5, 4.0 - size.z * 0.5)
	add_child(body)


## The first-person player has no body to see from the side, so give the proof one.
func _add_body_marker() -> void:
	var mesh := MeshInstance3D.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.35, 0.15)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	capsule.material = mat
	mesh.mesh = capsule
	mesh.position = Vector3(0.0, 0.9, 0.0)
	_player.add_child(mesh)
