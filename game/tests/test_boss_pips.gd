extends RefCounted

const HUD := preload("res://ui/hud/hud.tscn")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _check(pips: BossPips, current: int, filled: int, alive: int, total: int, label: String) -> void:
	if pips.pip_count() != 3:
		fail("%s: expected 3 pips" % label)
	if pips.current_pip() != current or pips.filled_pips() != filled:
		fail("%s: pip current/filled expected %d/%d, got %d/%d" % [label, current, filled, pips.current_pip(), pips.filled_pips()])
	if pips.dots_alive() != alive or pips.dots_total() != total:
		fail("%s: dots alive/total expected %d/%d, got %d/%d" % [label, alive, total, pips.dots_alive(), pips.dots_total()])


func test_whole_fight_4_3_4() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var hud: Node = HUD.instantiate()
	tree.root.add_child(hud)
	await tree.process_frame
	var pips: BossPips = hud.get_node("%BossPips")
	if pips.visible:
		fail("hidden before boss_started")
	var counts: Array[int] = [4, 3, 4]
	_drive(pips, &"boss_started", [counts], &"on_boss_started")
	if not pips.visible:
		fail("visible after boss_started")
	_check(pips, 1, 0, 4, 4, "start")
	for left: int in [3, 2, 1, 0]:
		_drive(pips, &"boss_weakpoint_destroyed", [&"arm_x", left], &"on_boss_weakpoint_destroyed")
		_check(pips, 1, 0, left, 4, "phase1 left=%d" % left)
	_drive(pips, &"boss_phase_changed", [2], &"on_boss_phase_changed")
	_check(pips, 2, 1, 3, 3, "phase2")
	for left: int in [2, 1, 0]:
		_drive(pips, &"boss_weakpoint_destroyed", [&"valve_x", left], &"on_boss_weakpoint_destroyed")
		_check(pips, 2, 1, left, 3, "phase2 left=%d" % left)
	_drive(pips, &"boss_phase_changed", [3], &"on_boss_phase_changed")
	_check(pips, 3, 2, 4, 4, "phase3")
	_drive(pips, &"boss_weakpoint_destroyed", [&"anchor_0", 3], &"on_boss_weakpoint_destroyed")
	_check(pips, 3, 2, 3, 4, "phase3 one cut")
	_drive(pips, &"boss_defeated", [], &"on_boss_defeated")
	await tree.create_timer(BossPips.FADE_SECONDS + 0.4).timeout
	if pips.visible:
		fail("hidden after the fade on boss_defeated")
	hud.get_parent().remove_child(hud)
	hud.free()


## Emits on the bus when it carries the boss signal, otherwise calls the handler directly.
func _drive(pips: BossPips, sig: StringName, args: Array, handler: StringName) -> void:
	if Events.has_signal(sig):
		Events.callv(&"emit_signal", [sig] + args)
	else:
		pips.callv(handler, args)
