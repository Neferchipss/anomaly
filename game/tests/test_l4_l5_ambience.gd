extends RefCounted
## Headless tests for the Level 4 and Level 5 traversal beds and the Level 5 wake drop (#606).

const AmbienceScene := preload("res://audio/ambience/traversal_ambience.tscn")
const AmbienceScript := preload("res://audio/ambience/traversal_ambience.gd")

const DT: float = 1.0 / 60.0
const LEVELS: Dictionary = {
	"res://levels/level4/level_4.tscn": &"outpost",
	"res://levels/level5/level_5.tscn": &"wreck_interior",
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _spawn(bed: StringName) -> AmbienceScript:
	var node: AmbienceScript = AmbienceScene.instantiate() as AmbienceScript
	node.bed = bed
	node.random_seed = 606
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	node.set_process(false)
	await (Engine.get_main_loop() as SceneTree).process_frame # _ready runs
	return node


func _despawn(node: Node) -> void:
	node.get_parent().remove_child(node)
	node.free()


func _run(node: AmbienceScript, seconds: float) -> void:
	for _i: int in range(int(round(seconds / DT))):
		node.step(DT)


func _exists(id: StringName) -> bool:
	return ResourceLoader.exists("%s%s_01.ogg" % [AmbienceScript.FILE_DIR, id])


## The recordings arrive with #891; once they are in, the "no files" checks no longer apply.
func _files_present(bed: StringName) -> bool:
	return _exists(AmbienceScript.FILE_BEDS[bed]["loop"])


func test_level_scenes_hold_ambience_with_their_bed() -> void:
	for path: String in LEVELS:
		var scene: PackedScene = load(path)
		if scene == null:
			fail("%s does not load" % path)
			continue
		var level: Node = scene.instantiate()
		var amb: Node = level.get_node_or_null("TraversalAmbience")
		if amb == null or not (amb is AmbienceScript):
			fail("%s has no TraversalAmbience" % path)
		elif (amb as AmbienceScript).bed != LEVELS[path]:
			fail("%s uses bed %s, expected %s" % [path, (amb as AmbienceScript).bed, LEVELS[path]])
		level.free()


func test_without_files_nothing_plays_and_no_synth() -> void:
	for bed: StringName in LEVELS.values():
		if _files_present(bed):
			continue
		var node: AmbienceScript = await _spawn(bed)
		if node.get_wind_player().playing or node.get_wind_player().stream != null:
			fail("%s: loop should be absent without files (no synth fallback)" % bed)
		for child: Node in node.get_children():
			if child is AudioStreamPlayer3D:
				fail("%s: one-shot voice created without files" % bed)
		_run(node, 120.0) # long enough for every one-shot timer; must not error
		_despawn(node)


func test_fade_out_on_lock_in_and_back_on_clear() -> void:
	for bed: StringName in LEVELS.values():
		var node: AmbienceScript = await _spawn(bed)
		if node.get_gain() != 1.0:
			fail("%s: gain should start at 1" % bed)
		Events.arena_started.emit(&"test_arena_606")
		_run(node, 2.0)
		if node.get_gain() != 0.0:
			fail("%s: gain %.2f after lock-in, expected 0" % [bed, node.get_gain()])
		Events.arena_cleared.emit(&"test_arena_606")
		_run(node, 4.0)
		if node.get_gain() != 1.0:
			fail("%s: gain %.2f after clear, expected 1" % [bed, node.get_gain()])
		_despawn(node)


func test_wake_drop_ducks_and_restores() -> void:
	var node: AmbienceScript = await _spawn(&"wreck_interior")
	node.play_wake_drop()
	if not node.is_dropping():
		fail("play_wake_drop did not start the drop")
	var log_lines: Array[String] = []
	var t: float = 0.0
	var duck_at_1_5: float = -1.0
	var min_duck: float = 1.0
	var hold_ok: bool = true
	while t < 16.0:
		node.step(DT)
		t += DT
		min_duck = minf(min_duck, node.get_duck())
		if duck_at_1_5 < 0.0 and t >= 1.5:
			duck_at_1_5 = node.get_duck()
		if t > 2.0 and t < 5.5 and node.get_duck() > AmbienceScript.WAKE_DUCK_GAIN + 0.001 and not _exists(AmbienceScript.WAKE_DROP_ID):
			hold_ok = false
		if int(round(t / DT)) % 15 == 0:
			log_lines.append("DUCKCURVE %.2f %.4f" % [t, node.get_duck()])
	print("\n".join(log_lines))
	if absf(duck_at_1_5 - AmbienceScript.WAKE_DUCK_GAIN) > 0.02:
		fail("duck should reach %.2f over 1.5 s, was %.3f" % [AmbienceScript.WAKE_DUCK_GAIN, duck_at_1_5])
	if not hold_ok:
		fail("ducked layers came back during the shudder")
	if node.is_dropping():
		fail("drop should be over after 16 s")
	if node.get_duck() != 1.0:
		fail("layers not restored: duck %.3f" % node.get_duck())
	_despawn(node)


func test_second_wake_drop_does_nothing() -> void:
	var node: AmbienceScript = await _spawn(&"wreck_interior")
	node.play_wake_drop()
	_run(node, 16.0)
	node.play_wake_drop()
	if node.is_dropping():
		fail("a second play_wake_drop started another drop")
	_run(node, 1.0)
	if node.get_duck() != 1.0:
		fail("a second play_wake_drop ducked again")
	_despawn(node)


func test_level_5_wreck_woke_calls_the_drop_once() -> void:
	var level: Node = (load("res://levels/level5/level_5.tscn") as PackedScene).instantiate()
	level.call("_connect_wake")
	var catwalk: Node = level.get_node("C5BCatwalk")
	var amb: AmbienceScript = level.get_node("TraversalAmbience") as AmbienceScript
	if amb.is_dropping():
		fail("drop running before the wreck woke")
	catwalk.emit_signal("wreck_woke")
	if not amb.is_dropping():
		fail("wreck_woke did not trigger the drop")
	for _i: int in range(int(16.0 / DT)):
		amb.step(DT)
	catwalk.emit_signal("wreck_woke")
	if amb.is_dropping():
		fail("a second wreck_woke started another drop")
	level.free()
