extends Node3D
## Proof scene for #1508: the onboarding piece with every target already shot, so the Claw beat is on screen.

func _ready() -> void:
	var piece: Node3D = (load("res://levels/level1/l1_onboarding.tscn") as PackedScene).instantiate() as Node3D
	add_child(piece)
	await get_tree().physics_frame
	for group_name: String in ["Shoot", "Reload"]:
		for t: Node in piece.get_node("Targets/" + group_name).get_children():
			t.call(&"apply_damage", 10.0, piece)
