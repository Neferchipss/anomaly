extends RefCounted

const WAVES := [
	"res://levels/level1/l1_a2_wave_1.tres",
	"res://levels/level1/l1_a2_wave_2.tres",
	"res://levels/level1/l1_a2_wave_3.tres",
]

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_l1_a2_waves_stay_within_packs_of_seven() -> void:
	var total: int = 0
	var counts: Array[int] = []
	for path: String in WAVES:
		var wave: Resource = load(path)
		if wave == null:
			fail("could not load %s" % path)
			continue
		var n: int = int(wave.call("total_count"))
		counts.append(n)
		total += n
		if n > 7:
			fail("%s has %d enemies, cap is 7" % [path, n])
		for spawn in wave.get("spawns"):
			if spawn.get("spawn_marker_names").is_empty():
				fail("%s has a spawn with no marker names" % path)
	print("L1 A2 wave counts: %s, total %d" % [str(counts), total])
	if total != 21:
		fail("L1 A2 waves total %d Claws, expected 21" % total)
