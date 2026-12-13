class_name SkillFeats
extends RefCounted
## Pause-screen feat line for a level. The wording and progress come from `FeatTracker.status`
## (the one place the feat text lives); this only finds the tracker and works out the level id.

const NO_FEAT_TEXT := "No feat in this level"


## `{text, done}` for `level_id`: the player's live `FeatTracker` if there is one (with progress),
## else a bare one that reads the paid feats from the tracker's save.
static func status(level_id: StringName) -> Dictionary:
	var tracker: FeatTracker = _find_tracker()
	var bare: FeatTracker = null
	if tracker == null:
		bare = FeatTracker.new()
		bare.save_path = FeatTracker.HEADLESS_PATH if DisplayServer.get_name() == "headless" else FeatTracker.PATH
		bare._load()
		tracker = bare
	var result: Dictionary = tracker.status(level_id)
	if bare != null:
		bare.free()
		# A bare tracker has counted nothing, so drop its "(0 of N)" progress.
		var progress := RegEx.create_from_string(" \\(\\d+ of \\d+\\)")
		result["text"] = progress.sub(String(result["text"]), "", true)
	if String(result.get("text", "")) == "":
		result["text"] = NO_FEAT_TEXT
		result["has_feat"] = false
	else:
		result["has_feat"] = true
	return result


## `level_3` from a scene path like `res://levels/level3/level3.tscn`, `boss` for `res://levels/boss/`;
## `&""` if it is not a level.
static func level_id_for_path(path: String) -> StringName:
	if path.begins_with("res://levels/boss/"):
		return &"boss"
	var rx := RegEx.create_from_string("levels/level(\\d)/")
	var m: RegExMatch = rx.search(path)
	return StringName("level_" + m.get_string(1)) if m != null else &""


static func _find_tracker() -> FeatTracker:
	var loop := Engine.get_main_loop() as SceneTree
	var scene: Node = loop.current_scene if loop != null else null
	if scene == null:
		return null
	var found: Array[Node] = scene.find_children("*", "FeatTracker", true, false)
	return found[0] as FeatTracker if not found.is_empty() else null
