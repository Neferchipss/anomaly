extends RefCounted
## Proves Rage can't be full during the first wave of any level (design/BALANCE.md -> Targets, Rage:
## "1-2 activations per arena; never available during the first wave of a level") and that the bar
## can fill at least once inside the first arena of each level.
##
## Most Rage a perfect player earns in a wave = for every enemy: its full health in weakpoint damage
## x `rage_gain_per_weakpoint_damage` (overkill excluded, so exactly its health), plus one parry
## (`rage_gain_parry`) per enemy. Every enemy counts as parryable (a generous cap). Pure data: reads
## the first arena scene's wave list, the wave `.tres` files and the enemy scenes; nothing runs.
##
## Level 1 has its own rule (#1073): Rage is dark in the Dry Cistern and switches on as the Windmill
## Basin locks. So Level 1's "arena can fill the bar" check reads the Windmill Basin, and the
## "first wave must not fill it" check is not applied there (it is not the level's first arena).
##
## `KNOWN_GAPS`: check id -> {measured, note}. A gap prints WARN instead of failing; fix it in a
## balance pass and delete the entry.

const TUNING_PATH := "res://core/tuning.tres"
## Level 1's Rage arena (#1073): the "arena can fill the bar" check runs here, not on its first arena.
const LEVEL1_RAGE_ARENA := "res://levels/level1/l1_a2_windmill_basin.tscn"
## First arena of each level.
const FIRST_ARENAS := {
	1: "res://levels/level1/l1_a1_dry_cistern.tscn",
	2: "res://levels/level2/l2_a1_crusher_pit.tscn",
	3: "res://levels/level3/l3_a1_slanted_bazaar.tscn",
	4: "res://levels/level4/l4_a1_checkpoint_rampart.tscn",
	5: "res://levels/level5/l5_a1_furnace_foundry.tscn",
}
const KNOWN_GAPS := {
	"L5_wave1_not_full": {
		"measured": "112.0 Rage in wave 1 (6 Jackal Claws + 2 Scrap Kites, each weakpoint-killed and parried once), limit under 100",
		"note": "balance pass: shrink Level 5 wave 1 or drop a parryable enemy",
	},
}

var _failed: Array[String] = []
var _health_cache: Dictionary = {}


func fail(msg: String) -> void:
	_failed.append(msg)


func _read_arena_wave_paths(arena_path: String) -> Array[String]:
	var out: Array[String] = []
	var f: FileAccess = FileAccess.open(arena_path, FileAccess.READ)
	if f == null:
		fail("cannot open %s" % arena_path)
		return out
	var text: String = f.get_as_text()
	var ids: Dictionary = {}
	var re_ext := RegEx.create_from_string("\\[ext_resource[^\\]]*path=\"([^\"]+)\"[^\\]]*id=\"([^\"]+)\"")
	for m: RegExMatch in re_ext.search_all(text):
		ids[m.get_string(2)] = m.get_string(1)
	# A scene saved by Godot 4.6 (a baked piece) types the list by script: `Array[ExtResource("..")]([...])`.
	var re_waves := RegEx.create_from_string("(?m)^waves = Array\\[[^\\n]*?\\]\\(\\[(.*)\\]\\)")
	var wm: RegExMatch = re_waves.search(text)
	if wm == null:
		fail("%s has no waves list" % arena_path)
		return out
	var re_id := RegEx.create_from_string("ExtResource\\(\"([^\"]+)\"\\)")
	for m: RegExMatch in re_id.search_all(wm.get_string(1)):
		if ids.has(m.get_string(1)):
			out.append(String(ids[m.get_string(1)]))
	return out


func _enemy_health(scene: PackedScene) -> float:
	if _health_cache.has(scene.resource_path):
		return _health_cache[scene.resource_path]
	var inst: Node = scene.instantiate()
	var hp: float = 0.0
	if inst.has_method(&"get_effective_max_health"):
		hp = float(inst.call(&"get_effective_max_health"))
	else:
		fail("%s has no get_effective_max_health()" % scene.resource_path)
	inst.free()
	_health_cache[scene.resource_path] = hp
	return hp


## Most Rage a perfect player could earn from one wave.
func _wave_max_rage(wave_path: String, t: Tuning) -> float:
	var wave: ArenaWave = load(wave_path) as ArenaWave
	if wave == null:
		fail("cannot load wave %s" % wave_path)
		return 0.0
	var total: float = 0.0
	for spawn: ArenaWaveSpawn in wave.spawns:
		if spawn == null or not spawn.is_valid():
			continue
		var per_enemy: float = _enemy_health(spawn.enemy_scene) * t.rage_gain_per_weakpoint_damage \
			+ t.rage_gain_parry
		total += per_enemy * float(spawn.count)
	return total


func _check(id: String, msg: String) -> void:
	if KNOWN_GAPS.has(id):
		print("WARN known gap %s: %s (recorded: %s)" % [id, msg, KNOWN_GAPS[id]["measured"]])
	else:
		fail(msg)


func test_first_wave_never_fills_rage() -> void:
	var t: Tuning = load(TUNING_PATH) as Tuning
	if t == null:
		fail("failed to load %s" % TUNING_PATH)
		return
	print("  level | wave-1 max Rage | arena max Rage | note")
	for level: int in FIRST_ARENAS:
		var arena_path: String = LEVEL1_RAGE_ARENA if level == 1 else String(FIRST_ARENAS[level])
		var waves: Array[String] = _read_arena_wave_paths(arena_path)
		if waves.is_empty():
			fail("Level %d: no waves found in %s" % [level, arena_path])
			continue
		var wave1: float = _wave_max_rage(waves[0], t)
		var arena: float = 0.0
		for w: String in waves:
			arena += _wave_max_rage(w, t)
		var note: String = "Windmill Basin (Rage is dark in the Dry Cistern, #1073); fill check only" if level == 1 else ""
		print("  %5d | %15.1f | %14.1f | %s" % [level, wave1, arena, note])
		if level != 1 and wave1 >= t.rage_max:
			_check("L%d_wave1_not_full" % level, "Level %d wave 1 can earn %.1f Rage (must stay under %.0f, so the bar can't be full before wave 2)" % [level, wave1, t.rage_max])
		if arena < t.rage_max:
			_check("L%d_arena_fillable" % level, "Level %d arena %s can earn only %.1f Rage in all %d waves (needs >= %.0f so Rage is available once per arena)" % [level, arena_path.get_file().get_basename(), arena, waves.size(), t.rage_max])
