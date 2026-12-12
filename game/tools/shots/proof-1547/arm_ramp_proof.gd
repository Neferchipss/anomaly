extends Node3D
## Proof scene (#1547): the real boss hall with the Heart's arms in their wall sockets. Arm 0 is
## idle for the first shot, then its joint is broken and it falls, leaving the slag ramp.

const HALL := preload("res://levels/level5/l5_boss_heart.tscn")
const HEART := preload("res://enemies/boss/boss_heart.tscn")
const KILL_FRAME := 90

var _arm: BossArm
var _frame: int = 0


func _ready() -> void:
	var hall: BossHeartStage = HALL.instantiate()
	add_child(hall)
	for n: String in ["Player", "HUD"]:
		var node: Node = hall.get_node_or_null(n)
		if node != null:
			hall.remove_child(node)
			node.free()
	var heart: BossController = HEART.instantiate()
	heart.auto_advance = false
	hall.add_child(heart)
	var sockets: Array[Marker3D] = hall.get_wall_sockets()
	for i: int in 4:
		var arm := heart.get_node("Arm%d" % i) as BossArm
		arm.global_transform = sockets[i].global_transform
		arm.set_active(true)
	_arm = heart.get_node("Arm0") as BossArm


func _process(_delta: float) -> void:
	_frame += 1
	if _frame == KILL_FRAME:
		_arm.kill_weakpoint()
