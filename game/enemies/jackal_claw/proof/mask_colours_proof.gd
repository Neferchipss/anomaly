extends Node3D
## Proof scene (#926): one Claw facing the camera in the Dry Cistern's lighting, for the 5 m and
## 20 m mask readability shots (crimson crown, teal plate, amber eyes and seams).

const CisternScene := preload("res://levels/level1/l1_a1_dry_cistern.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")


func _ready() -> void:
	var level: Node = CisternScene.instantiate()
	for node_name: String in ["Player", "HUD"]:
		var node: Node = level.get_node(node_name)
		level.remove_child(node)
		node.free()
	add_child(level)
	var claw: Node3D = ClawScene.instantiate()
	claw.set("ai_enabled", false)
	claw.position = Vector3(0.0, 0.05, -12.0)
	claw.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	add_child(claw)
