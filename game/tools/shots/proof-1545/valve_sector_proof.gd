extends Node3D
## Proof driver for #1545. Not shipped. The real boss hall in Phase 2 with valve 0 broken:
## the +X sector of the slag floor is cleared, the other two stay molten.

const STAGE_SCENE := preload("res://levels/level5/l5_boss_heart.tscn")


func _ready() -> void:
	var stage := STAGE_SCENE.instantiate() as BossHeartStage
	add_child(stage)
	for n: String in ["Player", "HUD"]:
		var node: Node = stage.get_node_or_null(n)
		if node != null:
			stage.remove_child(node)
			node.free()
	await get_tree().physics_frame
	stage.set_process(false)
	var heart := (load("res://enemies/boss/boss_heart.tscn") as PackedScene).instantiate() as BossController
	heart.auto_advance = false
	stage.get_boss_anchor().add_child(heart)
	heart.start_phase(2)
	# turn the rig so valve 0 faces +X, towards the middle of the shot
	var at: Vector3 = heart.core.get_valve_hitbox(0).global_position
	heart.rotation.y = atan2(at.z, at.x)
	heart.core.kill_valve(0)
	for _i: int in range(30):
		stage.step(0.1)
