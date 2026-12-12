extends RefCounted
## #1266: boss slow motion and hit-stop share one owner of Engine.time_scale (Hurtbox), so every
## start/end order returns to exactly 1.0 and a hit-stop during slow motion still freezes.

const FeelScript := preload("res://vfx/boss/boss_feel.gd")

var _failed: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed.append(msg)


func _reset() -> void:
	Hurtbox.reset_time_scale()


## order: 0 = stop starts before the slow motion, 1 = during it, 2 = after it began and ends
## after it ended; `stop_ends_first` picks which one ends first.
func _run(stop_start: int, stop_ends_first: bool) -> void:
	_reset()
	var tag: String = "start %d, stop_ends_first %s" % [stop_start, stop_ends_first]
	var stop_scale: float = 0.05
	if stop_start == 0:
		Hurtbox.begin_slow(stop_scale)
	Hurtbox.set_base_scale(0.3)
	if stop_start == 1:
		Hurtbox.begin_slow(stop_scale)
	if stop_start == 2:
		Hurtbox.set_base_scale(0.6)
		Hurtbox.begin_slow(stop_scale)
	_check(Engine.time_scale <= stop_scale + 0.0001, "no freeze during slow motion (%s): %s" % [tag, Engine.time_scale])
	if stop_ends_first:
		Hurtbox.end_slow()
		_check(Engine.time_scale <= 0.6001, "slow motion lost (%s): %s" % [tag, Engine.time_scale])
		Hurtbox.set_base_scale(1.0)
	else:
		Hurtbox.set_base_scale(1.0)
		_check(Engine.time_scale <= stop_scale + 0.0001, "freeze cancelled by slow-motion end (%s): %s" % [tag, Engine.time_scale])
		Hurtbox.end_slow()
	_check(Engine.time_scale == 1.0, "stuck at %s (%s)" % [Engine.time_scale, tag])
	_reset()


func test_all_six_orders_end_at_one() -> void:
	for start: int in 3:
		for first: bool in [true, false]:
			_run(start, first)


func test_boss_feel_with_hitstop_ending_after_slowmo() -> void:
	_reset()
	var feel: Node = FeelScript.new()
	feel.set("auto_step", false)
	(Engine.get_main_loop() as SceneTree).root.add_child(feel)
	Events.boss_phase_changed.emit(2)
	feel.call(&"step", 0.05)
	Hurtbox.begin_slow(0.05)
	for i: int in 110:
		feel.call(&"step", 0.01)
	_check(Engine.time_scale <= 0.0501, "hit-stop lost after slow motion ended: %s" % Engine.time_scale)
	Hurtbox.end_slow()
	_check(Engine.time_scale == 1.0, "left slow after hit-stop ended: %s" % Engine.time_scale)
	(Engine.get_main_loop() as SceneTree).root.remove_child(feel)
	feel.free()
	_reset()


func test_stop_pending_across_scene_free_and_pause_and_death() -> void:
	_reset()
	var feel: Node = FeelScript.new()
	feel.set("auto_step", false)
	(Engine.get_main_loop() as SceneTree).root.add_child(feel)
	Events.boss_phase_changed.emit(3)
	feel.call(&"step", 0.05)
	Hurtbox.begin_slow(0.05)
	(Engine.get_main_loop() as SceneTree).root.remove_child(feel)
	feel.free() # scene freed mid slow motion with a stop pending
	Hurtbox.end_slow()
	_check(Engine.time_scale == 1.0, "scene change left %s" % Engine.time_scale)
	# pause: the stop's timer is pause-proof; a reset on pause/close lands on 1.0 too
	Hurtbox.begin_slow(0.05)
	Hurtbox.reset_time_scale()
	Hurtbox.end_slow() # the stale timer firing afterwards must not break anything
	_check(Engine.time_scale == 1.0, "reset then stale end left %s" % Engine.time_scale)
	var cf: Node = (load("res://vfx/impact_feel/camera_feel.tscn") as PackedScene).instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(cf)
	Hurtbox.begin_slow(0.05)
	cf.call(&"_on_player_died") # what Events.player_died runs
	(Engine.get_main_loop() as SceneTree).root.remove_child(cf)
	cf.free()
	_check(Engine.time_scale == 1.0, "death left %s" % Engine.time_scale)
	_reset()
