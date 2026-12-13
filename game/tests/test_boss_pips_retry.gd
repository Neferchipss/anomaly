extends RefCounted
## #1835: a retry re-enters the same boss phase with all its weakpoints back, so the dots refill.
## Driven through the HUD on the real bus, as the controller does it.

const HUD := preload("res://ui/hud/hud.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_retry_in_phase_2_refills_the_dots() -> void:
	var hud: Node = await _spawn_hud()
	var pips: BossPips = hud.get_node("%BossPips")
	var counts: Array[int] = [4, 3, 4]
	Events.boss_started.emit(counts)
	Events.boss_phase_changed.emit(2)
	Events.boss_weakpoint_destroyed.emit(&"valve_0", 2)
	Events.boss_weakpoint_destroyed.emit(&"valve_1", 1)
	_check(pips, 2, 1, 3, "two valves broken")
	Events.boss_phase_changed.emit(2) # start_phase(_checkpoint) on a retry
	_check(pips, 2, 3, 3, "phase 2 after the retry")
	_free_hud(hud)


func test_retry_also_refills_later_phases() -> void:
	var hud: Node = await _spawn_hud()
	var pips: BossPips = hud.get_node("%BossPips")
	var counts: Array[int] = [4, 3, 4]
	Events.boss_started.emit(counts)
	Events.boss_phase_changed.emit(2)
	Events.boss_weakpoint_destroyed.emit(&"anchor_0", 3) # broken during a damage window
	Events.boss_phase_changed.emit(2)
	Events.boss_phase_changed.emit(3)
	_check(pips, 3, 4, 4, "phase 3 after a phase 2 retry")
	Events.boss_weakpoint_destroyed.emit(&"anchor_0", 3)
	Events.boss_weakpoint_destroyed.emit(&"anchor_1", 2)
	Events.boss_phase_changed.emit(3)
	_check(pips, 3, 4, 4, "phase 3 after the retry")
	_free_hud(hud)


func test_normal_move_from_phase_1_to_2_keeps_window_hits() -> void:
	var hud: Node = await _spawn_hud()
	var pips: BossPips = hud.get_node("%BossPips")
	var counts: Array[int] = [4, 3, 4]
	Events.boss_started.emit(counts)
	Events.boss_weakpoint_destroyed.emit(&"arm_0", 3)
	Events.boss_weakpoint_destroyed.emit(&"valve_0", 2) # broken during the damage window
	_check(pips, 1, 3, 4, "phase 1")
	Events.boss_phase_changed.emit(2)
	_check(pips, 2, 2, 3, "phase 2 after a normal move")
	_free_hud(hud)


func _check(pips: BossPips, phase: int, alive: int, total: int, label: String) -> void:
	if pips.current_pip() != phase:
		fail("%s: expected pip %d, got %d" % [label, phase, pips.current_pip()])
	if pips.dots_alive() != alive or pips.dots_total() != total:
		fail("%s: dots alive/total expected %d/%d, got %d/%d" % [label, alive, total, pips.dots_alive(), pips.dots_total()])


func _spawn_hud() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var hud: Node = HUD.instantiate()
	tree.root.add_child(hud)
	await tree.process_frame
	return hud


func _free_hud(hud: Node) -> void:
	hud.get_parent().remove_child(hud)
	hud.free()
