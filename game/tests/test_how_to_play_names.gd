extends RefCounted
## #2219: the guide that ships next to the game uses the names and facts the game shows.

const GUIDE := "res://HOW-TO-PLAY.md"
const MainMenu := preload("res://ui/menu/main_menu.gd")

var _failed: Array[String] = []


func _guide() -> String:
	return FileAccess.get_file_as_string(GUIDE)


func _must_have(parts: Array) -> void:
	var text: String = _guide()
	for part: String in parts:
		if not text.contains(part):
			_failed.append("guide is missing '%s'" % part)


func test_enemy_names_are_the_games_names() -> void:
	_must_have(["Muzzle", "Springheel", "Shrike", "Drayman", "Tannoy", "The Deadpump"])
	for old: String in ["Jackal", "Pouncer", "Brute", "Scrap Kite", "Herald"]:
		if _guide().contains(old):
			_failed.append("guide still says '%s'" % old)


func test_level_names_match_level_select() -> void:
	_must_have(MainMenu.LEVEL_CATALOG.map(func(level: Dictionary) -> String: return String(level["name"])))


func test_start_the_game_and_new_game() -> void:
	_must_have(["## Start the game", "DEADPUMP.exe", "More info", "Run anyway", "Vulkan",
			"NEW GAME", "Hold any key"])
