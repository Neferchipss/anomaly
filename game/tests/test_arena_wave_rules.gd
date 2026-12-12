extends RefCounted

## Every arena scene in Levels 1 to 5 that has waves follows DESIGN → Arenas (Arena rules):
## 2 to 4 waves per arena; each wave advances at 20% (`advance_ratio_override` unset or 0.2,
## so `resolved_advance_ratio()` gives Tune's 0.2); at most 1 Herald and 1 Brute per wave,
## except Level 5 Furnace Foundry Wave 4, which may hold 2 Brutes.
## Arenas are discovered by file name (`l<level>_a<n>_*.tscn`), so a new arena is checked
## the moment it lands. Scenes with no waves are skipped. Prints the arenas it covered.

const ArenaWaveScript := preload("res://levels/arena/arena_wave.gd")
const ArenaWaveSpawnScript := preload("res://levels/arena/arena_wave_spawn.gd")

const LEVEL_DIRS: Array[String] = ["level1", "level2", "level3", "level4", "level5"]
const MIN_ARENAS := 7
const MIN_WAVES := 2
const MAX_WAVES := 4
const ADVANCE_RATIO := 0.2
const RATIO_EPSILON := 0.0001
const HERALD_SCENE := "res://enemies/herald/herald.tscn"
const BRUTE_SCENE := "res://enemies/brute/brute.tscn"
const MAX_HERALD_PER_WAVE := 1
const MAX_BRUTE_PER_WAVE := 1
const FURNACE_STEM := "l5_a1_furnace_foundry"
const FURNACE_BRUTE_WAVE := 4
const FURNACE_MAX_BRUTE := 2
## Scenes under levels/ that match the arena file name but are not arenas (same list as test_arena_pickups.gd).
const EXEMPT: Dictionary = {
	"l5_boss_heart": "boss stage: its waves are boss phases (test_l5_boss_phases)",
}

## Deliberate 0.25 advance ratios, decided 2026-12-12 (orchestrator): "stem:wave number" -> reason.
## Every other wave must advance at 0.2. Reasons come from the level READMEs.
const KNOWN_EXCEPTIONS: Dictionary = {
	"l3_a2_overpass_plaza:2": "0.25 so Wave 3 starts when the Claws die while the Brute lives (levels/level3/README.md, L3 A2 Wave 2)",
	"l5_a1_furnace_foundry:2": "0.25 so Brute #1 alone does not hold Wave 3 back (levels/level5/README.md, L5 A1 Wave 2)",
	"l5_a1_furnace_foundry:3": "0.25, documented with L5 A1 Waves 2 and 3 (levels/level5/README.md)",
}
const EXCEPTION_RATIO := 0.25

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_arena_wave_plan_follows_the_design() -> void:
	var covered: Array[String] = []
	var rows: Array[String] = []
	for path: String in _discover_arena_scenes():
		var row: String = _check_arena(path, covered)
		if not row.is_empty():
			rows.append(row)
	if covered.size() < MIN_ARENAS:
		fail("expected at least %d arenas with waves, found %d" % [MIN_ARENAS, covered.size()])
	rows.sort()
	print("arena wave rules         waves  bad ratio  max herald/wave  max brute/wave")
	for row: String in rows:
		print(row)
	print("arena wave rules covered %d arenas: %s" % [covered.size(), ", ".join(covered)])


## Returns a table row, or "" when the scene has no waves (not a wave arena).
func _check_arena(path: String, covered: Array[String]) -> String:
	var stem: String = path.get_file().get_basename()
	var packed: PackedScene = load(path) as PackedScene
	if packed == null:
		fail("%s: failed to load" % stem)
		return ""
	var scene: Node = packed.instantiate()
	var arena: Node = _find_arena(scene)
	var raw: Variant = arena.get("waves") if arena != null else null
	var waves: Array = raw if raw is Array else []
	scene.free()
	if waves.is_empty():
		return ""
	covered.append(stem)
	if waves.size() < MIN_WAVES or waves.size() > MAX_WAVES:
		fail("%s: %d waves, design says %d to %d" % [stem, waves.size(), MIN_WAVES, MAX_WAVES])
	var bad_ratios := 0
	var max_herald := 0
	var max_brute := 0
	for i: int in waves.size():
		var label := "%s wave %d" % [stem, i + 1]
		var wave: ArenaWaveScript = waves[i] as ArenaWaveScript
		if wave == null:
			fail("%s: empty wave slot" % label)
			continue
		var ratio: float = wave.resolved_advance_ratio()
		var want: float = ADVANCE_RATIO
		if KNOWN_EXCEPTIONS.has("%s:%d" % [stem, i + 1]):
			want = EXCEPTION_RATIO
		if absf(ratio - want) > RATIO_EPSILON:
			bad_ratios += 1
			fail("%s: advance ratio %.2f, design says %.2f" % [label, ratio, want])
		var heralds := 0
		var brutes := 0
		for spawn: ArenaWaveSpawnScript in wave.spawns:
			if spawn == null or not spawn.is_valid():
				continue
			var enemy_path: String = spawn.enemy_scene.resource_path
			if enemy_path == HERALD_SCENE:
				heralds += spawn.count
			elif enemy_path == BRUTE_SCENE:
				brutes += spawn.count
		var brute_cap: int = MAX_BRUTE_PER_WAVE
		if stem == FURNACE_STEM and i + 1 == FURNACE_BRUTE_WAVE:
			brute_cap = FURNACE_MAX_BRUTE
		if heralds > MAX_HERALD_PER_WAVE:
			fail("%s: %d Heralds, design allows %d per wave" % [label, heralds, MAX_HERALD_PER_WAVE])
		if brutes > brute_cap:
			fail("%s: %d Brutes, design allows %d" % [label, brutes, brute_cap])
		max_herald = maxi(max_herald, heralds)
		max_brute = maxi(max_brute, brutes)
	return "%-24s %5d  %9d  %15d  %14d" % [stem, waves.size(), bad_ratios, max_herald, max_brute]


## The Arena controller is a child node (usually named "Arena"); find the first node that has the wave API.
func _find_arena(node: Node) -> Node:
	if node.has_method("get_wave_count") and node.get("waves") is Array:
		return node
	for child: Node in node.get_children():
		var found: Node = _find_arena(child)
		if found != null:
			return found
	return null


func _discover_arena_scenes() -> Array[String]:
	var out: Array[String] = []
	var re := RegEx.new()
	re.compile("^l[1-5]_a[0-9]_[a-z0-9_]+\\.tscn$")
	for dir_name: String in LEVEL_DIRS:
		var dir_path := "res://levels/%s" % dir_name
		for file: String in DirAccess.get_files_at(dir_path):
			var stem: String = file.get_basename()
			if re.search(file) == null or stem.ends_with("_proof") or EXEMPT.has(stem):
				continue
			out.append("%s/%s" % [dir_path, file])
	out.sort()
	return out
