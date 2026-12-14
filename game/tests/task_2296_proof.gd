extends Node3D
## #2296 proof shots: the assembled boss stage held at one stage of the fight, attacks stopped.
## `stage_no` 1 to 3, 4 = the iris stage. Used by game/tools/shots/task-2296.json.

@export var stage_no: int = 1

var _heart: BossController


func _ready() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var level: Node = (load("res://levels/boss/boss_stage.tscn") as PackedScene).instantiate()
	add_child(level)
	var hall := level.get_node(^"BossHall") as BossHeartStage
	for i: int in 3:
		await get_tree().physics_frame
	if camera != null:
		camera.make_current() # the player's own camera took it
	_heart = hall.get_heart()
	_heart.auto_advance = false
	hall.begin_fight(hall.get_node(^"Player") as Node3D)
	if stage_no > 1:
		_heart.start_phase(mini(stage_no, 3))
	if stage_no == 4:
		for cable: BossCable in _heart.cables:
			cable.kill_weakpoint()


func _physics_process(delta: float) -> void:
	if _heart == null:
		return
	for arm: BossArm in _heart.arms:
		arm.advance(delta)
	_heart.core.advance(delta)
	for cable: BossCable in _heart.cables:
		cable.advance(delta)
	if stage_no == 4 and not _heart.core.is_iris_open():
		_heart.core.open_iris(600.0)
