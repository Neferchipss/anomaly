extends Node3D
## Proof scene (#484): the rebuilt Jackal Pouncer next to the team-sculpt Claw in the Crusher Pit, at rest
## (AI off), facing the camera. Used by game/tools/shots/task-484.json; not part of the game.

const PitScene := preload("res://levels/level2/l2_a1_crusher_pit.tscn")
const ClawScene := preload("res://enemies/jackal_claw/jackal_claw.tscn")
const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")

var _visuals: Array[Node] = []


func _ready() -> void:
	var level: Node = PitScene.instantiate()
	for node_name: String in ["Player", "HUD"]:
		var node: Node = level.get_node_or_null(node_name)
		if node != null:
			level.remove_child(node)
			node.free()
	add_child(level)
	for entry: Array in [[ClawScene, -1.3], [PouncerScene, 1.3]]:
		var enemy: Node3D = (entry[0] as PackedScene).instantiate()
		enemy.set("ai_enabled", false)
		enemy.position = Vector3(entry[1], 0.05, 0.0)
		enemy.rotation_degrees = Vector3(0.0, 180.0, 0.0)
		add_child(enemy)
		_visuals.append(enemy.get_node(^"VisualRoot"))


func _process(delta: float) -> void:
	for visual: Node in _visuals:
		if visual.has_method(&"update_pose"):
			visual.call(&"update_pose", delta, 0.0)
