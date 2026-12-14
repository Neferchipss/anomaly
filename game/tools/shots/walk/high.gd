extends Node
## Temporary: lists the arenas' wall and floor materials.


func _ready() -> void:
	var lv: Node3D = load("res://levels/level4/level_4.tscn").instantiate()
	add_child(lv)
	for piece: String in ["A1CheckpointRampart", "A2KillingYard"]:
		for n: Node in lv.get_node(piece).find_children("*", "MeshInstance3D", true, false):
			var mi := n as MeshInstance3D
			if not str(lv.get_path_to(mi)).contains("Baked") or mi.mesh == null:
				continue
			var m: Material = mi.get_active_material(0)
			print(lv.get_path_to(mi), " ", m.get_class(), " ", m.resource_path.get_file(), " ", (m as ShaderMaterial).shader.resource_path.get_file() if m is ShaderMaterial else "")
	get_tree().quit()
