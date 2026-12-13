extends Node3D
## Proof driver for the whole final-boss fight in Level 5's boss stage (Task #565). Not shipped.
## Loads the real stage, drops a stand-in player in, begins the fight and walks it through Strip,
## Climb and Cut to the iris by frame count, so one capture run photographs every phase in the real hall.
## Timeline (physics frames): P1 from the start, P2 at `p2_frame`, P3 at `p3_frame` (two cables already
## cut), the iris finish at `iris_frame`.

const STAGE_SCENE := preload("res://levels/level5/l5_boss_heart.tscn")

@export var p2_frame: int = 70
@export var p3_frame: int = 130
@export var iris_frame: int = 190
## Fight seconds that pass per physics frame (faster than real time so tells and strikes show).
@export var fight_speed: float = 2.0

var _stage: BossHeartStage
var _heart: BossController
var _frame: int = 0
var _stand_in: Node3D


func _ready() -> void:
	_stage = STAGE_SCENE.instantiate() as BossHeartStage
	add_child(_stage)
	# The player's own camera would hide the rig's: a bare stand-in is the boss's target instead.
	for n: String in ["Player", "HUD"]:
		var node: Node = _stage.get_node_or_null(n)
		if node != null:
			_stage.remove_child(node)
			node.free()
	_stand_in = Node3D.new()
	_stand_in.name = "StandIn"
	_stand_in.add_to_group(&"player")
	add_child(_stand_in)
	_stand_in.global_position = Vector3(-9.0, 0.0, 9.0)
	_stage.set_process(false)
	_heart = _stage.get_heart()
	_heart.auto_advance = false
	_stage.begin_fight(_stand_in)


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == p2_frame:
		_heart.start_phase(2)
	elif _frame == p3_frame:
		_heart.start_phase(3)
		_heart.cables[0].kill_weakpoint()
		_heart.cables[1].kill_weakpoint()
	elif _frame == iris_frame:
		_heart.cables[2].kill_weakpoint()
		_heart.cables[3].kill_weakpoint()
	var dt: float = fight_speed / 60.0
	_stage.step(dt)
	_heart.advance(dt)
	# no adds in the picture: the stand-in is not a player they could chase
	if _frame % 30 == 0:
		for e: Node in _stage.get_node("Enemies").get_children():
			e.queue_free()
