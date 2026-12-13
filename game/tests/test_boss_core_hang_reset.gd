extends RefCounted
## #1916: restarting Phase 2 after the third valve (whose damage window already hangs the core 8 m up)
## must put the core back on the plinth; a repeated Phase 3 still hangs it.

const HeartScene := preload("res://enemies/boss/boss_heart.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


## The fight's phases in order, in a real heart driven by the controller.
func _check_hang_target(phases: Array[int], expected_m: float) -> void:
	var heart: BossController = HeartScene.instantiate()
	_tree().root.add_child(heart)
	while not heart.is_node_ready():
		await _tree().process_frame
	heart.set_process(false)
	heart.begin()
	for phase: int in phases:
		heart.start_phase(phase)
	var target_m: float = heart.core._hang_target_m
	if not is_equal_approx(target_m, expected_m):
		fail("after start_phase %s the core's hang target should be %.1f m, got %.1f m" % [phases, expected_m, target_m])
	_tree().root.remove_child(heart)
	heart.free()


func test_restarted_phase_2_leaves_the_core_on_the_plinth() -> void:
	await _check_hang_target([3, 2], 0.0)


func test_restarted_phase_3_still_hangs_the_core() -> void:
	await _check_hang_target([3, 3], 8.0)
