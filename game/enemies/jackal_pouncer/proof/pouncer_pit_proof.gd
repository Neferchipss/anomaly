extends Node3D
## Proof scene (#411): three Jackal Pouncers in the Crusher Pit wearing their real model.
## Left to right: crouched in the cyan tell, mid-leap, and one with a burst bottle.

const PitScene := preload("res://levels/level2/l2_a1_crusher_pit.tscn")
const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")

var _posed: Array[JackalPouncerVisual] = []


func _ready() -> void:
	var level: Node = PitScene.instantiate()
	for node_name: String in ["Player", "HUD"]:
		var node: Node = level.get_node_or_null(node_name)
		if node != null:
			level.remove_child(node)
			node.free()
	add_child(level)

	var crouched: Node3D = _stage(Vector3(-2.4, 0.05, 0.0), 180.0)
	crouched.call(&"start_parry_tell", INF)
	var crouch_visual := crouched.get_node(^"VisualRoot") as JackalPouncerVisual
	crouch_visual.set_crouch(true, 1.0)
	_posed.append(crouch_visual)

	var leaping: Node3D = _stage(Vector3(0.0, 1.1, 0.0), 180.0)
	var leap_visual := leaping.get_node(^"VisualRoot") as JackalPouncerVisual
	leap_visual.set_leaping(true)
	_posed.append(leap_visual)

	var burst: Node3D = _stage(Vector3(2.4, 0.05, 0.0), 180.0)
	var burst_visual := burst.get_node(^"VisualRoot") as JackalPouncerVisual
	burst_visual.burst_bottle(&"bottle_right")
	_posed.append(burst_visual)


func _process(delta: float) -> void:
	for visual: JackalPouncerVisual in _posed:
		visual.update_pose(delta, 0.0)


func _stage(at: Vector3, yaw_deg: float) -> Node3D:
	var pouncer: Node3D = PouncerScene.instantiate()
	pouncer.set("ai_enabled", false)
	pouncer.position = at
	pouncer.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	add_child(pouncer)
	return pouncer
