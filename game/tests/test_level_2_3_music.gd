extends RefCounted
## Headless tests for the Level 2 and 3 arena music (#401): each merged arena scene holds one
## `CombatMusic` on its own track set, which plays the `arena_l1` files until its own files exist.

const CombatMusicScript := preload("res://audio/combat_music.gd")
const TrackSetScript := preload("res://audio/music/music_track_set.gd")
const L1_SET := "res://audio/music/arena_l1/arena_l1.tres"
const ARENAS: Array[Dictionary] = [
	{"scene": "res://levels/level2/l2_a1_crusher_pit.tscn", "id": &"l2_a1_crusher_pit", "set": "res://audio/music/arena_l2/arena_l2.tres", "folder": "res://audio/music/arena_l2"},
	{"scene": "res://levels/level3/l3_a1_slanted_bazaar.tscn", "id": &"l3_a1_slanted_bazaar", "set": "res://audio/music/arena_l3/arena_l3.tres", "folder": "res://audio/music/arena_l3"},
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_arena_has_one_music_on_its_set_and_is_silent_at_start() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for info: Dictionary in ARENAS:
		var scene: Node = await _load_scene(tree, info.scene)
		var found: Array[Node] = []
		_find_music(scene, found)
		if found.size() != 1:
			fail("%s: expected one CombatMusic, got %d" % [info.id, found.size()])
		else:
			var music: CombatMusicScript = found[0]
			if music.get_requested_track_set().resource_path != info.set:
				fail("%s: wrong track set %s" % [info.id, music.get_requested_track_set().resource_path])
			if music.play_ambience_layer:
				fail("%s: play_ambience_layer must be off (fights only)" % info.id)
			if not music.get_audible_layers(0.001).is_empty():
				fail("%s: audible at start: %s" % [info.id, str(music.get_audible_layers(0.001))])
		_cleanup(tree, scene)


func test_fallback_to_arena_l1_when_no_files() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for info: Dictionary in ARENAS:
		var requested: Resource = load(info.set)
		for layer: String in ["ambience", "wave1", "wave2", "wave3", "rage"]:
			if FileAccess.file_exists("%s/%s.ogg" % [info.folder, layer]):
				fail("%s: %s.ogg exists; this test is for the no-files state" % [info.id, layer])
				return
		if requested.call(&"has_audio"):
			fail("%s: has_audio() true with no files" % info.id)
		var scene: Node = await _load_scene(tree, info.scene)
		var music: CombatMusicScript = scene.get_node("CombatMusic")
		var played: Resource = music.get_track_set()
		if played.resource_path != L1_SET:
			fail("%s: expected the arena_l1 fallback, got %s" % [info.id, played.resource_path])
		var stream: AudioStreamSynchronized = music.get_sync_stream()
		if stream == null or stream.stream_count != 5:
			fail("%s: expected 5 synchronized layers" % info.id)
		else:
			for i: int in range(5):
				if stream.get_sync_stream(i) == null:
					fail("%s: layer %d has no stream" % [info.id, i])
		_cleanup(tree, scene)


func test_folder_files_win_over_the_fallback() -> void:
	# A set whose folder is complete plays itself (arena_l1's folder stands in for Suno files).
	var own: Resource = TrackSetScript.new()
	own.set(&"audio_folder", "res://audio/music/arena_l1")
	own.set(&"fallback", null)
	if not own.call(&"has_audio"):
		fail("folder with all five files should count as audio")
	var resolved: Resource = own.call(&"resolve")
	if resolved != own:
		fail("a set with its files must resolve to itself")
	elif resolved.get("ambience") == null or (resolved.get("wave_layers") as Array).size() != 3 or resolved.get("rage_peak") == null:
		fail("files were not loaded from the folder")
	# A folder with only some files falls back as a whole (no mixed tempos).
	var partial: Resource = TrackSetScript.new()
	partial.set(&"audio_folder", "res://audio/music/arena_l1_missing")
	partial.set(&"fallback", load(L1_SET))
	if (partial.call(&"resolve") as Resource).resource_path != L1_SET:
		fail("incomplete folder must fall back to arena_l1")


func test_arenas_switch_at_lock_in_and_back_on_clear() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for info: Dictionary in ARENAS:
		var scene: Node = await _load_scene(tree, info.scene)
		var music: CombatMusicScript = scene.get_node("CombatMusic")
		var arena: Node = scene.get_node("Arena")
		var id: StringName = info.id
		if arena.call("resolved_arena_id") != id:
			fail("%s: arena id is %s" % [id, str(arena.call("resolved_arena_id"))])
		arena.call("start_arena", scene.get_node("Player"))
		_assert_layers(music, [&"wave_1"], "%s lock-in" % id)
		arena.call("_start_wave", 1)
		_assert_layers(music, [&"wave_1", &"wave_2"], "%s wave 2" % id)
		arena.call("_start_wave", 2)
		_assert_layers(music, [&"wave_1", &"wave_2", &"wave_3"], "%s wave 3" % id)
		Events.rage_activated.emit()
		_assert_layers(music, [&"rage_peak"], "%s rage" % id)
		Events.rage_ended.emit()
		_assert_layers(music, [&"wave_1", &"wave_2", &"wave_3"], "%s rage ended" % id)
		Events.arena_cleared.emit(id)
		_assert_layers(music, [], "%s clear" % id)
		music.advance_fades(1.0)
		if not music.get_audible_layers(0.001).is_empty():
			fail("%s: still audible 1 s after clear: %s" % [id, str(music.get_audible_layers(0.001))])
		if music.is_layer_active(&"ambience"):
			fail("%s: ambience stem became active" % id)
		_cleanup(tree, scene)


func _assert_layers(music: CombatMusicScript, expected: Array, context: String) -> void:
	var actual: Array[StringName] = music.get_active_layers()
	if Array(actual) != expected:
		fail("%s: expected layers %s, got %s" % [context, str(expected), str(actual)])


func _find_music(node: Node, found: Array[Node]) -> void:
	if node is CombatMusicScript:
		found.append(node)
	for child: Node in node.get_children():
		_find_music(child, found)


func _load_scene(tree: SceneTree, path: String) -> Node:
	var scene: Node = (load(path) as PackedScene).instantiate()
	tree.root.add_child(scene)
	for i: int in range(4):
		await tree.physics_frame
	return scene


func _cleanup(tree: SceneTree, scene: Node) -> void:
	tree.root.remove_child(scene)
	scene.free()
