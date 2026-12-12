extends Node3D
## #781 proof: Level 3 with the player standing in the first arena. For the first frames every piece is on
## (the "before"); then streaming switches the far pieces off (the "after"). Prints node / draw counts of both.

const PERF := preload("res://tests/test_perf_budget.gd")

var _level: Level3 = null
var _frame: int = 0


func _ready() -> void:
	_level = (load("res://levels/level3/level_3.tscn") as PackedScene).instantiate() as Level3
	add_child(_level)
	_level.set_process(false)
	for p: String in Level3.PIECE_ORDER:
		var n := _level.get_node(p) as Node3D
		n.visible = true
		n.process_mode = Node.PROCESS_MODE_INHERIT
	var a1: Node3D = _level.get_node("A1SlantedBazaar")
	(_level.get_node("Player") as Node3D).global_position = a1.global_position + Vector3(0, 1.0, -4.0)


func _process(_d: float) -> void:
	_frame += 1
	if _frame == 6:
		_report("BEFORE (all pieces on)")
	if _frame == 30:
		_level.set_process(true)
	if _frame == 40:
		_report("AFTER (streamed)")


func _report(label: String) -> void:
	var m: Dictionary = PERF.measure_tree(_level)
	print("STREAM_PROOF %s: draw_items=%d casters=%d csg=%d nodes=%d" % [label, m["draw_items"], m["casters"], m["csg_nodes"], _level.find_children("*", "", true, false).size()])
