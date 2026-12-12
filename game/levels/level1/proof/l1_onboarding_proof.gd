extends Node3D
## Proof scene for #1508: the onboarding piece with the dummies shot and the drums up;
## the drums break when the camera moves on to the Claw shot, so the Claw beat is on screen.

func _ready() -> void:
	var piece: Node3D = (load("res://levels/level1/l1_onboarding.tscn") as PackedScene).instantiate() as Node3D
	add_child(piece)
	await get_tree().physics_frame
	for t: Node in piece.get_node("Targets/Shoot").get_children():
		t.call(&"apply_damage", 10.0, piece)
	while get_viewport().get_camera_3d().global_position.z > -88.0:
		await get_tree().process_frame
	for t: Node in piece.get_node("Targets/Reload").get_children():
		t.call(&"apply_damage", 10.0, piece)
