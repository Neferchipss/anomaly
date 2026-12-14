extends RefCounted
## #2273: ANY property set on a node inside an instanced scene is dropped by the export unless the scene
## declares `[editable path="..."]` for that instance. The game from source looks right; the exe drew the
## Hanging Derrick's second wreck backdrop. No export here, so this reads the scene files.

## Not shipped, or only seen in a catalogue scene.
const SKIP_DIRS: Array[String] = ["tests", "tools", "proof", "proof_out", "dev", "kit_base08", ".godot"]
## Gaps other work is closing: the pickups are #2271's, the two props PR #2264's. Delete each entry once it lands.
const KNOWN_GAPS: Array[String] = [
	"res://pickups/", "res://levels/props/blast_shutter.tscn", "res://levels/props/spawn_chute.tscn",
]
const LEVEL_2 := "res://levels/level2/level_2.tscn"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func test_overrides_on_instanced_nodes_survive_the_export() -> void:
	var scenes: Array[String] = []
	_scenes("res://", scenes)
	if not scenes.has(LEVEL_2):
		fail("%s was not scanned" % LEVEL_2)
	for path: String in scenes:
		if KNOWN_GAPS.any(func(dir: String) -> bool: return path.begins_with(dir)):
			continue
		for lost: String in _lost(FileAccess.get_file_as_string(path)):
			fail("%s: %s is changed inside an instance that is not editable: the export drops it" % [path, lost])


func test_the_scan_sees_a_block_with_no_blank_line_after_it() -> void:
	var text := "[node name=\"Piece\" parent=\".\" instance=ExtResource(\"1\")]\n\n" \
			+ "[node name=\"Wreck\" parent=\"Piece\" index=\"0\"]\nvisible = false\n" \
			+ "[node name=\"Audio\" parent=\".\" instance=ExtResource(\"2\")]\n"
	if _lost(text) != (["Piece/Wreck"] as Array[String]):
		fail("an undeclared override was not reported: %s" % str(_lost(text)))
	if not _lost(text + "\n[editable path=\"Piece\"]\n").is_empty():
		fail("an editable instance was reported")


func test_the_assembled_level_has_only_its_own_wreck_backdrop() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var level := (load(LEVEL_2) as PackedScene).instantiate()
	tree.root.add_child(level)
	await tree.process_frame
	if level.get_node_or_null(^"A2HangingDerrick/WreckBackdrop") != null:
		fail("the Derrick's WreckBackdrop is still in the assembled level")
	if level.get_node_or_null(^"WreckBackdrop") == null:
		fail("the level's own WreckBackdrop is missing")
	level.queue_free()
	await tree.process_frame


func _scenes(dir: String, into: Array[String]) -> void:
	for sub: String in DirAccess.get_directories_at(dir):
		if not SKIP_DIRS.has(sub):
			_scenes(dir.path_join(sub), into)
	for file: String in DirAccess.get_files_at(dir):
		if file.ends_with(".tscn") and not file.contains("_viewer") and not file.contains("_proof"):
			into.append(dir.path_join(file))


## Paths of the nodes in `text` with a property the export would drop. Read line by line: a hand-edited
## scene may have no blank line between two nodes.
func _lost(text: String) -> Array[String]:
	var head := RegEx.create_from_string("^\\[node name=\"([^\"]+)\".* parent=\"([^\"]+)\"")
	var property := RegEx.create_from_string("^[A-Za-z_][\\w/]* = ")
	var instances: Array[String] = []
	var lost: Array[String] = []
	var override := "" # the node whose header has neither a type nor an instance: a change to an existing one
	for line: String in text.replace("\r\n", "\n").split("\n"):
		if line.begins_with("["):
			override = ""
			var found: RegExMatch = head.search(line)
			if found == null:
				continue
			var parent: String = found.get_string(2)
			var path: String = found.get_string(1) if parent == "." else parent.path_join(found.get_string(1))
			if line.contains(" instance=") or line.contains(" instance_placeholder="):
				instances.append(path)
			elif not line.contains(" type="):
				override = path
		elif override != "" and property.search(line) != null:
			for instance: String in instances:
				if override.begins_with(instance + "/") and not text.contains("[editable path=\"%s\"]" % instance):
					lost.append(override)
					break
			override = ""
	return lost
