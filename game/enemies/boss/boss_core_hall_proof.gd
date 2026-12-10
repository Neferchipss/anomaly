extends Node3D
## Proof driver for Task #850: the real boss hall with the Core on its anchor. `mode` 0 = closed
## (petals on), 1 = petals dropped, 2 = petals dropped and iris open. Not shipped in the game.

const STAGE_SCENE := preload("res://levels/level5/l5_boss_heart.tscn")
const CoreScene := preload("res://enemies/boss/boss_core.tscn")

@export_range(0, 2) var mode: int = 0


func _ready() -> void:
	var stage := STAGE_SCENE.instantiate() as BossHeartStage
	add_child(stage)
	# The player's own camera would hide the rig's.
	for n: String in ["Player", "HUD"]:
		var node: Node = stage.get_node_or_null(n)
		if node != null:
			stage.remove_child(node)
			node.free()
	var core: BossCore = CoreScene.instantiate()
	stage.get_boss_anchor().add_child(core)
	if mode >= 1:
		core.drop_petals()
	if mode >= 2:
		core.open_iris(9999.0)
