extends RefCounted
## Headless tests for the Level 2 and Level 3 traversal beds (#487).

const AmbienceScript := preload("res://audio/ambience/traversal_ambience.gd")

const DT: float = 1.0 / 60.0
const LEVELS: Dictionary = {
	"res://levels/level2/level_2.tscn": &"junkyard",
	"res://levels/level3/level_3.tscn": &"outpost",
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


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


func test_each_bed_has_two_to_four_one_shot_layers() -> void:
	for bed: StringName in AmbienceScript.BEDS:
		if bed == &"boss": # the boss hall is the loop alone, under the boss fight
			continue
		var shots: Array = AmbienceScript.BEDS[bed]["shots"]
		if shots.size() < 2 or shots.size() > 4:
			fail("bed %s has %d one-shot layers, want 2-4" % [bed, shots.size()])
		for id: StringName in shots:
			if AmbienceScript.load_takes(id).is_empty():
				fail("bed %s id %s has no takes" % [bed, id])


func test_beds_differ() -> void:
	var seen: Dictionary = {}
	for bed: StringName in AmbienceScript.BEDS:
		var takes: Array = AmbienceScript.load_takes(AmbienceScript.BEDS[bed]["loop"])
		if takes.is_empty():
			fail("%s has no loop file" % bed)
			continue
		var key: String = "%.3f" % (takes[0] as AudioStream).get_length() + (takes[0] as AudioStream).resource_path
		if seen.has(key):
			fail("%s uses the same loop as %s" % [bed, seen[key]])
		seen[key] = bed


func test_fade_out_on_lock_in_and_back_on_clear_in_both_beds() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for bed: StringName in [&"junkyard", &"dead_street"]:
		var node: AmbienceScript = load("res://audio/ambience/traversal_ambience.tscn").instantiate()
		node.bed = bed
		node.random_seed = 487
		tree.root.add_child(node)
		node.set_process(false)
		var wind: AudioStreamPlayer = node.get_wind_player()
		var full: float = wind.volume_db
		var played: Array[StringName] = []
		node.one_shot_played.connect(func(kind: StringName, _s: AudioStream, _d: float, _p: float, _a: Vector3) -> void:
			played.append(kind))
		for _i: int in range(int(300.0 / 0.1)):
			node.step(0.1)
		for kind: StringName in AmbienceScript.BEDS[bed]["shots"]:
			if not played.has(kind):
				fail("%s: %s never played in 5 min" % [bed, kind])
		Events.arena_started.emit(&"test_487")
		for _i: int in range(int(2.0 / DT)):
			node.step(DT)
		if not is_equal_approx(wind.volume_db, AmbienceScript.SILENT_DB):
			fail("%s: not silent 2 s after arena_started (%.1f dB)" % [bed, wind.volume_db])
		var before: int = played.size()
		for _i: int in range(int(30.0 / DT)):
			node.step(DT)
		if played.size() != before:
			fail("%s: one-shots played during a fight" % bed)
		Events.arena_cleared.emit(&"test_487")
		for _i: int in range(int(4.0 / DT)):
			node.step(DT)
		if not is_equal_approx(wind.volume_db, full):
			fail("%s: not back to %.1f dB after clear (%.1f)" % [bed, full, wind.volume_db])
		node.get_parent().remove_child(node)
		node.free()
