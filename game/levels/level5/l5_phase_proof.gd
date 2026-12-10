extends Node3D
## Proof driver for the boss stage's phase behaviour (Task #563). Not shipped in the game.
## Loads the stage, jumps to Phase 2 and steps the stage clock by hand so the geysers sit at
## different points of their cycle (some cracks glowing, some columns up) for the screenshot rig.

const STAGE_SCENE := preload("res://levels/level5/l5_boss_heart.tscn")

## Seconds of stage time to run before the picture (geysers are staggered, so a mix shows).
@export var run_s: float = 4.9


func _ready() -> void:
	var stage := STAGE_SCENE.instantiate() as BossHeartStage
	add_child(stage)
	# The player's own camera would hide the rig's.
	for n: String in ["Player", "HUD"]:
		var node: Node = stage.get_node_or_null(n)
		if node != null:
			stage.remove_child(node)
			node.free()
	stage.set_process(false)
	stage.start_phase(2)
	var left: float = run_s
	while left > 0.0:
		stage.step(0.05)
		left -= 0.05
	# The wave of adds is not wanted in the picture.
	for e: Node in stage.get_node("Enemies").get_children():
		e.queue_free()
