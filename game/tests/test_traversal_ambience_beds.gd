extends RefCounted
## Headless tests for the Level 2 and Level 3 traversal beds (#487).

const AmbienceScript := preload("res://audio/ambience/traversal_ambience.gd")
const Beds := preload("res://audio/ambience/ambience_bed_synth.gd")
const Synth := preload("res://audio/ambience/ambience_synth.gd")

const DT: float = 1.0 / 60.0
const LEVELS: Dictionary = {
	"res://levels/level2/level_2.tscn": &"junkyard",
	"res://levels/level3/level_3.tscn": &"dead_street",
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _peak(wav: AudioStreamWAV) -> float:
	var top: float = 0.0
	for v: float in Synth.samples(wav):
		top = maxf(top, absf(v))
	return top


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
	for bed: StringName in [Beds.BED_OUTSKIRTS, Beds.BED_JUNKYARD, Beds.BED_DEAD_STREET]:
		var n: int = Beds.kinds(bed).size()
		if n < 2 or n > 4:
			fail("bed %s has %d one-shot layers, want 2-4" % [bed, n])
		for kind: StringName in Beds.kinds(bed):
			if Beds.streams(bed, kind).is_empty():
				fail("bed %s kind %s has no streams" % [bed, kind])


func test_beds_differ_and_stay_below_full_scale() -> void:
	var seen: Dictionary = {}
	for bed: StringName in [Beds.BED_OUTSKIRTS, Beds.BED_JUNKYARD, Beds.BED_DEAD_STREET]:
		var wind: AudioStreamWAV = Beds.streams(bed, &"wind")[0]
		if wind.loop_mode != AudioStreamWAV.LOOP_FORWARD:
			fail("%s wind does not loop" % bed)
		var peak: float = _peak(wind)
		if peak < 0.05 or peak > 0.95:
			fail("%s wind peak %.2f out of range" % [bed, peak])
		# A cheap fingerprint: sum of the first 2000 samples, rounded.
		var data: PackedFloat32Array = Synth.samples(wind)
		var sig: float = 0.0
		for i: int in range(2000, 6000):
			sig += absf(data[i] - data[i - 1])
		var key: int = int(sig * 100.0)
		if seen.has(key):
			fail("%s wind looks the same as %s" % [bed, seen[key]])
		seen[key] = bed
		for kind: StringName in Beds.kinds(bed):
			for wav: AudioStreamWAV in Beds.streams(bed, kind):
				var p: float = _peak(wav)
				if p < 0.1 or p > 0.95:
					fail("%s/%s peak %.2f out of range" % [bed, kind, p])


func test_new_beds_wind_loop_seam_has_no_click() -> void:
	for bed: StringName in [Beds.BED_JUNKYARD, Beds.BED_DEAD_STREET]:
		var data: PackedFloat32Array = Synth.samples(Beds.streams(bed, &"wind")[0])
		var biggest: float = 0.0
		for i: int in range(1, data.size()):
			biggest = maxf(biggest, absf(data[i] - data[i - 1]))
		if absf(data[0] - data[data.size() - 1]) > biggest:
			fail("%s loop seam click" % bed)


func test_fade_out_on_lock_in_and_back_on_clear_in_both_beds() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	for bed: StringName in [Beds.BED_JUNKYARD, Beds.BED_DEAD_STREET]:
		var node: AmbienceScript = load("res://audio/ambience/traversal_ambience.tscn").instantiate()
		node.bed = bed
		node.random_seed = 487
		tree.root.add_child(node)
		node.set_process(false)
		var wind: AudioStreamPlayer = node.get_wind_player()
		var full: float = wind.volume_db
		var played: Array[StringName] = []
		node.one_shot_played.connect(func(kind: StringName, _s: AudioStreamWAV, _d: float, _p: float, _a: Vector3) -> void:
			played.append(kind))
		for _i: int in range(int(300.0 / 0.1)):
			node.step(0.1)
		for kind: StringName in Beds.kinds(bed):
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
