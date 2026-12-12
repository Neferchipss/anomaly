extends RefCounted
## Wiring check (#716): every level root and arena scene a player can load has every part in `REQUIRED`.
## Parts are found by scene file or group, in the scene itself, in autoloads, or (for an arena) in the level
## root that instances it. Scenes are discovered from the folders, so a new level or arena is checked as it lands.

const LEVELS_DIR := "res://levels"
const MainMenuScript := preload("res://ui/menu/main_menu.gd")

## part -> how to find it. `roots_only` parts are not asked of stand-alone arenas.
const REQUIRED: Dictionary = {
	"Player": {"scene": "res://player/player.tscn"},
	"Hud": {"scene": "res://ui/hud/hud.tscn"},
	"DeathScreen": {"group": &"death_screen"},
	"LevelClearScreen": {"scene": "res://ui/level_clear/level_clear_screen.tscn", "roots_only": true},
	"PauseMenu": {"scene": "res://ui/pause/pause_menu.tscn"},
	"CombatMusic": {"scene": "res://audio/combat_music.tscn"},
	"CombatAudio": {"scene": "res://audio/combat_audio.tscn"},
	"GunfireVfx": {"scene": "res://vfx/gunfire/gunfire_vfx.tscn"},
	"ExplosionVfx": {"scene": "res://vfx/explosion/explosion_vfx.tscn"},
	"GoreVfx": {"scene": "res://vfx/gore/gore_vfx.tscn"},
	"GrappleFx": {"scene": "res://vfx/grapple/grapple_fx.tscn"},
	"RageOverlay": {"scene": "res://vfx/rage/rage_overlay.tscn"},
}
# The Comet shockwave (#702's sixth) is spawned on demand by `player/skills/comet.gd`, so it needs no mount.

## Open issues whose fix is not merged yet. `merged_when` is a file that fix adds: once it exists, the
## exception ends by itself and anything the fix left unmounted fails. Delete the entry afterwards.
## `parts` are excused in every scene (or only in `level`'s folder).
const KNOWN_PENDING: Array[Dictionary] = [
	{
		"issue": 702,
		"merged_when": "res://tests/test_no_orphan_scenes.gd",
		"parts": ["CombatAudio", "GunfireVfx", "ExplosionVfx", "GoreVfx", "GrappleFx", "RageOverlay"],
	},
	{
		"issue": 708,
		"merged_when": "res://tests/test_pause_in_levels.gd",
		"parts": ["PauseMenu"],
	},
	{
		"issue": 602,
		"merged_when": "res://levels/level4/level_4.tscn",
		"level": 4,
		"parts": ["DeathScreen", "CombatMusic"],
		"catalog": "Outpost 2",
	},
	{
		"issue": 603,
		"merged_when": "res://levels/level5/level_5.tscn",
		"level": 5,
		"parts": ["DeathScreen", "CombatMusic"],
		"catalog": "Inside the Factory",
	},
]

## #1511 took the Bazaar and Plaza out of Level 3; #1510 puts them in Level 2, whose root then supplies these parts.
## The excuse ends by itself as soon as `level_2.tscn` names the scene.
const MOVING_TO_LEVEL_2: Dictionary = {
	"res://levels/level3/l3_a1_slanted_bazaar.tscn": ["DeathScreen"],
	"res://levels/level3/l3_a2_overpass_plaza.tscn": ["DeathScreen", "CombatMusic"],
}

## Not holes: scene -> parts it is meant to go without.
const EXEMPT: Dictionary = {
	# The M2 playtest arena: no menu entry or level loads it; without a death screen it auto-respawns
	# (contract `restart`).
	"res://levels/m2/m2_arena.tscn": ["DeathScreen", "CombatMusic"],
}

var _failed: Array[String] = []
## The table the last run printed, one row per scene.
var table: PackedStringArray = PackedStringArray()


func fail(msg: String) -> void:
	_failed.append(msg)


func test_every_level_and_arena_scene_is_wired() -> void:
	var roots: Array[String] = []
	var arenas: Array[String] = []
	_discover(roots, arenas)
	if roots.size() < 3 or arenas.size() < 7:
		fail("scene discovery found only %d level roots and %d arenas" % [roots.size(), arenas.size()])
		return

	var tree := Engine.get_main_loop() as SceneTree
	# arena path -> parts of the level root that instances it
	var from_root: Dictionary = {}
	table.clear()
	for path: String in roots + arenas:
		var is_root: bool = path in roots
		var packed := load(path) as PackedScene
		if packed == null:
			fail("%s does not load" % path)
			continue
		var scene: Node = packed.instantiate()
		tree.root.add_child(scene)
		await tree.process_frame

		var found: Dictionary = {}
		var instanced: Dictionary = {}
		_scan(scene, found, instanced)
		_scan_autoloads(tree, found)
		if is_root:
			for inner: String in instanced:
				if inner in arenas:
					from_root[inner] = found

		var missing: PackedStringArray = PackedStringArray()
		var waiting: PackedStringArray = PackedStringArray()
		for part: String in REQUIRED:
			if found.has(part) or (from_root.get(path, {}) as Dictionary).has(part):
				continue
			if not is_root and REQUIRED[part].get("roots_only", false):
				continue
			if part in EXEMPT.get(path, []):
				continue
			if part in MOVING_TO_LEVEL_2.get(path, []) \
					and not FileAccess.get_file_as_string("res://levels/level2/level_2.tscn").contains(path):
				waiting.append("%s (#1510)" % part)
				continue
			var issue: int = _pending_issue(path, part)
			if issue > 0:
				waiting.append("%s (#%d)" % [part, issue])
			else:
				missing.append(part)
				fail("%s is missing %s" % [path.get_file(), part])
		var cells: PackedStringArray = PackedStringArray()
		if not missing.is_empty():
			cells.append("MISSING " + ", ".join(missing))
		if not waiting.is_empty():
			cells.append("pending " + ", ".join(waiting))
		table.append("  %-30s %s" % [path.get_file(), " | ".join(cells) if not cells.is_empty() else "ok"])

		scene.queue_free()
		await tree.process_frame
		tree.paused = false

	print("--- level wiring (scene, missing parts) ---")
	print("\n".join(table))


func test_every_level_catalog_entry_loads_or_is_pending() -> void:
	for entry: Dictionary in MainMenuScript.LEVEL_CATALOG:
		var path: String = entry["path"]
		if not path.is_empty() and ResourceLoader.exists(path) and load(path) is PackedScene:
			continue
		var excused: bool = false
		for pending: Dictionary in KNOWN_PENDING:
			if pending.get("catalog", "") == entry["name"] and not FileAccess.file_exists(pending["merged_when"]):
				excused = true
				print("  catalog '%s' not built yet (#%d)" % [entry["name"], pending["issue"]])
		if not excused:
			fail("main menu level '%s' does not load (path '%s')" % [entry["name"], path])


## Old to-do notes and stub tags must not come back into the game's scripts, scenes or docs.
func test_no_old_todo_or_stub_tags_in_game() -> void:
	# Built from parts so this file does not match its own patterns.
	var banned: Array[String] = ["TODO(" + "damage-contract)", "d005" + "_stub", "d006" + "_stub"]
	var stack: Array[String] = ["res://levels", "res://player", "res://enemies", "res://ui", "res://autoload", "res://combat", "res://weapons", "res://systems", "res://pickups", "res://core"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for sub: String in DirAccess.get_directories_at(dir):
			stack.append(dir + "/" + sub)
		for f: String in DirAccess.get_files_at(dir):
			if not (f.ends_with(".gd") or f.ends_with(".tscn") or f.ends_with(".md")):
				continue
			var text: String = FileAccess.get_file_as_string(dir + "/" + f)
			for b: String in banned:
				if text.contains(b):
					fail("%s/%s still contains '%s'" % [dir, f, b])


## Level roots are `levelN/level_N.tscn`; arenas are `lN_aK_*` and `lN_boss_*` (not proof scenes) and `m2/*_arena`.
func _discover(roots: Array[String], arenas: Array[String]) -> void:
	var arena_name := RegEx.create_from_string("^(l\\d+_(a\\d+|boss)_.*|.*_arena)\\.tscn$")
	var root_name := RegEx.create_from_string("^level_\\d+\\.tscn$")
	for folder: String in DirAccess.get_directories_at(LEVELS_DIR):
		if not (folder.begins_with("level") or folder == "m2"):
			continue
		var dir: String = LEVELS_DIR.path_join(folder)
		for file: String in DirAccess.get_files_at(dir):
			if root_name.search(file) != null:
				roots.append(dir.path_join(file))
			elif arena_name.search(file) != null and not file.contains("proof"):
				arenas.append(dir.path_join(file))
	roots.sort()
	arenas.sort()


func _scan(node: Node, found: Dictionary, instanced: Dictionary) -> void:
	if not node.scene_file_path.is_empty():
		instanced[node.scene_file_path] = true
	for part: String in REQUIRED:
		var spec: Dictionary = REQUIRED[part]
		if spec.has("group"):
			if node.is_in_group(spec["group"]):
				found[part] = true
		elif node.scene_file_path == spec["scene"]:
			found[part] = true
	for child: Node in node.get_children():
		_scan(child, found, instanced)


## Autoloads reach every scene (#702 mounts the effects this way).
func _scan_autoloads(tree: SceneTree, found: Dictionary) -> void:
	for child: Node in tree.root.get_children():
		if ProjectSettings.has_setting("autoload/" + child.name):
			_scan(child, found, {})


func _pending_issue(path: String, part: String) -> int:
	var folder: String = path.get_base_dir().get_file()
	for pending: Dictionary in KNOWN_PENDING:
		if part not in pending["parts"] or FileAccess.file_exists(pending["merged_when"]):
			continue
		if pending.has("level") and folder != "level%d" % pending["level"]:
			continue
		return pending["issue"]
	return 0
