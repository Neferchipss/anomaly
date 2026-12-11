extends RefCounted
## Headless test for the enemy debut schedule (Task #751): Kites debut in Level 2 Arena 2
## (1 in Wave 2, 2 in Wave 3) and Level 3 Arena 1 Wave 3 (1); none before L2 A2; Level 4
## Arena 2 Wave 3 is Brute 1 + Herald 1 + 2 escorts. Every marker a wave names must exist
## in its arena scene (resolved the way Arena._resolve_markers_for_entry does).

const KITE := "scrap_kite"
const BRUTE := "brute.tscn"
const HERALD := "herald.tscn"

const ARENAS: Dictionary = {
	"l2_a2": "res://levels/level2/l2_a2_hanging_derrick.tscn",
	"l3_a1": "res://levels/level3/l3_a1_slanted_bazaar.tscn",
	"l4_a2": "res://levels/level4/l4_a2_killing_yard.tscn",
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _wave(id: String) -> Resource:
	var level: String = id.substr(1, 1)
	var path: String = "res://levels/level%s/%s.tres" % [level, id]
	var wave: Resource = load(path)
	if wave == null:
		fail("cannot load %s" % path)
	return wave


func _count(wave: Resource, needle: String) -> int:
	var n: int = 0
	for spawn: Resource in wave.spawns:
		if spawn.enemy_scene.resource_path.contains(needle):
			n += spawn.count
	return n


func _total(wave: Resource) -> int:
	var n: int = 0
	for spawn: Resource in wave.spawns:
		n += spawn.count
	return n


func _table(id: String, wave: Resource) -> String:
	var parts: PackedStringArray = []
	for spawn: Resource in wave.spawns:
		parts.append("%d %s" % [spawn.count, spawn.enemy_scene.resource_path.get_file().get_basename()])
	return "%s: %s (total %d)" % [id, ", ".join(parts), _total(wave)]


func test_kite_counts_and_wave_tables() -> void:
	var expected: Dictionary = {}
	expected["l2_a2_wave_1"] = 0
	expected["l2_a2_wave_2"] = 1
	expected["l2_a2_wave_3"] = 2
	expected["l3_a1_wave_3"] = 1
	for id: String in expected:
		var wave: Resource = _wave(id)
		if wave == null:
			continue
		if _count(wave, KITE) != int(expected[id]):
			fail("%s should have %d Kites, has %d" % [id, int(expected[id]), _count(wave, KITE)])
	for id: String in ["l2_a2_wave_1", "l2_a2_wave_2", "l2_a2_wave_3", "l3_a1_wave_3", "l4_a2_wave_3"]:
		var w: Resource = _wave(id)
		if w != null:
			print("[wave table] ", _table(id, w))


func test_no_kite_before_l2_a2() -> void:
	var ids: Array[String] = ["l2_a1_wave_1", "l2_a1_wave_2", "l2_a1_wave_3", "l2_a2_wave_1",
		"l1_a1_wave_1", "l1_a1_wave_2", "l1_a2_wave_1", "l1_a2_wave_2", "l1_a2_wave_3"]
	for id: String in ids:
		var wave: Resource = _wave(id)
		if wave != null and _count(wave, KITE) > 0:
			fail("%s must not contain a Kite (debut is L2 A2)" % id)


func test_l4_a2_wave_3_is_brute_herald_and_two_escorts() -> void:
	var wave: Resource = _wave("l4_a2_wave_3")
	if wave == null:
		return
	if _count(wave, BRUTE) != 1:
		fail("l4_a2_wave_3 needs exactly 1 Brute, has %d" % _count(wave, BRUTE))
	if _count(wave, HERALD) != 1:
		fail("l4_a2_wave_3 needs exactly 1 Herald, has %d" % _count(wave, HERALD))
	var others: int = _total(wave) - _count(wave, BRUTE) - _count(wave, HERALD)
	if others != 2:
		fail("l4_a2_wave_3 needs exactly 2 other enemies, has %d" % others)


func test_every_spawn_marker_exists_in_arena_scene() -> void:
	var checks: Dictionary = {}
	checks["l2_a2"] = ["l2_a2_wave_1", "l2_a2_wave_2", "l2_a2_wave_3"]
	checks["l3_a1"] = ["l3_a1_wave_3"]
	checks["l4_a2"] = ["l4_a2_wave_3"]
	for key: String in checks:
		var packed: PackedScene = load(ARENAS[key]) as PackedScene
		if packed == null:
			fail("cannot load %s" % ARENAS[key])
			continue
		var root: Node = packed.instantiate()
		var points: Node = root.get_node_or_null("Arena/SpawnPoints")
		if points == null:
			fail("%s has no Arena/SpawnPoints" % key)
			root.free()
			continue
		var arena: Node = points.get_parent()
		for id: String in checks[key]:
			var wave: Resource = _wave(id)
			if wave == null:
				continue
			for spawn: Resource in wave.spawns:
				for marker: StringName in spawn.spawn_marker_names:
					var found: Node = points.get_node_or_null(NodePath(String(marker)))
					if found == null:
						found = arena.get_node_or_null(NodePath(String(marker)))
					if not (found is Marker3D):
						fail("%s: marker '%s' not found in %s" % [id, marker, key])
		root.free()
