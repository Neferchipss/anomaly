extends Node3D
## Proof scene (#411, #1013): five rigged Jackal Pouncers in the Crusher Pit, seen from the player's
## eye 8 m away. Left to right: running (circling), 0.35 s into the crouch, the full 0.7 s crouch with
## its cyan tell, mid-leap, and the parry stagger. The back bottles stay on the spine in every pose.

const PitScene := preload("res://levels/level2/l2_a1_crusher_pit.tscn")
const PouncerScene := preload("res://enemies/jackal_pouncer/jackal_pouncer.tscn")

var _posed: Array = [] # [JackalPouncerVisual, speed_ratio]


func _ready() -> void:
	var level: Node = PitScene.instantiate()
	for node_name: String in ["Player", "HUD"]:
		var node: Node = level.get_node_or_null(node_name)
		if node != null:
			level.remove_child(node)
			node.free()
	add_child(level)

	_pose(_stage(-3.8, 0.0), func(_v: JackalPouncerVisual) -> void: pass, 1.0)
	_pose(_stage(-1.9, 0.0), func(v: JackalPouncerVisual) -> void: v.set_crouch(true, 0.5), 0.0)
	var tell_pouncer: Node3D = _stage(0.0, 0.0)
	tell_pouncer.call(&"start_parry_tell", INF)
	_pose(tell_pouncer, func(v: JackalPouncerVisual) -> void: v.set_crouch(true, 1.0), 0.0)
	_pose(_stage(1.9, 1.1), func(v: JackalPouncerVisual) -> void: v.set_leaping(true), 0.0)
	_pose(_stage(3.8, 0.0), func(v: JackalPouncerVisual) -> void: v.set_staggered(true), 0.0)


func _process(delta: float) -> void:
	for entry: Array in _posed:
		(entry[0] as JackalPouncerVisual).update_pose(delta, float(entry[1]))


func _pose(pouncer: Node3D, setup: Callable, speed_ratio: float) -> void:
	var visual := pouncer.get_node(^"VisualRoot") as JackalPouncerVisual
	setup.call(visual)
	_posed.append([visual, speed_ratio])


func _stage(x: float, lift: float) -> Node3D:
	var pouncer: Node3D = PouncerScene.instantiate()
	pouncer.set("ai_enabled", false)
	pouncer.position = Vector3(x, 0.05 + lift, 0.0)
	pouncer.rotation_degrees = Vector3(0.0, 180.0, 0.0)
	add_child(pouncer)
	return pouncer
