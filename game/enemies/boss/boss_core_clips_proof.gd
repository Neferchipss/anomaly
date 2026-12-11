extends Node3D
## Proof driver for Task #1014: the real boss hall with the rigged Core, and a fixed timeline of
## the game's own events: a heavy hit (petals_brace), the Phase 2 petal drop (petals_fall), a valve
## destroyed (valve_vent), the start of Phase 3 (iris_glare). The clips are stepped by hand, 1/60 s
## per rendered frame, so the shots land on the same moments on any machine. Not shipped.

const STAGE_SCENE := preload("res://levels/level5/l5_boss_heart.tscn")
const CoreScene := preload("res://enemies/boss/boss_core.tscn")

var _core: BossCore
var _frame: int = 0


func _ready() -> void:
	var stage := STAGE_SCENE.instantiate() as BossHeartStage
	add_child(stage)
	for n: String in ["Player", "HUD"]:
		var node: Node = stage.get_node_or_null(n)
		if node != null:
			stage.remove_child(node)
			node.free()
	for cam: Node in stage.find_children("*", "Camera3D", true, false):
		cam.get_parent().remove_child(cam) # the shot's own camera must be the live one
		cam.free()
	_core = CoreScene.instantiate()
	stage.get_boss_anchor().add_child(_core)


func _process(_delta: float) -> void:
	var player: AnimationPlayer = _core.get("_rig_player")
	if player == null:
		return
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	_frame += 1
	match _frame:
		120:
			_core.get_valve_health(0).damaged.emit(60.0, _core, true) # a heavy hit: brace
		240:
			Events.boss_phase_changed.emit(2)
			_core.drop_petals()
		420:
			_core.kill_valve(0)
		620:
			Events.boss_phase_changed.emit(3)
	player.advance(1.0 / 60.0)
