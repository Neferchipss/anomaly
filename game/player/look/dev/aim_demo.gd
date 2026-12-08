extends Node3D
## Dev only: two stand-in enemies with a weakpoint each and the aim assist overlay.
## Play it with a gamepad or the mouse. `-- --autoplay` is not needed: the proof shots
## (`tools/shots/task-178.json`) hold an unused action to pick one of three fixed poses.

const FakeHurtbox := preload("res://player/look/dev/fake_hurtbox.gd")
const ControllerLookScript := preload("res://player/look/controller_look.gd")
const Overlay := preload("res://player/look/dev/aim_overlay.gd")
const ENEMY_AT := Vector3(0.0, 0.0, -8.0)
const HEAD_HEIGHT := 2.05
## action -> [yaw deg, pitch deg, gamepad]
const POSES: Dictionary = {
	&"dash": [0.0, -3.0, true], # on the body
	&"parry": [4.0, 1.5, true], # beside the head, head inside the cone
	&"grapple": [0.0, -3.0, false], # on the body, with the mouse
}

var _pose: Array = []

@onready var _player: Player = $Player
@onready var _camera: Camera3D = $Player/Camera
@onready var _look: ControllerLookScript = $Player/Look


func _ready() -> void:
	_add_solid(self, StaticBody3D.new(), _box(Vector3(30.0, 0.2, 30.0)), Vector3(0.0, -0.1, 0.0), Color(0.3, 0.28, 0.27))
	for at: Vector3 in [ENEMY_AT, ENEMY_AT + Vector3(-5.0, 0.0, -3.0)]:
		_add_enemy(at)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50.0, 30.0, 0.0)
	add_child(sun)
	var layer := CanvasLayer.new()
	var overlay := Overlay.new()
	overlay.look = _look
	overlay.camera = _camera
	layer.add_child(overlay)
	add_child(layer)


func _process(_delta: float) -> void:
	for action: StringName in POSES:
		if Input.is_action_pressed(action):
			_pose = POSES[action]
	if _pose.is_empty():
		return
	# a proof pose: held still, from the player's eyes
	_camera.make_current()
	_player.rotation_degrees.y = _pose[0]
	_camera.rotation_degrees.x = _pose[1]
	_look.using_gamepad = _pose[2]


func _add_enemy(at: Vector3) -> void:
	var body := FakeHurtbox.new()
	var capsule := CapsuleMesh.new()
	capsule.radius = 0.4
	capsule.height = 1.7
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.7
	_add_solid(self, body, [capsule, shape], at + Vector3(0.0, 0.85, 0.0), Color(0.55, 0.16, 0.12))
	var head := FakeHurtbox.new()
	head.is_weakpoint = true
	var ball := SphereMesh.new()
	ball.radius = 0.2
	ball.height = 0.4
	var sphere := SphereShape3D.new()
	sphere.radius = 0.2
	_add_solid(self, head, [ball, sphere], at + Vector3(0.0, HEAD_HEIGHT, 0.0), Color(1.0, 0.698, 0.122))


func _box(size: Vector3) -> Array:
	var mesh := BoxMesh.new()
	mesh.size = size
	var shape := BoxShape3D.new()
	shape.size = size
	return [mesh, shape]


## `form` is [mesh, shape].
func _add_solid(parent: Node, body: StaticBody3D, form: Array, at: Vector3, color: Color) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = form[1]
	body.add_child(collision)
	var mesh := MeshInstance3D.new()
	mesh.mesh = form[0]
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	mesh.material_override = material
	body.add_child(mesh)
	body.position = at
	parent.add_child(body)
