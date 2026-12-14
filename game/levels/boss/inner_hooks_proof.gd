extends Node3D
## #2044 proof: the real boss hall in Phase 2, adds off and no player, so the rig camera sees the four
## inner hooks and their perches lowered around the Core.

var _hall: BossHeartStage


func _ready() -> void:
	_hall = load("res://levels/level5/l5_boss_heart.tscn").instantiate() as BossHeartStage
	add_child(_hall)
	(_hall.get_node("FightTrigger") as Area3D).monitoring = false
	for n: String in ["HUD", "Player"]:
		var node: Node = _hall.get_node_or_null(NodePath(n))
		if node != null:
			node.set("visible", false)
			node.process_mode = Node.PROCESS_MODE_DISABLED
	_hall.phase_waves.clear()
	_hall.phase_fodder_counts.clear()
	_hall.start_phase.call_deferred(2)
