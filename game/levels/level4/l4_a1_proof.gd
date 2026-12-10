extends Node3D
## Proof scene (#449): the Checkpoint Rampart with the Wave 2 line-up staged: the Herald on the
## watch-bridge with its cables out to 3 Claws below. AI is off so stills are stable.

const RampartScene := preload("res://levels/level4/l4_a1_checkpoint_rampart.tscn")
const HeraldScene := preload("res://enemies/herald/herald.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")

var _herald: Node3D


func _ready() -> void:
	var rampart: Node = RampartScene.instantiate()
	add_child(rampart)
	for n: String in ["Player", "HUD"]:
		var node: Node = rampart.get_node_or_null(n)
		if node != null:
			rampart.remove_child(node)
			node.free()
	_herald = HeraldScene.instantiate()
	_herald.set("ai_enabled", false)
	_herald.set("apply_gravity", false)
	_herald.position = Vector3(0.5, 6.05, -0.2)
	_herald.rotation.y = PI
	rampart.add_child(_herald)
	var spots: Array[Vector3] = [Vector3(-4.0, 0.0, 6.0), Vector3(2.5, 0.0, 8.0), Vector3(5.5, 0.0, 3.5)]
	for p: Vector3 in spots:
		var claw: Node3D = ClawScene.instantiate()
		claw.set("ai_enabled", false)
		claw.set("apply_gravity", false)
		claw.position = p
		claw.rotation.y = PI
		rampart.add_child(claw)
	await get_tree().process_frame
	await get_tree().process_frame
	_herald.call(&"refresh_cables_now")
