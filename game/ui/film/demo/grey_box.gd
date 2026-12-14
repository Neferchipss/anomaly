extends Node3D
## A grey-box set for the film demo: floor, a few blocks, one hard sun.

## x, z, width, height of each block.
@export var blocks: Array[Vector4] = []


func _ready() -> void:
	var grey := StandardMaterial3D.new()
	grey.albedo_color = Color(0.55, 0.55, 0.55)
	_box(Vector3(0, -0.25, 0), Vector3(40, 0.5, 40), grey)
	for block: Vector4 in blocks:
		_box(Vector3(block.x, block.w * 0.5, block.y), Vector3(block.z, block.w, block.z), grey)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-35, 50, 0)
	sun.shadow_enabled = true
	add_child(sun)


func _box(at: Vector3, size: Vector3, material: Material) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var box := MeshInstance3D.new()
	box.mesh = mesh
	box.position = at
	add_child(box)
