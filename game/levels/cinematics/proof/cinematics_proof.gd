extends Node3D
## #2027 proof: the real Level 1 flyover, then the real boss stage's closing cinematic, each held at the moment a
## spawned `proof_moment` asks for.

var _level: Level1
var _flyover: Flyover
var _player_camera: Camera3D
var _stage: BossStage
var _closing: ClosingCinematic


func show_moment(closing: bool, at_s: float) -> void:
	if closing:
		_show_closing(at_s)
	else:
		_show_flyover(at_s)


func _show_flyover(at_s: float) -> void:
	if _level == null:
		_level = (load("res://levels/level1/level_1.tscn") as PackedScene).instantiate() as Level1
		add_child(_level)
		await get_tree().create_timer(0.3).timeout
		_flyover = _level.play_flyover()
		_flyover.set_process(false)
		_player_camera = _level.get_node(^"Player/Camera") as Camera3D
	while is_instance_valid(_flyover) and _flyover.elapsed_s < at_s - 0.001:
		var step: float = minf(1.0 / 30.0, at_s - _flyover.elapsed_s)
		_flyover.elapsed_s += step
		_flyover.call(&"_apply", step)
	if at_s >= Flyover.DURATION_S:
		_flyover.skip()


func _show_closing(at_s: float) -> void:
	if _stage == null:
		# The level goes first: two worlds in one place would draw through each other.
		if _level != null:
			remove_child(_level)
			_level.free()
			_level = null
			_player_camera = null
		_stage = (load("res://levels/boss/boss_stage.tscn") as PackedScene).instantiate() as BossStage
		add_child(_stage)
		await get_tree().create_timer(0.3).timeout
		_closing = _stage.play_closing("This run 5:12   ·   Total 41:07")
		_closing.set_process(false)
	while _closing.elapsed_s < at_s - 0.001:
		_closing.call(&"_process", minf(1.0 / 30.0, at_s - _closing.elapsed_s))


## The rig has its own camera: the cinematic's takes over every frame.
func _process(_delta: float) -> void:
	if _player_camera != null:
		_player_camera.make_current()
	elif _closing != null:
		(_closing.get(&"_hall_camera") as Camera3D).make_current()
