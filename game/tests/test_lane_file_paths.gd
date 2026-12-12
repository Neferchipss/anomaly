extends RefCounted
## Lane file paths (#1340): every back-ticked `game/...` path in swarm/lanes/*.md must exist, so a
## new agent following a lane file never lands on a made-up path. Tokens with `*` or `<` are
## patterns or placeholders (e.g. `game/tests/test_*.gd`, `task-<n>.json`) and are skipped.

const LANES_DIR := "../swarm/lanes"
const SKIP_FILE := "_TEMPLATE.md"

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


## `rel` is relative to game/ ("tests/run_all.gd"); a trailing "/" means a folder.
func path_exists(rel: String) -> bool:
	var abs_path: String = ProjectSettings.globalize_path("res://" + rel).trim_suffix("/")
	return FileAccess.file_exists(abs_path) or DirAccess.dir_exists_absolute(abs_path)


func test_every_lane_path_exists() -> void:
	var lanes: String = ProjectSettings.globalize_path("res://").path_join(LANES_DIR).simplify_path()
	var dir: DirAccess = DirAccess.open(lanes)
	if dir == null:
		fail("cannot open lane folder %s" % lanes)
		return
	var token_re := RegEx.create_from_string("`(game/[^`\\s]+)`")
	for fname: String in dir.get_files():
		if not fname.ends_with(".md") or fname == SKIP_FILE:
			continue
		var text: String = FileAccess.get_file_as_string(lanes.path_join(fname))
		for m: RegExMatch in token_re.search_all(text):
			var token: String = m.get_string(1)
			if token.contains("*") or token.contains("<"):
				continue
			if not path_exists(token.trim_prefix("game/")):
				fail("%s: `%s` does not exist" % [fname, token])
