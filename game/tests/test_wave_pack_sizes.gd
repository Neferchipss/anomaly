extends RefCounted
## #1565: DESIGN.md enemy roster: the Jackal Pouncer comes "2–3 circle at 8–12 m" and the Scrap Kite
## "1–3 orbit 6–12 m high". Every wave file (`res://levels/level*/l*_wave_*.tres`) holds at most 3 of
## each. Claw pack sizes are not checked here.

const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")

const LEVELS_DIR := "res://levels"
const POUNCER_SCENE := "res://enemies/jackal_pouncer/jackal_pouncer.tscn"
const KITE_SCENE := "res://enemies/scrap_kite/scrap_kite.tscn"
const MAX_PER_WAVE := 3

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_no_wave_holds_more_than_three_pouncers_or_kites() -> void:
	var files: Array[String] = _wave_files()
	if files.is_empty():
		fail("no wave files found under %s/level*/" % LEVELS_DIR)
		return
	for path: String in files:
		var wave := load(path) as ArenaWaveScript
		if wave == null:
			fail("%s did not load as an ArenaWave" % path)
			continue
		var counts: Dictionary = {POUNCER_SCENE: 0, KITE_SCENE: 0}
		for spawn: ArenaWaveSpawnScript in wave.spawns:
			if spawn == null or spawn.enemy_scene == null:
				continue
			var scene_path: String = spawn.enemy_scene.resource_path
			if counts.has(scene_path):
				counts[scene_path] = int(counts[scene_path]) + spawn.count
		for scene_path: String in counts:
			if int(counts[scene_path]) > MAX_PER_WAVE:
				fail("%s holds %d of %s, at most %d" % [path, counts[scene_path], scene_path.get_file(), MAX_PER_WAVE])
	print("test_wave_pack_sizes: checked %d wave files" % files.size())


## Every `l*_wave_*.tres` in each `level*` folder, sorted.
func _wave_files() -> Array[String]:
	var out: Array[String] = []
	for dir_name: String in DirAccess.get_directories_at(LEVELS_DIR):
		if not dir_name.begins_with("level"):
			continue
		var dir_path: String = LEVELS_DIR.path_join(dir_name)
		for file_name: String in DirAccess.get_files_at(dir_path):
			# Exported builds list remapped resources; the source name is what counts here.
			var name: String = file_name.trim_suffix(".remap")
			if name.begins_with("l") and name.contains("_wave_") and name.ends_with(".tres"):
				out.append(dir_path.path_join(name))
	out.sort()
	return out
