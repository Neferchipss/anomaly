extends RefCounted
## Loads and checks a reveal shot list (`reveal.json`, task #2077).
## Format: `kb/guides/reveal-reel.md`.

const DEFAULT_PATH := "res://tools/reveal/reveal.json"
const ENEMY_SCENE := "res://enemies/%s/%s.tscn"
const ARENA_SCRIPT := "res://levels/arena/arena.gd"
const BEATS: Array[String] = [
	"move", "strafe", "stop", "jump", "aim", "engage", "grapple", "parry", "rage", "dash",
	"mode", "satchel", "boss_slam", "boss_begin",
]
const MIN_LENGTH_S := 4.0
const MAX_LENGTH_S := 8.0


## The shots of `path`, or an empty array if it cannot be read.
static func load_shots(path: String = DEFAULT_PATH) -> Array:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary) or not (parsed as Dictionary).get("shots") is Array:
		push_error("[reveal] cannot read shot list %s" % path)
		return []
	return (parsed as Dictionary)["shots"] as Array


static func find(shots: Array, name: String) -> Dictionary:
	for shot: Variant in shots:
		if str((shot as Dictionary).get("name", "")) == name:
			return shot as Dictionary
	return {}


static func enemy_path(type: String) -> String:
	return ENEMY_SCENE % [type, type]


## Every problem with the list, one line each (empty = good). Instantiates each scene once to look
## for the arena id and the hooks the beats name.
static func validate(shots: Array) -> PackedStringArray:
	var errors := PackedStringArray()
	var names: Dictionary = {}
	if shots.is_empty():
		errors.append("no shots")
	for entry: Variant in shots:
		var shot: Dictionary = entry as Dictionary
		var name: String = str(shot.get("name", ""))
		if name == "" or names.has(name):
			errors.append("shot name missing or repeated: '%s'" % name)
		names[name] = true
		for key: String in ["scene", "arena", "seed", "player", "start_s", "length_s"]:
			if not shot.has(key):
				errors.append("%s: no '%s'" % [name, key])
		var length: float = float(shot.get("length_s", 0.0))
		if length < MIN_LENGTH_S or length > MAX_LENGTH_S:
			errors.append("%s: length_s %.1f is outside 4..8 s" % [name, length])
		_validate_enemies(name, shot, errors)
		_validate_scene(name, shot, errors)
	return errors


static func _validate_enemies(name: String, shot: Dictionary, errors: PackedStringArray) -> void:
	var ids: Dictionary = {}
	for entry: Variant in shot.get("enemies", []) as Array:
		var enemy: Dictionary = entry as Dictionary
		var type: String = str(enemy.get("type", ""))
		if not ResourceLoader.exists(enemy_path(type)):
			errors.append("%s: no enemy '%s'" % [name, type])
		ids[str(enemy.get("id", ""))] = true
	for entry: Variant in shot.get("player", []) as Array:
		var beat: Dictionary = entry as Dictionary
		if str(beat.get("do", "")) == "boss_begin": # its four arms can be named like enemies
			for i: int in 4:
				ids["arm%d" % i] = true
		if not BEATS.has(str(beat.get("do", ""))):
			errors.append("%s: unknown beat '%s'" % [name, beat.get("do", "")])
		var wanted: Array = beat.get("who", []) as Array
		for id: Variant in wanted:
			if not ids.has(str(id)):
				errors.append("%s: beat names enemy id '%s', which the shot does not spawn" % [name, id])


static func _validate_scene(name: String, shot: Dictionary, errors: PackedStringArray) -> void:
	var path: String = str(shot.get("scene", ""))
	if not ResourceLoader.exists(path):
		errors.append("%s: no scene '%s'" % [name, path])
		return
	var root: Node = (load(path) as PackedScene).instantiate()
	var arena_id: String = str(shot.get("arena", ""))
	if not _has_arena(root, arena_id):
		errors.append("%s: scene %s has no arena '%s'" % [name, path.get_file(), arena_id])
	for entry: Variant in shot.get("player", []) as Array:
		var hook: String = str((entry as Dictionary).get("hook", ""))
		if hook != "" and root.find_child(hook, true, false) == null:
			errors.append("%s: no hook '%s' in %s" % [name, hook, path.get_file()])
	root.free()


## The boss hall has no `Arena` node: its arena id is the scene's own file name.
static func _has_arena(root: Node, arena_id: String) -> bool:
	if root.scene_file_path.get_file().get_basename() == arena_id:
		return true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node.get_script() != null and (node.get_script() as Script).resource_path == ARENA_SCRIPT:
			if str(node.call(&"resolved_arena_id")) == arena_id:
				return true
		stack.append_array(node.get_children())
	return false
