extends RefCounted
## #406, #1170: the Jackal Claw and Jackal Pouncer audio controllers are placed once on each of the five level roots.
## `CombatAudio` is not placed on any level: the `CombatFx` autoload owns it for every level (#702),
## so a level-root copy would play every weakpoint ping and parry clang twice.

const LEVEL_PATHS: Array[String] = [
	"res://levels/level1/level_1.tscn",
	"res://levels/level2/level_2.tscn",
	"res://levels/level3/level_3.tscn",
	"res://levels/level4/level_4.tscn",
	"res://levels/level5/level_5.tscn",
]
## Owned by an autoload; must not also sit on a level root.
const AUTOLOAD_OWNED: Array[String] = ["CombatAudio"]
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


func test_level_audio_nodes_placed_once_and_quiet() -> void:
	for level_path: String in LEVEL_PATHS:
		await _check_level(level_path)


func _check_level(level_path: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var packed := load(level_path) as PackedScene
	if packed == null:
		fail("failed to load %s" % level_path)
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
					fail("%s: %s instances %s, expected %s" % [level_path, node_name, child.scene_file_path, NODES[node_name]])
		if matches != 1:
			fail("%s has %d direct children named %s, expected 1" % [level_path, matches, node_name])
	for node_name: String in AUTOLOAD_OWNED:
		if level.get_node_or_null(NodePath(node_name)) != null:
			fail("%s has its own %s; the CombatFx autoload already plays it (#702)" % [level_path, node_name])
	tree.root.remove_child(level)
	level.free()
	OS.remove_logger(counter)
	for m: String in counter.messages:
		fail("error pushed while %s ran: %s" % [level_path, m])
	print("%s audio nodes: %d found, %d errors in 60 frames" % [level_path, NODES.size(), counter.messages.size()])
