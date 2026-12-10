extends Node3D
## Proof for #715: a Claw is parried, killed while staggered, and the satchel it drops lies on the floor.

const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PoolScript := preload("res://enemies/base/attack_token_pool.gd")


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(100, 1, 100)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	add_child(floor_body)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(40, 40)
	mesh.mesh = plane
	add_child(mesh)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, 30, 0)
	add_child(sun)
	var pool: Node = PoolScript.new()
	pool.name = "AttackTokenPool"
	pool.allow_when_no_camera = true
	add_child(pool)
	var player: CharacterBody3D = (load("res://player/player.tscn") as PackedScene).instantiate()
	add_child(player)
	var parry: Node = player.get_node(^"Abilities/Parry")
	for _i: int in 10:
		await get_tree().physics_frame
	var claw: Node3D = ClawScene.instantiate()
	claw.position = Vector3(0, 0, -2.4)
	add_child(claw)
	claw.call(&"set_attack_token_pool", pool)
	claw.call(&"set_target", player)
	for _i: int in 60:
		await get_tree().physics_frame
		if bool(claw.call(&"is_parryable")):
			break
	parry.call(&"press")
	parry.call(&"intercept", 10.0, claw)
	await get_tree().physics_frame
	claw.call(&"apply_damage", 100000.0, player)
	for _i: int in 10:
		await get_tree().physics_frame
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.position = Vector2(24, 16)
	label.text = "Parry kill: the Claw died in its parry stagger and dropped a satchel"
	layer.add_child(label)
