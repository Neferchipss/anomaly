extends Node3D
## Proof scene for #1149: the Level 1 exit connector (dim, then lit after its arena clears)
## and the Sunlit Ridge side by side at x = 300, so one capture spec shows both.

const CLEAR_AT_FRAME := 70

var _frame: int = 0


func _ready() -> void:
	var connector: Node3D = (load("res://levels/level1/l1_c2_exit_connector.tscn") as PackedScene).instantiate()
	add_child(connector)
	var ridge: Node3D = (load("res://levels/level1/l1_c1a_sunlit_ridge.tscn") as PackedScene).instantiate()
	ridge.position = Vector3(300, 0, 0)
	add_child(ridge)


func _process(_delta: float) -> void:
	_frame += 1
	if _frame == CLEAR_AT_FRAME:
		Events.arena_cleared.emit(&"l1_a2_windmill_basin")
