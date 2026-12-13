extends Node3D
## #832 proof: the real boss hall. Walk into the fight, reach Phase 2, die, press restart. The
## capture then shows where you come back: on the rim, slag on, entry shutter still shut.

const StageScene := preload("res://levels/level5/l5_boss_heart.tscn")


func _ready() -> void:
	var stage := StageScene.instantiate() as BossHeartStage
	add_child(stage)
	await _ticks(4)
	var player: Node3D = stage.get_node("Player")
	player.global_position = (stage.get_node("FightTrigger") as Node3D).global_position + Vector3(0.0, -1.4, 0.0)
	await _ticks(10)
	stage.get_heart().start_phase(2)
	await _ticks(20)
	player.get_node("Health").call(&"apply_damage", 9999.0, null)
	await _ticks(10)
	Events.restart_requested.emit()
	await _ticks(10)
	print("[832] after restart: phase %d, shutter locked %s, player at %s"
			% [stage.get_phase(), stage.get_entry_shutter().is_locked(), player.global_position])


func _ticks(count: int) -> void:
	for _i: int in range(count):
		await get_tree().physics_frame
