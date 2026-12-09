extends RefCounted
## Headless tests for Level 1's combat music (#369): one `CombatMusic` in the stitched level that
## follows both arenas, never plays its `ambience` stem and hands back to `TraversalAmbience`.

const SCENE_PATH := "res://levels/level1/level_1.tscn"
const CombatMusicScript := preload("res://audio/combat_music.gd")
const AmbienceScript := preload("res://audio/ambience/traversal_ambience.gd")
const ARENAS: Dictionary = {
	&"l1_a1_dry_cistern": "A1DryCistern/Arena",
	&"l1_a2_windmill_basin": "A2WindmillBasin/Arena",
}

var _failed: Array[String] = []
var _ambience_went_active: bool = false


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level_has_one_combat_music_with_arena_l1() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = await _load_scene(tree)
	var found: Array[Node] = []
	_find_music(scene, found)
	if found.size() != 1:
		fail("expected one CombatMusic, got %d" % found.size())
	else:
		var music: CombatMusicScript = found[0]
		if music.get_track_set().resource_path != "res://audio/music/arena_l1/arena_l1.tres":
			fail("wrong track set: %s" % music.get_track_set().resource_path)
		if music.play_ambience_layer:
			fail("play_ambience_layer must be off in Level 1")
		_assert_layers(music, [], "level start")
		if not music.get_audible_layers(0.001).is_empty():
			fail("something audible at level start: %s" % str(music.get_audible_layers(0.001)))
	_cleanup(tree, scene)


func test_signals_drive_layers_for_both_arenas() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var scene: Node = await _load_scene(tree)
	var music: CombatMusicScript = _watched_music(scene)
	var ambience: AmbienceScript = scene.get_node("TraversalAmbience")
	for id: StringName in ARENAS:
		var arena: Node = scene.get_node(ARENAS[id])
		Events.arena_started.emit(id)
		_assert_layers(music, [&"wave_1"], "%s arena_started" % id)
		Events.wave_started.emit(id, 1)
		_assert_layers(music, [&"wave_1"], "%s wave 1" % id)
		Events.wave_started.emit(id, 2)
		_assert_layers(music, [&"wave_1", &"wave_2"], "%s wave 2" % id)
		Events.wave_started.emit(id, 3)
		_assert_layers(music, [&"wave_1", &"wave_2", &"wave_3"], "%s wave 3" % id)
		Events.rage_activated.emit()
		_assert_layers(music, [&"rage_peak"], "%s rage" % id)
		Events.rage_ended.emit()
		_assert_layers(music, [&"wave_1", &"wave_2", &"wave_3"], "%s rage ended" % id)
		# Restart as `Arena.reset_arena()` does it: `arena_reset`, then wave 1 again.
		arena.emit_signal(&"arena_reset")
		Events.wave_started.emit(id, 1)
		_assert_layers(music, [&"wave_1"], "%s arena_reset" % id)

		# Clear while Rage is still running: the walk belongs to TraversalAmbience.
		ambience.step(10.0)
		if ambience.get_gain() > 0.0:
			fail("%s: traversal ambience still audible in the fight" % id)
		Events.rage_activated.emit()
		Events.arena_cleared.emit(id)
		_assert_layers(music, [], "%s arena_cleared" % id)
		music.advance_fades(1.0)
		if not music.get_audible_layers(0.001).is_empty():
			fail("%s: still audible 1 s after clear: %s" % [id, str(music.get_audible_layers(0.001))])
		ambience.step(10.0)
		if ambience.get_gain() < 1.0:
			fail("%s: traversal ambience did not come back" % id)
		Events.rage_ended.emit()
		_assert_layers(music, [], "%s rage ended after clear" % id)
		Events.rage_activated.emit()
		_assert_layers(music, [], "%s rage between arenas" % id)
		Events.rage_ended.emit()
	if _ambience_went_active:
		fail("the ambience stem became active in Level 1")
	_cleanup(tree, scene)


func test_restart_in_real_arenas() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for id: StringName in ARENAS:
		var scene: Node = await _load_scene(tree)
		var music: CombatMusicScript = _watched_music(scene)
		var arena: Node = scene.get_node(ARENAS[id])
		arena.call("start_arena", scene.get_node("Player"))
		_assert_layers(music, [&"wave_1"], "%s start_arena" % id)
		arena.call("_start_wave", 1)
		_assert_layers(music, [&"wave_1", &"wave_2"], "%s second wave" % id)
		Events.rage_activated.emit()
		# Dying ends Rage (`Player/Rage` emits this), then the arena resets itself.
		Events.rage_ended.emit()
		arena.call("reset_arena")
		_assert_layers(music, [&"wave_1"], "%s after restart" % id)
		music.advance_fades(1.0)
		if music.get_audible_layers(0.001) != ([&"wave_1"] as Array[StringName]):
			fail("%s: stuck layers after restart: %s" % [id, str(music.get_audible_layers(0.001))])
		if _ambience_went_active:
			fail("%s: the ambience stem became active" % id)
		_cleanup(tree, scene)


func _watched_music(scene: Node) -> CombatMusicScript:
	_ambience_went_active = false
	var music: CombatMusicScript = scene.get_node("CombatMusic")
	music.layers_changed.connect(func(layers: Array[StringName]) -> void:
		if layers.has(&"ambience"):
			_ambience_went_active = true
	)
	return music


func _assert_layers(music: CombatMusicScript, expected: Array, context: String) -> void:
	var actual: Array[StringName] = music.get_active_layers()
	if Array(actual) != expected:
		fail("%s: expected layers %s, got %s" % [context, str(expected), str(actual)])


func _find_music(node: Node, found: Array[Node]) -> void:
	if node is CombatMusicScript:
		found.append(node)
	for child: Node in node.get_children():
		_find_music(child, found)


func _load_scene(tree: SceneTree) -> Node:
	var scene: Node = (load(SCENE_PATH) as PackedScene).instantiate()
	tree.root.add_child(scene)
	for i: int in range(4):
		await tree.physics_frame
	return scene


func _cleanup(tree: SceneTree, scene: Node) -> void:
	tree.root.remove_child(scene)
	scene.free()
