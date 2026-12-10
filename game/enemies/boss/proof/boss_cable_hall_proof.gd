extends Node3D
## Proof scene (#852): the real boss hall with its four modelled siphon cables posed for the camera:
## three taut at the ring girder, one of them lashing, one cut and lying slack.

const HALL := preload("res://levels/level5/l5_boss_heart.tscn")


func _ready() -> void:
	var hall: Node = HALL.instantiate()
	add_child(hall)
	# The player's own camera and HUD would hide the rig's.
	for n: String in ["Player", "HUD"]:
		var node: Node = hall.get_node_or_null(n)
		if node != null:
			hall.remove_child(node)
			node.free()
	var boss: Node3D = load("res://enemies/boss/boss_heart.tscn").instantiate()
	hall.add_child(boss)
	await get_tree().process_frame
	# The controller drives its cables (taut, reset, retire); freeze it so the posed states hold.
	boss.set_process(false)
	boss.set_physics_process(false)
	var cables: Array[BossCable] = []
	_collect(hall, cables)
	cables.sort_custom(func(a: BossCable, b: BossCable) -> bool: return a.name < b.name)
	for cable: BossCable in cables:
		cable.set_process(false)
		cable.set_taut(true)
	for i: int in 120:
		for cable: BossCable in cables:
			cable.advance(1.0 / 60.0)
	if cables.size() >= 4:
		cables[1].lash(null)
		cables[3].kill_weakpoint()
		for i: int in 20:
			for cable: BossCable in cables:
				cable.advance(1.0 / 60.0)
		for i: int in 60:
			cables[3].advance(1.0 / 60.0)
		cables[3].set_taut(false)


func _collect(node: Node, out: Array[BossCable]) -> void:
	if node is BossCable:
		out.append(node)
	for child: Node in node.get_children():
		_collect(child, out)
