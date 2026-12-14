extends Node3D
## #2297 proof: the real boss stage, the camera where the player stands in the hall looking at the Heart; a
## spawned `proof_moment` (`at_s` < 0: the live fight; 0 or more: the death sequence at that second; `closing`:
## the closing at that second) asks for a moment.

var _stage: BossStage
var _death: BossDeathSequence
var _closing: ClosingCinematic
var _camera: Camera3D


func show_moment(closing: bool, at_s: float) -> void:
	if _stage == null:
		_stage = (load("res://levels/boss/boss_stage.tscn") as PackedScene).instantiate() as BossStage
		add_child(_stage)
		await get_tree().create_timer(0.5).timeout
		_camera = Camera3D.new()
		_camera.fov = 70.0
		_stage.add_child(_camera)
		var core: Node3D = _stage.get_node("BossHall").call(&"get_heart").get(&"core")
		_camera.global_position = core.global_position + Vector3(0.0, 1.8, 19.0)
		_camera.look_at(core.global_position + Vector3(0.0, 5.0, 0.0))
		_camera.make_current()
	if closing:
		_show_closing(at_s)
	elif at_s >= 0.0:
		_show_death(at_s)


func _show_death(at_s: float) -> void:
	if _death == null:
		_death = BossDeathSequence.new()
		_stage.add_child(_death)
		_death.begin(_stage)
		_death.set_process(false)
		Events.boss_defeated.emit()
	while _death.is_running and _death.elapsed_s < at_s - 0.001:
		_death.step(minf(1.0 / 30.0, at_s - _death.elapsed_s))
	_camera.make_current()


func _show_closing(at_s: float) -> void:
	if _closing == null:
		_closing = _stage.play_closing("This run 5:12   ·   Total 41:07")
		_closing.set_process(false)
	while _closing.elapsed_s < at_s - 0.001:
		_closing.call(&"_process", minf(1.0 / 30.0, at_s - _closing.elapsed_s))
	(_closing.get(&"_hall_camera") as Camera3D).make_current()
