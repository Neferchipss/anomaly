extends Node3D
## Proof scene (#1236): the real boss hall with the whole boss, frozen at the start of `phase`, for
## before/after shots from one camera. Not shipped in the game.

const HALL := preload("res://levels/level5/l5_boss_heart.tscn")
const BOSS := preload("res://enemies/boss/boss_heart.tscn")
## Frames the boss is stepped before it freezes (petals down, core hung, cables settled).
const SETTLE_STEPS := 600

@export_range(1, 3) var phase: int = 1


func _ready() -> void:
	var hall: Node = HALL.instantiate()
	add_child(hall)
	# The player's own camera and HUD would hide the rig's.
	for n: String in ["Player", "HUD"]:
		var node: Node = hall.get_node_or_null(n)
		if node != null:
			hall.remove_child(node)
			node.free()
	var boss: Node3D = BOSS.instantiate()
	boss.set(&"auto_advance", false)
	hall.add_child(boss)
	await get_tree().process_frame
	boss.call(&"start_phase", phase)
	for i: int in SETTLE_STEPS:
		await get_tree().physics_frame
	process_mode = Node.PROCESS_MODE_DISABLED
