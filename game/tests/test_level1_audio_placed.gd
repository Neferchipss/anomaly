extends RefCounted
## #406: the combat, Jackal Claw and Jackal Pouncer audio controllers are placed on the Level 1 root.
## `CombatAudio` is no longer here: the `CombatFx` autoload owns it for every level (#702).

const LEVEL_PATH := "res://levels/level1/level_1.tscn"
const NODES: Dictionary = {
	"JackalClawAudio": "res://audio/jackal_claw_audio.tscn",
	"JackalPouncerAudio": "res://audio/jackal_pouncer_audio.tscn",
}

var _failed: Array[String] = []


## Records errors pushed (push_error and engine script/runtime errors) while installed.
class ErrorCounter:
	extends Logger
	var messages: Array[String] = []

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_WARNING:
			return
		# Headless-only: the HUD's input glyphs ask the (dummy) display server for a keycode. Not audio.
		if rationale.contains("Not supported by this display server"):
			return
		messages.append("%s (%s:%d): %s %s" % [function, file, line, code, rationale])


func fail(msg: String) -> void:
	_failed.append(msg)


func test_level1_audio_nodes_placed_once_and_quiet() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var packed := load(LEVEL_PATH) as PackedScene
	if packed == null:
		fail("failed to load %s" % LEVEL_PATH)
		return
	var counter := ErrorCounter.new()
	OS.add_logger(counter)
	var level := packed.instantiate() as Node3D
	tree.root.add_child(level)
	for i: int in range(60):
		await tree.process_frame
	for node_name: String in NODES:
		var matches: int = 0
		for child: Node in level.get_children():
			if child.name == node_name:
				matches += 1
				if child.scene_file_path != NODES[node_name]:
					fail("%s instances %s, expected %s" % [node_name, child.scene_file_path, NODES[node_name]])
		if matches != 1:
			fail("Level1 has %d direct children named %s, expected 1" % [matches, node_name])
	tree.root.remove_child(level)
	level.free()
	OS.remove_logger(counter)
	for m: String in counter.messages:
		fail("error pushed while Level 1 ran: %s" % m)
	print("level1 audio nodes: %d found, %d errors in 60 frames" % [NODES.size(), counter.messages.size()])
