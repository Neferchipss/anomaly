extends Node3D
## #729 proof: in the greybox test arena, jump is tapped right after the grapple fires and the
## player lets go at the early release minimum. Seen from the side, at a quarter speed.

const HOOK := Vector3(0.0, 7.0, -4.0)
const START := Vector3(0.0, 0.0, 16.0)
const SLOW := 0.25
const FIRE_FRAME := 20
const PRESS_AT_S := 0.05

var _player: Player
var _grapple: Node
var _label: Label
var _frame: int = 0
var _pressed: bool = false
var _released: bool = false


func _ready() -> void:
	add_child((load("res://levels/test/test_arena.tscn") as PackedScene).instantiate())
	var point := (load("res://levels/props/grapple_point.tscn") as PackedScene).instantiate() as Node3D
	point.position = HOOK
	add_child(point)
	_player = (load("res://player/player.tscn") as PackedScene).instantiate() as Player
	_player.position = START
	add_child(_player)
	_grapple = _player.get_node(^"Abilities/Grapple")
	_add_body_marker()

	var cam := Camera3D.new()
	add_child(cam)
	cam.position = Vector3(16.0, 7.0, 6.0)
	cam.look_at(Vector3(0.0, 4.5, 4.0))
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
	Engine.time_scale = SLOW


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 2:
		var camera := _player.get_node(^"Camera") as Camera3D
		var to: Vector3 = (HOOK - (START + camera.position)).normalized()
		_player.rotation.y = atan2(-to.x, -to.z)
		camera.rotation.x = asin(clampf(to.y, -1.0, 1.0))
		_label.text = "Quarter speed"
	elif _frame == FIRE_FRAME:
		_grapple.call(&"try_grapple")
		_label.text = "Grapple fired"
	elif _grapple.call(&"is_pulling"):
		var elapsed: float = _grapple.get(&"_pull_elapsed")
		if not _pressed and elapsed >= PRESS_AT_S - 0.001:
			_pressed = true
			Input.action_press(&"jump")
			_label.text = "Jump pressed at %.2f s (release allowed at %.2f s)" % [
					elapsed, Tune.data.grapple_early_release_min_s]
		elif _pressed:
			Input.action_release(&"jump")
	elif _pressed and not _released:
		_released = true
		Input.action_release(&"jump")
		_label.text = "Jump pressed at %.2f s, let go at %.2f s" % [
				PRESS_AT_S, _grapple.get(&"_pull_elapsed")]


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
