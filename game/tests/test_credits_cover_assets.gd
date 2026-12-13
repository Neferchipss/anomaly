extends RefCounted
## #1267: CREDITS.md names every asset folder that holds third-party or generated work.
## A folder with a credited value must be mentioned in CREDITS.md (its row). `OWN` marks a folder the swarm
## made from its own procedural code: no row needed. A new shipped asset folder is added to this table in
## the same PR that brings it in (PROTOCOL → Third-party assets).

const CREDITS_PATH := "res://CREDITS.md"
const OWN := "OWN"

## repo folder -> the exact text CREDITS.md must contain for it (one row per folder), or OWN.
const ASSET_FOLDERS: Dictionary = {
	# Credited: the enemy and boss models, the level and prop assets that are not the swarm's own code.
	"game/art/enemies/herald": "game/art/enemies/herald",
	"game/art/enemies/scrap_kite": "game/art/enemies/scrap_kite",
	"game/art/enemies/brute": "game/art/enemies/brute",
	"game/art/enemies/boss": "game/art/enemies/boss",
	"game/art/enemies/jackal_pouncer": "game/art/enemies/jackal_pouncer",
	"game/art/enemies/jackal_claw": "game/art/enemies/jackal_claw",
	"game/art/env/kit_base08": "game/art/env/kit_base08",
	"game/art/env/level1/textures": "game/art/env/level1/textures",
	"game/art/props/sam3d": "game/art/props/sam3d",
	"game/art/props/wreck_backdrop": "game/art/props/wreck_backdrop",
	"game/art/props/remnants": "game/art/props/remnants",
	"game/art/weapons": "game/art/weapons",
	# Credited: music and sound that is not synthesised by the swarm's own code.
	"game/audio/music/arena_l1": "game/audio/music/arena_l1",
	"game/audio/music/arena_l2": "game/audio/music/arena_l2",
	"game/audio/music/arena_l3": "game/audio/music/arena_l3",
	"game/audio/sfx/enemies": "game/audio/sfx/enemies",
	"game/audio/sfx/boss": "game/audio/sfx/boss",
	"game/audio/sfx/weapons": "game/audio/sfx/weapons",
	"game/audio/sfx/world": "game/audio/sfx/world",
	"game/audio/sfx/skills": "game/audio/sfx/skills",
	# Own: procedural GDScript DSP, Blender build scripts and level kits made by the swarm.
	"game/art/env/level2": OWN,
	"game/art/env/level3": OWN,
	"game/art/env/level4": OWN,
	"game/art/env/level5": OWN,
	"game/art/pickups": OWN,
	"game/art/props/arena": OWN,
	"game/art/props/breakables": OWN,
	"game/art/props/signs": OWN,
	"game/audio/ambience": OWN,
	"game/audio/grapple": OWN,
	"game/audio/skills": OWN,
	"game/audio/sfx/jackal_claw": OWN,
}

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _folder_exists(repo_folder: String) -> bool:
	# The game project lives in game/, so game/art/x is res://art/x.
	return DirAccess.dir_exists_absolute("res://" + repo_folder.trim_prefix("game/"))


func test_every_listed_folder_exists() -> void:
	for folder: String in ASSET_FOLDERS:
		if not _folder_exists(folder):
			fail("ASSET_FOLDERS lists %s but the folder is gone: remove the entry or fix the path" % folder)


func test_every_credited_folder_has_a_row() -> void:
	var text: String = FileAccess.get_file_as_string(CREDITS_PATH)
	if text.is_empty():
		fail("%s is missing or empty" % CREDITS_PATH)
		return
	for folder: String in ASSET_FOLDERS:
		var needle: String = ASSET_FOLDERS[folder]
		if needle == OWN:
			continue
		if not text.contains(needle):
			fail("CREDITS.md has no row for %s (the row must mention '%s')" % [folder, needle])
