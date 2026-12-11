extends RefCounted

## Every LEVEL_CATALOG entry in the main menu with a path must point at a scene that
## exists and loads, and no two entries may share a path. Scenes are not instantiated.

const MainMenuScript := preload("res://ui/menu/main_menu.gd")

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level_catalog_paths_exist_and_load() -> void:
	for entry: Dictionary in MainMenuScript.LEVEL_CATALOG:
		var path: String = String(entry.get("path", ""))
		if path.is_empty():
			continue
		var label: String = String(entry.get("name", path))
		if not ResourceLoader.exists(path):
			fail("LEVEL_CATALOG '%s': path does not exist: %s" % [label, path])
			continue
		var res: Resource = load(path)
		if not res is PackedScene:
			fail("LEVEL_CATALOG '%s': path does not load as a PackedScene: %s" % [label, path])


func test_level_catalog_paths_are_unique() -> void:
	var seen := {}
	for entry: Dictionary in MainMenuScript.LEVEL_CATALOG:
		var path: String = String(entry.get("path", ""))
		if path.is_empty():
			continue
		if seen.has(path):
			fail("LEVEL_CATALOG path used twice: %s ('%s' and '%s')" % [path, seen[path], entry.get("name", "")])
		else:
			seen[path] = entry.get("name", "")
