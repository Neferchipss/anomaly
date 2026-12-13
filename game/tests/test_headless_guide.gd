extends RefCounted
## Testing guide (#1715): `kb/guides/headless-tests.md` states the time limit that
## `scripts/agent-tools.mjs test` really uses, read from the line that runs `run_all.gd`.

var _failed: Array[String] = []


func fail(msg: String) -> void:
	_failed.append(msg)


func _read(rel: String) -> String:
	var root: String = ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	return FileAccess.get_file_as_string(root.path_join(rel))


func _limit_seconds() -> int:
	var re := RegEx.create_from_string("run_all\\.gd.*timeout:\\s*([0-9_]+)")
	var m: RegExMatch = re.search(_read("scripts/agent-tools.mjs"))
	if m == null:
		return 0
	return int(m.get_string(1).replace("_", "")) / 1000


func test_guide_gives_the_real_time_limit() -> void:
	var seconds: int = _limit_seconds()
	if seconds <= 0:
		fail("no `timeout:` on the run_all.gd line of scripts/agent-tools.mjs")
		return
	var guide: String = _read("kb/guides/headless-tests.md")
	if not guide.contains("stops a run after %d s" % seconds):
		fail("guide does not say `stops a run after %d s`" % seconds)
	if guide.contains("180 s limit"):
		fail("guide still says `180 s limit`")
