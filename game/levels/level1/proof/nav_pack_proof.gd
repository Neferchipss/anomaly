extends Node3D
## Proof clip for #800: five Claws start behind the Windmill Basin's north-west pier and go round it to reach the
## white stand-in on the other side.

const ARENA := preload("res://levels/level1/l1_a2_windmill_basin.tscn")
const CLAW := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PIER := Vector3(-6.2, 0.0, -6.8)


func _ready() -> void:
	var arena: Node3D = ARENA.instantiate() as Node3D
	var player: Node = arena.get_node_or_null(^"Player")
	if player != null:
		arena.remove_child(player)
		player.free()
	add_child(arena)

	var dummy := CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.4
	capsule.height = 1.8
	shape.shape = capsule
	shape.position.y = 0.9
	dummy.add_child(shape)
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.4
	mesh.height = 1.8
	var white := StandardMaterial3D.new()
	white.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material = white
	body.mesh = mesh
	body.position.y = 0.9
	dummy.add_child(body)
	dummy.collision_layer = 2
	dummy.add_to_group(&"player")
	add_child(dummy)
	dummy.global_position = PIER + Vector3(0.0, 0.1, 4.0)

	var camera := Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(PIER + Vector3(3.0, 12.0, 7.0), PIER + Vector3(0.0, 0.0, -0.5))
	camera.current = true

	for i: int in 4:
		await get_tree().physics_frame
	for x: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		var claw: CharacterBody3D = CLAW.instantiate() as CharacterBody3D
		add_child(claw)
		claw.global_position = PIER + Vector3(x * 1.6, 0.1, -3.5 - absf(x))
		claw.call(&"set_target", dummy)
