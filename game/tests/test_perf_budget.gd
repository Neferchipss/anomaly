extends RefCounted
## Perf budget ratchet (#777). Runs headless, no GPU: it counts what a scene WOULD cost the renderer.
##
## How the ratchet works
## - BUDGET is the target per piece kind (arena / corridor / boss / level). Every scene must end up under it.
## - KNOWN_OVER lists the scenes that are over budget TODAY, with today's measured number per counter. It lives
##   one small file per scene in game/tests/perf_budgets/ (so two perf fixes never edit the same lines).
##   A scene passes while each counter is at or under its allowlisted number. It FAILS if a counter goes
##   more than GROWTH_TOLERANCE (10%) above it (the game got heavier; the message prints the number to paste),
##   or if a scene within budget goes over it, or if an entry is stale (the counter is now within BUDGET, or the
##   scene is gone): then the entry must be deleted.
## - The same pattern covers enemy scenes (ENEMY_KNOWN_OVER) and arena+wave scenes (ARENA_WAVE_KNOWN_OVER; same
##   folder), and texture imports (KNOWN_LOSSLESS,
##   KNOWN_OVERSIZE), project / export settings (KNOWN_SETTING_GAPS) and runtime synthesis (KNOWN_SYNTH_CALLERS).
##
## How a perf task removes its entries
## 1. Make the speed-up. 2. Run this test: it prints "NOTE: lower ..." lines for every number that dropped and
##    "stale" failures for every counter now within budget. 3. Lower the numbers / delete the entries it names (edit the scene's file in game/tests/perf_budgets/)
##    (never raise one: a raise needs a reason in the PR). The numbers can only go down.
##
## Enemy scenes are counted at their FARTHEST mesh LOD (#1323): a wave of enemies is mostly far away, and the
## Claw, Pouncer, Kite and Herald build their lower LODs in `EnemyLod` (Godot's mesh LOD, same surfaces and
## ink hull, so no outline swap). Close up they draw the approved full mesh. Arena / level scenes count full meshes.
##
## Print today's numbers as per-file JSON for game/tests/perf_budgets/:  PERF_MEASURE=1 godot --headless ... run_all.gd

## A piece already over budget may grow by up to this fraction over its allowlisted number before the test
## fails, so legitimate level / boss work does not force every PR to edit the allowlist. A piece at or under
## budget that goes over it fails at once. Shrinking is always welcome (and noted).
const GROWTH_TOLERANCE := 0.10

const LEVEL_GLOB_DIR := "res://levels"
const ENEMY_DIR := "res://enemies"

## Counter names (keys of a measurement and of BUDGET / KNOWN_OVER entries).
const COUNTERS: Array[String] = [
	"draw_items", "tris", "casters", "csg_nodes", "trimesh", "omni_spot", "shadowed_lights",
	"hull_passes", "cpu_particles", "dir_splits", "dir_distance", "decals", "gpu_particles",
]

## Target per piece kind. Missing key = no limit for that kind.
const BUDGET := {
	"arena": {"draw_items": 1500, "tris": 250000},
	"corridor": {"draw_items": 800, "tris": 120000},
	"boss": {"draw_items": 1000},
	# Assembled level_N.tscn (all its pieces together). Not in the audit's table: sized as a few pieces' worth.
	"level": {"draw_items": 3000, "tris": 400000, "casters": 600, "trimesh": 20, "omni_spot": 30,
		"hull_passes": 800, "cpu_particles": 1200, "decals": 256, "gpu_particles": 1200},
}
## Same for every kind.
const BUDGET_ALL := {
	"shadowed_lights": 0, "omni_spot": 6, "hull_passes": 400, "casters": 300, "csg_nodes": 0, "trimesh": 10,
	"dir_splits": 2, "dir_distance": 60, "cpu_particles": 600,
	# #1223: Decal nodes (the gore pool alone allows 48) and GPUParticles3D particles (sum of `amount`).
	"decals": 64, "gpu_particles": 600,
}

## #1223: an arena plus its biggest wave (every enemy of the wave with the most enemies, added to the arena)
## is held to the design's arena budget (`BUDGET["arena"]`) and to its own limit below.
const ARENA_WAVE_COUNTERS: Array[String] = ["draw_items", "tris", "casters", "cpu_particles", "gpu_particles", "decals"]
## Per arena: measured arena+wave value plus 10% (paste from PERF_MEASURE=1).
const ARENA_WAVE_LIMITS := {
	"res://levels/level1/l1_a1_dry_cistern.tscn": {"draw_items": 1128, "tris": 162483},
	"res://levels/level1/l1_a2_windmill_basin.tscn": {"draw_items": 1047, "tris": 209442},
	"res://levels/level2/l2_a1_crusher_pit.tscn": {"draw_items": 1019, "tris": 174006},
	"res://levels/level2/l2_a2_hanging_derrick.tscn": {"draw_items": 1391, "tris": 234726},
	"res://levels/level3/l3_a1_slanted_bazaar.tscn": {"draw_items": 2533, "tris": 350391},
	"res://levels/level3/l3_a2_overpass_plaza.tscn": {"draw_items": 2057, "tris": 226388},
	"res://levels/level4/l4_a1_checkpoint_rampart.tscn": {"draw_items": 444, "tris": 116804},
	"res://levels/level4/l4_a2_killing_yard.tscn": {"draw_items": 1194, "tris": 499490},
	"res://levels/level5/l5_a1_furnace_foundry.tscn": {"draw_items": 831, "tris": 236207},
}

const ENEMY_BUDGET := {"tris": 8000, "draw_items": 16, "omni_spot": 1}

## The known-over numbers (tables KNOWN_OVER, ENEMY_KNOWN_OVER, ARENA_WAVE_KNOWN_OVER) live one file per scene in
## BUDGET_DIR: {"table": ..., "scene": "res://...", "counters": {...}, "note": optional}. Read once per test run.
## KNOWN_OVER: scenes over budget today. ENEMY_KNOWN_OVER: enemy scenes over ENEMY_BUDGET. ARENA_WAVE_KNOWN_OVER:
## arena+biggest-wave scenes over the design's arena budget (same 10% growth rule). Remove entries as they are fixed.
const BUDGET_DIR := "res://tests/perf_budgets"
const BUDGET_TABLES: Array[String] = ["KNOWN_OVER", "ENEMY_KNOWN_OVER", "ARENA_WAVE_KNOWN_OVER"]
## Textures a .glb / .tscn / .tres uses that are still Lossless (compress/mode 0). Remove when re-imported.
const KNOWN_LOSSLESS: Array[String] = [
	"res://art/enemies/herald/herald_herald_albedo.png",
	"res://art/enemies/herald/herald_herald_horn_albedo.png",
	"res://art/enemies/herald/herald_herald_normal.png",
	"res://art/enemies/herald/herald_herald_orm.png",
	"res://art/enemies/jackal_claw/jackal_claw_jackal_claw_albedo.png",
	"res://art/enemies/jackal_claw/jackal_claw_jackal_claw_normal.png",
	"res://art/enemies/jackal_claw/jackal_claw_jackal_claw_orm.png",
	"res://art/enemies/jackal_pouncer/jackal_pouncer_jackal_pouncer_albedo.png",
	"res://art/enemies/jackal_pouncer/jackal_pouncer_jackal_pouncer_normal.png",
	"res://art/enemies/jackal_pouncer/jackal_pouncer_jackal_pouncer_orm.png",
	"res://art/enemies/scrap_kite/scrap_kite_scrap_kite_albedo.png",
	"res://art/enemies/scrap_kite/scrap_kite_scrap_kite_normal.png",
	"res://art/enemies/scrap_kite/scrap_kite_scrap_kite_orm.png",
	"res://art/env/kit_base08/textures/b08_orange_grunge.png",
	"res://art/env/kit_base08/textures/b08_slate.png",
	"res://art/env/kit_base08/textures/b08_trim_normal.png",
]

## Textures over 1024 px under art/enemies/ (boss excluded).
const KNOWN_OVERSIZE: Array[String] = [
	"res://art/enemies/herald/herald_herald_albedo.png",
	"res://art/enemies/herald/herald_herald_horn_albedo.png",
	"res://art/enemies/herald/herald_herald_normal.png",
	"res://art/enemies/herald/herald_herald_orm.png",
	"res://art/enemies/jackal_claw/jackal_claw_jackal_claw_albedo.png",
	"res://art/enemies/jackal_claw/jackal_claw_jackal_claw_normal.png",
	"res://art/enemies/jackal_claw/jackal_claw_jackal_claw_orm.png",
	"res://art/enemies/jackal_pouncer/jackal_pouncer_jackal_pouncer_albedo.png",
	"res://art/enemies/jackal_pouncer/jackal_pouncer_jackal_pouncer_normal.png",
	"res://art/enemies/jackal_pouncer/jackal_pouncer_jackal_pouncer_orm.png",
	"res://art/enemies/scrap_kite/scrap_kite_scrap_kite_albedo.png",
	"res://art/enemies/scrap_kite/scrap_kite_scrap_kite_normal.png",
	"res://art/enemies/scrap_kite/scrap_kite_scrap_kite_orm.png",
]

## Project / export-preset gaps present today. Ids: "dir_shadow_size_web", "soft_shadow_web",
## "export_exclude_tests", "export_exclude_dev", "export_exclude_proof".
const KNOWN_SETTING_GAPS: Array[String] = [
	"dir_shadow_size_web",
	"soft_shadow_web",
	"export_exclude_tests",
	"export_exclude_dev",
	"export_exclude_proof",
]

## Gameplay scripts that call a *_sfx_synth.gd build / get_stream today (synthesis should happen at load time
## in one singleton instead). Remove when moved.
const KNOWN_SYNTH_CALLERS: Array[String] = [
	"res://audio/skills/skill_sfx.gd",
]

var _failed: Array[String] = []
var _tables: Dictionary = {}  # table name -> {scene path -> {counter -> number}}
var _table_files: Dictionary = {}  # table name -> {scene path -> file name}
var budget_dir: String = BUDGET_DIR


func fail(msg: String) -> void:
	_failed.append(msg)


## The scene -> counters dictionary of one table, loading the budget files on first use.
func _known(table: String) -> Dictionary:
	if _tables.is_empty():
		_load_budget_files()
	return _tables.get(table, {})


## Reads every *.json in budget_dir. A malformed file, an unknown table, a missing scene or a scene that two files
## claim fails the test with the file name.
func _load_budget_files() -> void:
	for t: String in BUDGET_TABLES:
		_tables[t] = {}
		_table_files[t] = {}
	var files: PackedStringArray = DirAccess.get_files_at(budget_dir)
	if files.is_empty():
		fail("%s: no budget files found" % budget_dir)
	var names: Array = Array(files)
	names.sort()
	for fname: String in names:
		if not fname.ends_with(".json"):
			continue
		var text: String = FileAccess.get_file_as_string("%s/%s" % [budget_dir, fname])
		var data: Variant = JSON.parse_string(text)
		if not (data is Dictionary):
			fail("%s/%s: malformed budget file (not a JSON object)" % [budget_dir, fname])
			continue
		var d: Dictionary = data
		var table: String = str(d.get("table", ""))
		if not BUDGET_TABLES.has(table):
			fail("%s/%s: unknown table '%s' (expected one of %s)" % [budget_dir, fname, table, ", ".join(BUDGET_TABLES)])
			continue
		var scene: String = str(d.get("scene", ""))
		if scene == "" or not (d.get("counters") is Dictionary):
			fail("%s/%s: malformed budget file (needs a scene and a counters object)" % [budget_dir, fname])
			continue
		if (_tables[table] as Dictionary).has(scene):
			fail("%s/%s: %s already has an entry for %s in %s" % [budget_dir, fname, table, scene, _table_files[table][scene]])
			continue
		_tables[table][scene] = d["counters"]
		_table_files[table][scene] = fname


## The file name a scene's budget entry lives in: res://levels/level3/level_3.tscn -> levels__level3__level_3.json
## (arena+wave entries get ".arena_wave" before ".json": a level can be in both tables).
func _budget_file_name(table: String, scene: String) -> String:
	var base: String = scene.trim_prefix("res://").get_basename().replace("/", "__")
	return base + (".arena_wave" if table == "ARENA_WAVE_KNOWN_OVER" else "") + ".json"


## What PERF_MEASURE prints per scene: the file name, then the JSON to put in it (paste-ready).
func _budget_file_text(table: String, scene: String, counters: Dictionary) -> String:
	return "%s/%s\n%s" % [BUDGET_DIR, _budget_file_name(table, scene), JSON.stringify({"table": table, "scene": scene, "counters": counters})]


## The budget file of a scene entry, for messages.
func _file_of(table: String, scene: String) -> String:
	_known(table)
	return "%s/%s" % [budget_dir, str((_table_files.get(table, {}) as Dictionary).get(scene, "<file>"))]


## True when PERF_MEASURE is set, or the runner got `-- --measure`: print today's numbers as paste-ready blocks.
func _measure_on() -> bool:
	return OS.get_environment("PERF_MEASURE") != "" or OS.get_cmdline_user_args().has("--measure")


# ----------------------------------------------------------------------------------------------
# Scene walk
# ----------------------------------------------------------------------------------------------

func test_level_scenes_within_budget() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var measuring: bool = _measure_on()
	var paths: Array[String] = _level_scene_paths()
	var measured_all := {}
	for path: String in paths:
		var m: Dictionary = await _measure_scene(tree, path)
		if m.is_empty():
			fail("%s: could not be loaded and instantiated" % path)
			continue
		measured_all[path] = m
		_check_scene(path, _kind_of(path), m)
	for known_path: String in _known("KNOWN_OVER"):
		if not measured_all.has(known_path):
			fail("%s: KNOWN_OVER has an entry for %s, but that scene no longer exists: delete the file" % [_file_of("KNOWN_OVER", known_path), known_path])
	if measuring:
		_print_measure_block("KNOWN_OVER", measured_all, true)


## #1223: 100 Decal nodes and a pile of GPUParticles3D must fail the budget; a handful must not.
func test_decal_and_gpu_particle_counters_fail_the_budget() -> void:
	var heavy := Node3D.new()
	for i: int in 100:
		heavy.add_child(Decal.new())
	for i: int in 5:
		var gp := GPUParticles3D.new()
		gp.amount = 200
		heavy.add_child(gp)
	var m: Dictionary = measure_tree(heavy)
	heavy.free()
	if int(m["decals"]) != 100 or int(m["gpu_particles"]) != 1000:
		fail("measure_tree should count 100 decals and 1000 GPU particles, got %s / %s" % [m["decals"], m["gpu_particles"]])
	var probe = get_script().new()
	probe._check_scene("res://levels/test/fake_arena.tscn", "arena", m)
	var text: String = " ".join(probe._failed)
	if not text.contains("decals is 100") or not text.contains("gpu_particles is 1000"):
		fail("100 decals + 1000 GPU particles should fail the arena budget, got: %s" % text)
	var light := Node3D.new()
	for i: int in 10:
		light.add_child(Decal.new())
	var small := GPUParticles3D.new()
	small.amount = 50
	light.add_child(small)
	var probe2 = get_script().new()
	probe2._check_scene("res://levels/test/fake_arena.tscn", "arena", measure_tree(light))
	light.free()
	if not probe2._failed.is_empty():
		fail("10 decals + 50 GPU particles should pass, got: %s" % " ".join(probe2._failed))


## A malformed budget file, an unknown table and a duplicate entry each fail with the file name.
func test_bad_budget_files_fail_with_their_file_name() -> void:
	var dir: String = "user://perf_budget_probe"
	DirAccess.make_dir_recursive_absolute(dir)
	for old: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute("%s/%s" % [dir, old])
	var files := {
		"good.json": '{"table": "KNOWN_OVER", "scene": "res://a.tscn", "counters": {"tris": 5}}',
		"broken_syntax.json": '{"table": "KNOWN_OVER", "scene": ',
		"wrong_table.json": '{"table": "NOPE", "scene": "res://b.tscn", "counters": {}}',
		"no_counters.json": '{"table": "KNOWN_OVER", "scene": "res://c.tscn"}',
		"zdup.json": '{"table": "KNOWN_OVER", "scene": "res://a.tscn", "counters": {"tris": 6}}',
	}
	for fname: String in files:
		var f := FileAccess.open("%s/%s" % [dir, fname], FileAccess.WRITE)
		f.store_string(files[fname])
		f.close()
	var probe = get_script().new()
	probe.budget_dir = dir
	var known: Dictionary = probe._known("KNOWN_OVER")
	var text: String = "\n".join(probe._failed)
	for bad: String in ["broken_syntax.json", "wrong_table.json", "no_counters.json", "zdup.json"]:
		if not text.contains(bad):
			fail("a bad budget file %s should fail naming the file, got: %s" % [bad, text])
	if not known.has("res://a.tscn") or int((known["res://a.tscn"] as Dictionary)["tris"]) != 5:
		fail("the good budget file should be loaded, got %s" % str(known))
	for fname: String in files:
		DirAccess.remove_absolute("%s/%s" % [dir, fname])


func test_arena_with_biggest_wave_within_budget() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var measured_all := {}
	var enemy_cache := {}
	for path: String in _level_scene_paths():
		if _kind_of(path) != "arena":
			continue
		var m: Dictionary = await _measure_scene(tree, path)
		if m.is_empty():
			fail("%s: could not be loaded and instantiated" % path)
			continue
		var wave_path: String = _biggest_wave_path(path)
		if wave_path == "":
			fail("%s: no *_wave_N.tres next to it" % path)
			continue
		var wave: Resource = load(wave_path)
		for spawn: Variant in (wave.get("spawns") as Array):
			var scene: PackedScene = (spawn as Resource).get("enemy_scene")
			var count: int = int((spawn as Resource).get("count"))
			if scene == null:
				continue
			if not enemy_cache.has(scene.resource_path):
				var inst: Node = scene.instantiate()
				tree.root.add_child(inst)
				await tree.process_frame
				enemy_cache[scene.resource_path] = measure_tree(inst) if is_instance_valid(inst) else {}
				if is_instance_valid(inst):
					tree.root.remove_child(inst)
					inst.free()
				await tree.process_frame
			var em: Dictionary = enemy_cache[scene.resource_path]
			for c: String in COUNTERS:
				if c in ["dir_splits", "dir_distance"] or not em.has(c):
					continue
				m[c] = int(m[c]) + int(em[c]) * count
		measured_all[path] = m
		_check_arena_wave(path, wave_path, m)
	for p: String in ARENA_WAVE_LIMITS:
		if not measured_all.has(p):
			fail("ARENA_WAVE_LIMITS has an entry for %s, but that arena (or its waves) no longer exists: remove it" % p)
	for p: String in _known("ARENA_WAVE_KNOWN_OVER"):
		if not measured_all.has(p):
			fail("%s: ARENA_WAVE_KNOWN_OVER has an entry for %s, but that arena no longer exists: delete the file" % [_file_of("ARENA_WAVE_KNOWN_OVER", p), p])
	var paths: Array = measured_all.keys()
	paths.sort()
	for p: String in paths:
		var parts: Array[String] = []
		for c: String in ARENA_WAVE_COUNTERS:
			parts.append("%s=%d" % [c, int(measured_all[p][c])])
		print("PERF_ARENA_WAVE %s %s" % [p.trim_prefix("res://levels/"), " ".join(parts)])
	if _measure_on():
		var lim: Array[String] = ["const ARENA_WAVE_LIMITS := {"]
		var over: Array[String] = []
		for p: String in paths:
			var parts2: Array[String] = []
			var over_counters := {}
			for c: String in ["draw_items", "tris"]:
				var v: int = int(measured_all[p][c])
				parts2.append("\"%s\": %d" % [c, _grow_limit(v)])
				if v > int(BUDGET["arena"][c]):
					over_counters[c] = v
			lim.append("\t\"%s\": {%s}," % [p, ", ".join(parts2)])
			if not over_counters.is_empty():
				over.append(_budget_file_text("ARENA_WAVE_KNOWN_OVER", p, over_counters))
		lim.append("}")
		print("PERF_MEASURE\n" + "\n".join(lim) + "\n" + "\n".join(over))


## The wave file of the same arena (`l1_a1_*.tscn` -> `l1_a1_wave_*.tres`) with the most enemies.
func _biggest_wave_path(arena_path: String) -> String:
	var prefix: String = arena_path.get_file().get_basename().substr(0, 5) + "_wave_"
	var best: String = ""
	var best_n: int = -1
	for f: String in DirAccess.get_files_at(arena_path.get_base_dir()):
		if f.begins_with(prefix) and f.ends_with(".tres"):
			var w: Resource = load("%s/%s" % [arena_path.get_base_dir(), f])
			var n: int = 0
			if w != null and w.has_method("total_count"):
				n = int(w.call("total_count"))
			if n > best_n:
				best_n = n
				best = "%s/%s" % [arena_path.get_base_dir(), f]
	return best


func _check_arena_wave(path: String, wave_path: String, m: Dictionary) -> void:
	var limits: Dictionary = ARENA_WAVE_LIMITS.get(path, {})
	var known: Dictionary = _known("ARENA_WAVE_KNOWN_OVER").get(path, {})
	if limits.is_empty():
		fail("%s (with %s): no ARENA_WAVE_LIMITS entry. Paste from PERF_MEASURE=1" % [path, wave_path.get_file()])
		return
	for c: String in limits:
		if int(m[c]) > int(limits[c]):
			fail("%s with its biggest wave (%s): %s is %d, over its limit %d" % [path, wave_path.get_file(), c, int(m[c]), int(limits[c])])
	var design: Dictionary = BUDGET["arena"]
	for c: String in design:
		var v: int = int(m[c])
		if known.has(c):
			if v <= int(design[c]):
				fail("%s with wave: %s is %d, within the arena budget %d, so its ARENA_WAVE_KNOWN_OVER entry is stale: remove it" % [path, c, v, int(design[c])])
			elif v > _grow_limit(int(known[c])):
				fail("%s with wave: %s is %d, more than 10%% over its allowlisted %d. Paste: \"%s\": %d" % [path, c, v, int(known[c]), c, v])
		elif v > int(design[c]):
			fail("%s with its biggest wave: %s is %d, over the arena budget %d (add to ARENA_WAVE_KNOWN_OVER)" % [path, c, v, int(design[c])])


func _grow_limit(allowed: int) -> int:
	return int(floor(allowed * (1.0 + GROWTH_TOLERANCE)))


func _check_scene(path: String, kind: String, m: Dictionary) -> void:
	var limits: Dictionary = BUDGET_ALL.duplicate()
	limits.merge(BUDGET.get(kind, {}), true)
	var known: Dictionary = _known("KNOWN_OVER").get(path, {})
	for counter: String in known:
		if not limits.has(counter) or not m.has(counter):
			fail("%s: KNOWN_OVER names unknown counter '%s'" % [path, counter])
	for counter: String in limits:
		var value: int = int(m[counter])
		var limit: int = int(limits[counter])
		if known.has(counter):
			var allowed: int = int(known[counter])
			if value <= limit:
				fail("%s: %s is %d, within the budget of %d, so its KNOWN_OVER entry (%d) is stale: remove it" % [path, counter, value, limit, allowed])
			elif value > _grow_limit(allowed):
				fail("%s: %s is %d, more than %d%% over its allowlisted %d (budget %d): the scene got heavier. Paste: \"%s\": %d" % [path, counter, value, int(GROWTH_TOLERANCE * 100), allowed, limit, counter, value])
			elif value < allowed:
				print("NOTE: lower KNOWN_OVER[%s].%s from %d to %d" % [path, counter, allowed, value])
		elif value > limit:
			fail("%s: %s is %d, over the budget of %d" % [path, counter, value, limit])


func _level_scene_paths() -> Array[String]:
	var out: Array[String] = []
	var dir: DirAccess = DirAccess.open(LEVEL_GLOB_DIR)
	if dir == null:
		return out
	var subs: PackedStringArray = dir.get_directories()
	subs.sort()
	for sub: String in subs:
		if not sub.begins_with("level"):
			continue
		var files: PackedStringArray = DirAccess.get_files_at("%s/%s" % [LEVEL_GLOB_DIR, sub])
		var sorted: Array = Array(files)
		sorted.sort()
		for f: String in sorted:
			if not f.ends_with(".tscn") or "proof" in f:
				continue
			var is_piece: bool = f.begins_with("l") and f.length() > 2 and f[1].is_valid_int() and f[2] == "_"
			var is_level: bool = f.begins_with("level_")
			if is_piece or is_level:
				out.append("%s/%s/%s" % [LEVEL_GLOB_DIR, sub, f])
	return out


func _kind_of(path: String) -> String:
	var f: String = path.get_file().get_basename()
	if f.begins_with("level_"):
		return "level"
	if "boss" in f:
		return "boss"
	var rx := RegEx.new()
	rx.compile("_a\\d")
	if rx.search(f) != null:
		return "arena"
	rx.compile("_c\\d")
	if rx.search(f) != null:
		return "corridor"
	return "corridor"


func _measure_scene(tree: SceneTree, path: String) -> Dictionary:
	var packed: Resource = load(path)
	if not (packed is PackedScene):
		return {}
	var inst: Node = (packed as PackedScene).instantiate()
	if inst == null:
		return {}
	tree.root.add_child(inst)
	await tree.process_frame
	await tree.process_frame
	var m: Dictionary = measure_tree(inst)
	tree.root.remove_child(inst)
	inst.free()
	await tree.process_frame
	return m


## Counts what the node's subtree would cost to render. Public so other tests can reuse it.
static func measure_tree(root: Node) -> Dictionary:
	var m := {}
	for c: String in COUNTERS:
		m[c] = 0
	_walk(root, m)
	return m


static func _walk(node: Node, m: Dictionary) -> void:
	# #779: a streamed-off piece (hidden and disabled) costs no draw and no update.
	if node is Node3D and not (node as Node3D).visible and node.process_mode == Node.PROCESS_MODE_DISABLED:
		return
	if node is CSGShape3D:
		m["csg_nodes"] += 1
		var csg := node as CSGShape3D
		if csg.is_root_shape():
			for entry: Variant in csg.get_meshes():
				if entry is Array and (entry as Array).size() >= 2 and (entry as Array)[1] is Mesh:
					var cm: Mesh = (entry as Array)[1]
					m["draw_items"] += cm.get_surface_count()
					m["tris"] += cm.get_faces().size() / 3
	elif node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			_count_mesh(mi, mi.mesh, 1, m)
	elif node is MultiMeshInstance3D:
		var mmi := node as MultiMeshInstance3D
		if mmi.multimesh != null and mmi.multimesh.mesh != null:
			_count_mesh(mmi, mmi.multimesh.mesh, 1, m, true)
	elif node is CollisionShape3D:
		if (node as CollisionShape3D).shape is ConcavePolygonShape3D:
			m["trimesh"] += 1
	elif node is DirectionalLight3D:
		var dl := node as DirectionalLight3D
		if dl.shadow_enabled:
			var splits: int = 1 if dl.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL else (2 if dl.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS else 4)
			m["dir_splits"] = maxi(int(m["dir_splits"]), splits)
			m["dir_distance"] = maxi(int(m["dir_distance"]), int(ceil(dl.directional_shadow_max_distance)))
	elif node is OmniLight3D or node is SpotLight3D:
		m["omni_spot"] += 1
		if (node as Light3D).shadow_enabled:
			m["shadowed_lights"] += 1
	elif node is CPUParticles3D:
		m["cpu_particles"] += (node as CPUParticles3D).amount
	elif node is GPUParticles3D:
		m["gpu_particles"] += (node as GPUParticles3D).amount
	elif node is Decal:
		m["decals"] += 1
	for child: Node in node.get_children():
		_walk(child, m)


## The enemies whose visuals build far LODs (`EnemyLod`); the boss and Brute still count their full meshes.
const FAR_LOD_ENEMIES: Array[String] = [
	"res://enemies/jackal_claw/jackal_claw.tscn", "res://enemies/jackal_pouncer/jackal_pouncer.tscn",
	"res://enemies/scrap_kite/scrap_kite.tscn", "res://enemies/herald/herald.tscn",
]

## True while one of those scenes is measured: meshes count their farthest LOD (see the header).
static var _count_far_lod: bool = false


static func _count_mesh(inst: GeometryInstance3D, mesh: Mesh, _unused: int, m: Dictionary, multi: bool = false) -> void:
	var mult: int = 1
	if multi:
		mult = maxi(1, (inst as MultiMeshInstance3D).multimesh.visible_instance_count if (inst as MultiMeshInstance3D).multimesh.visible_instance_count >= 0 else (inst as MultiMeshInstance3D).multimesh.instance_count)
	var surfaces: int = mesh.get_surface_count()
	var tris: int = EnemyLod.far_tris(mesh) if _count_far_lod else mesh.get_faces().size() / 3
	var passes: int = 0
	for s: int in surfaces:
		var mat: Material = null
		if inst is MeshInstance3D:
			mat = (inst as MeshInstance3D).get_active_material(s)
		else:
			mat = mesh.surface_get_material(s)
		if inst.material_override != null:
			mat = inst.material_override
		var depth: int = 0
		var next: Material = mat.next_pass if mat != null else null
		while next != null and depth < 8:
			depth += 1
			next = next.next_pass
		passes += depth
	# A multimesh is one draw per surface for all its instances; triangles are per instance.
	m["draw_items"] += surfaces + passes
	m["hull_passes"] += passes
	# #793: the ink outline is now a child mesh (InkHull) shown within 35 m; it still counts as a hull pass.
	if inst.name == &"InkHull":
		m["hull_passes"] += surfaces
		tris = 0 # a hull re-draws its prop's triangles; they were never counted for the old next_pass either
	m["tris"] += tris * mult
	if inst.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		m["casters"] += 1


func _print_measure_block(name: String, measured: Dictionary, only_over: bool) -> void:
	var lines: Array[String] = []
	var paths: Array = measured.keys()
	paths.sort()
	for path: String in paths:
		var m: Dictionary = measured[path]
		var limits: Dictionary = BUDGET_ALL.duplicate()
		limits.merge(BUDGET.get(_kind_of(path), {}), true)
		var counters := {}
		for c: String in COUNTERS:
			if limits.has(c) and int(m[c]) > int(limits[c]):
				counters[c] = int(m[c])
		if only_over and counters.is_empty():
			continue
		lines.append(_budget_file_text(name, path, counters))
	print("PERF_MEASURE\n" + "\n".join(lines))
	var all_lines: Array[String] = []
	for path: String in paths:
		var m2: Dictionary = measured[path]
		var parts2: Array[String] = []
		for c: String in COUNTERS:
			parts2.append("%s=%d" % [c, int(m2[c])])
		all_lines.append("PERF_ALL %s %s" % [path.trim_prefix("res://levels/"), " ".join(parts2)])
	print("\n".join(all_lines))


# ----------------------------------------------------------------------------------------------
# Enemy scenes
# ----------------------------------------------------------------------------------------------

func test_enemy_scenes_within_budget() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var measuring: bool = _measure_on()
	var paths: Array[String] = []
	for sub: String in DirAccess.get_directories_at(ENEMY_DIR):
		for f: String in DirAccess.get_files_at("%s/%s" % [ENEMY_DIR, sub]):
			if f.ends_with(".tscn") and not ("proof" in f):
				paths.append("%s/%s/%s" % [ENEMY_DIR, sub, f])
	paths.sort()
	var measured_all := {}
	for path: String in paths:
		var packed: Resource = load(path)
		if not (packed is PackedScene):
			fail("%s: could not be loaded" % path)
			continue
		var t0: int = Time.get_ticks_usec()
		var a: Node = (packed as PackedScene).instantiate()
		var first_ms: float = (Time.get_ticks_usec() - t0) / 1000.0
		a.free()
		t0 = Time.get_ticks_usec()
		var inst: Node = (packed as PackedScene).instantiate()
		var second_ms: float = (Time.get_ticks_usec() - t0) / 1000.0
		if second_ms > 16.0:
			print("WARNING: %s second instantiation took %.1f ms (first %.1f ms; budget 16 ms; timing only warns)" % [path, second_ms, first_ms])
		tree.root.add_child(inst)
		_count_far_lod = path in FAR_LOD_ENEMIES
		var m: Dictionary = measure_tree(inst)
		await tree.process_frame
		if is_instance_valid(inst):
			# a scene that frees itself (projectiles) is measured as built; others again after one frame
			m = measure_tree(inst)
			tree.root.remove_child(inst)
			inst.free()
		_count_far_lod = false
		await tree.process_frame
		measured_all[path] = m
		var known: Dictionary = _known("ENEMY_KNOWN_OVER").get(path, {})
		for counter: String in ENEMY_BUDGET:
			var value: int = int(m[counter])
			var limit: int = int(ENEMY_BUDGET[counter])
			if known.has(counter):
				var allowed: int = int(known[counter])
				if value <= limit:
					fail("%s: %s is %d, within the budget of %d, so its ENEMY_KNOWN_OVER entry (%d) is stale: remove it" % [path, counter, value, limit, allowed])
				elif value > _grow_limit(allowed):
					fail("%s: %s is %d, more than %d%% over its allowlisted %d (budget %d). Paste: \"%s\": %d" % [path, counter, value, int(GROWTH_TOLERANCE * 100), allowed, limit, counter, value])
			elif value > limit:
				fail("%s: %s is %d, over the enemy budget of %d" % [path, counter, value, limit])
	for known_path: String in _known("ENEMY_KNOWN_OVER"):
		if not measured_all.has(known_path):
			fail("%s: ENEMY_KNOWN_OVER has an entry for %s, but that scene no longer exists: delete the file" % [_file_of("ENEMY_KNOWN_OVER", known_path), known_path])
	if measuring:
		var lines: Array[String] = []
		for path: String in measured_all:
			var m3: Dictionary = measured_all[path]
			var counters := {}
			for c: String in ENEMY_BUDGET:
				if int(m3[c]) > int(ENEMY_BUDGET[c]):
					counters[c] = int(m3[c])
			if not counters.is_empty():
				lines.append(_budget_file_text("ENEMY_KNOWN_OVER", path, counters))
		print("PERF_MEASURE\n" + "\n".join(lines))


# ----------------------------------------------------------------------------------------------
# Texture import settings
# ----------------------------------------------------------------------------------------------

## Textures Godot extracts from a model on a fresh import. They are not in the repo, so whether they exist
## depends on the machine's import cache; `brute.glb` itself is not used by the game.
const EXTRACTED_PREFIXES: Array[String] = ["res://art/enemies/brute/brute_brute_"]


func test_texture_imports() -> void:
	var measuring: bool = _measure_on()
	var imports: Array[String] = []
	_collect("res://art", [".png.import", ".jpg.import"], imports)
	imports.sort()
	var users: String = _reference_blob()
	var lossless: Array[String] = []
	var oversize: Array[String] = []
	for imp: String in imports:
		var tex: String = imp.trim_suffix(".import")
		if EXTRACTED_PREFIXES.any(func(prefix: String) -> bool: return tex.begins_with(prefix)):
			continue
		var cfg := ConfigFile.new()
		if cfg.load(imp) != OK:
			fail("%s: could not parse" % imp)
			continue
		var mode: int = int(cfg.get_value("params", "compress/mode", 0))
		var base: String = tex.get_file().get_basename()
		var glb_sibling: bool = false
		for f: String in DirAccess.get_files_at(tex.get_base_dir()):
			if f.ends_with(".glb"):
				glb_sibling = true
				break
		var referenced: bool = glb_sibling or (base in users)
		if mode != 2 and referenced:
			lossless.append(tex)
		if tex.begins_with("res://art/enemies/") and not tex.begins_with("res://art/enemies/boss/"):
			var size: Vector2i = _png_size(tex)
			if maxi(size.x, size.y) > 1024:
				oversize.append(tex)
	_check_list("texture is not VRAM-compressed (compress/mode != 2)", "KNOWN_LOSSLESS", lossless, KNOWN_LOSSLESS)
	_check_list("enemy texture is over 1024 px", "KNOWN_OVERSIZE", oversize, KNOWN_OVERSIZE)
	if measuring:
		print("PERF_MEASURE\nconst KNOWN_LOSSLESS: Array[String] = %s\nconst KNOWN_OVERSIZE: Array[String] = %s" % [str(lossless), str(oversize)])


func _png_size(path: String) -> Vector2i:
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return Vector2i.ZERO
	f.big_endian = true
	f.seek(16)
	var w: int = f.get_32()
	var h: int = f.get_32()
	return Vector2i(w, h)


func _reference_blob() -> String:
	var files: Array[String] = []
	_collect("res://", [".tscn", ".tres"], files)
	var parts: PackedStringArray = PackedStringArray()
	for p: String in files:
		if p.begins_with("res://tests/") or p.begins_with("res://.godot"):
			continue
		parts.append(FileAccess.get_file_as_string(p))
	return "\n".join(parts)


func _check_list(what: String, list_name: String, found: Array[String], known: Array[String]) -> void:
	for p: String in found:
		if not known.has(p):
			fail("%s: %s (new offender)" % [p, what])
	for p: String in known:
		if not found.has(p):
			fail("%s is in %s but no longer an offender: remove it" % [p, list_name])


func _collect(dir_path: String, suffixes: Array, out: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return
	for f: String in dir.get_files():
		for s: String in suffixes:
			if f.ends_with(s):
				out.append(dir_path.path_join(f))
				break
	for d: String in dir.get_directories():
		if d.begins_with("."):
			continue
		_collect(dir_path.path_join(d), suffixes, out)


# ----------------------------------------------------------------------------------------------
# Project settings and export preset
# ----------------------------------------------------------------------------------------------

func test_project_and_export_settings() -> void:
	var gaps: Array[String] = []
	var project: String = FileAccess.get_file_as_string("res://project.godot")
	if not _has_setting(project, "directional_shadow/size.web"):
		gaps.append("dir_shadow_size_web")
	if not _has_setting(project, "soft_shadow_filter_quality.web"):
		gaps.append("soft_shadow_web")
	var presets: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	var exclude: PackedStringArray = _web_exclude_filter(presets)
	for pair: Array in [["tests/*", "export_exclude_tests"], ["*/dev/*", "export_exclude_dev"], ["*/proof/*", "export_exclude_proof"]]:
		if not (pair[0] in exclude):
			gaps.append(pair[1])
	var known: Array[String] = KNOWN_SETTING_GAPS
	_check_list("project/export setting missing", "KNOWN_SETTING_GAPS", gaps, known)
	if _measure_on():
		print("PERF_MEASURE\nconst KNOWN_SETTING_GAPS: Array[String] = %s" % str(gaps))


func _has_setting(project: String, key_part: String) -> bool:
	for line: String in project.split("\n"):
		if line.contains(key_part) and line.contains("="):
			return true
	return false


func _web_exclude_filter(presets: String) -> PackedStringArray:
	var in_web: bool = false
	for line: String in presets.split("\n"):
		var l: String = line.strip_edges()
		if l.begins_with("[preset.") and not l.contains("options"):
			in_web = false
		if l.begins_with("name=") and l.contains("\"Web\""):
			in_web = true
		if in_web and l.begins_with("exclude_filter="):
			var raw: String = l.trim_prefix("exclude_filter=").strip_edges().trim_prefix("\"").trim_suffix("\"")
			var out := PackedStringArray()
			for piece: String in raw.split(","):
				out.append(piece.strip_edges())
			return out
	return PackedStringArray()


# ----------------------------------------------------------------------------------------------
# No runtime synthesis
# ----------------------------------------------------------------------------------------------

func test_no_runtime_synthesis_in_gameplay_scripts() -> void:
	var scripts: Array[String] = []
	_collect("res://", [".gd"], scripts)
	scripts.sort()
	var call_rx := RegEx.new()
	call_rx.compile("\\.(build\\w*|get_stream)\\(")
	var callers: Array[String] = []
	for p: String in scripts:
		var rel: String = p.trim_prefix("res://")
		if rel.begins_with("tests/") or rel.begins_with("tools/") or ("/dev/" in rel) or ("proof" in rel) \
				or rel.get_file() == "bake.gd" or rel.ends_with("_sfx_synth.gd") or rel.ends_with("_synth.gd"):
			continue
		var text: String = FileAccess.get_file_as_string(p)
		if text.contains("_sfx_synth") and call_rx.search(text) != null:
			callers.append(p)
	_check_list("calls a *_sfx_synth build / get_stream at runtime", "KNOWN_SYNTH_CALLERS", callers, KNOWN_SYNTH_CALLERS)
	if _measure_on():
		print("PERF_MEASURE\nconst KNOWN_SYNTH_CALLERS: Array[String] = %s" % str(callers))
