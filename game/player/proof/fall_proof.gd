extends Node3D
## Proof capture only (#610): the player steps off a small platform and falls to the death screen.

const PLAYER := preload("res://player/player.tscn")

var _player: Player


func _ready() -> void:
	var parent_node: Node = get_parent()
	if parent_node != null and parent_node.name == "ScreenshotRig":
		parent_node.process_mode = Node.PROCESS_MODE_ALWAYS
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(10, 1, 10)
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = box.size
	mesh.mesh = bm
	body.add_child(mesh)
	body.position.y = -0.5
	add_child(body)
	_player = PLAYER.instantiate()
	add_child(_player)
	_walk_off.call_deferred()


func _walk_off() -> void:
	await get_tree().create_timer(1.0).timeout
	_player.global_position = Vector3(5.6, 0.2, 0.0)  # just past the platform edge
